# frozen_string_literal: true

require "zlib"

# Turns one Stripe charge into donations, or leaves it for manual entry.
#
# Rules (the same ones used when entering donations by hand):
# - Only successful charges are stored. Failed and fully refunded charges are ignored.
# - Donors are matched by Stripe customer ID (through earlier donations) or by
#   email. New donors are never created here, they go through the app's form.
# - A charge that paid an invoice is split by the invoice's lines, so a donor
#   with one subscription per child gets one donation per child per charge.
# - Sponsorship lines map to an existing child by metadata child_id, then by
#   the plan name "Monthly Sponsorship Donation for <child>". New children are
#   never created here, they go through the app's form.
# - One-off charges, and invoice items outside a subscription, go to General Donation.
# - A donation already entered by hand (same donor, amount, child or project,
#   payment method Stripe, date within 2 days, no Stripe charge ID) gets the
#   Stripe IDs copied onto it instead of a duplicate. One saved without a
#   project counts as General Donation.
#
# Anything the rules cannot settle becomes a StripePendingCharge with the reason.
#
# Safe to run twice on the same charge (webhook and daily sync can overlap):
# donations are keyed by stripe_charge_id and each charge is handled under a
# Postgres advisory lock.
#
# @example Import a charge from the Stripe API
#   result = StripeChargeImporter.new(charge_hash, gateway: StripeGateway.new).import
#   result.status # => :imported, :linked, :already_imported, :pending or :ignored
#
# @see StripeGateway for the Stripe API calls
# @see StripeDonationSyncService for the scheduled run
# @see StripePendingCharge for charges left for manual entry
class StripeChargeImporter
  Result = Struct.new(:status, :donations, :reason, keyword_init: true)
  Allocation = Struct.new(:amount, :child, :project, :subscription_id, keyword_init: true)

  class PendingError < StandardError; end

  SPONSORSHIP_PATTERN = StripePaymentImportService::SPONSORSHIP_PATTERN
  GENERAL_PATTERN = /General Monthly Donation/i
  CAMPAIGN_PATTERN = StripePaymentImportService::CAMPAIGN_PATTERN
  HAND_ENTRY_DATE_WINDOW = 2

  def initialize(charge, gateway:)
    @charge = charge
    @gateway = gateway
  end

  def import
    return Result.new(status: :ignored, donations: [], reason: ignore_reason) if ignore_reason

    plan = build_plan
    within_charge_lock { apply(plan) }
  end

  private

  attr_reader :charge, :gateway

  def ignore_reason
    return "not successful" unless charge[:status] == "succeeded" && charge[:paid]

    "fully refunded" if charge[:refunded]
  end

  # Gathers everything from Stripe before opening the database transaction.
  def build_plan
    raise PendingError, "Charged in #{charge[:currency].to_s.upcase}, not USD" unless charge[:currency].to_s.casecmp?("usd")

    donor = find_donor
    raise PendingError, "New donor. Add them with the donor form, then enter this donation by hand" unless donor

    invoice = gateway.invoice_for_charge(charge)
    { donor: donor, invoice: invoice, allocations: allocations_for(invoice) }
  rescue PendingError => error
    { pending_reason: error.message }
  end

  def apply(plan)
    if Donation.exists?(stripe_charge_id: charge[:id])
      StripePendingCharge.where(stripe_charge_id: charge[:id]).delete_all
      return Result.new(status: :already_imported, donations: [])
    end

    return mark_pending(plan[:pending_reason]) if plan[:pending_reason]

    record_donations(plan)
  end

  def within_charge_lock(&block)
    ActiveRecord::Base.transaction do
      lock_key = Zlib.crc32("stripe_charge:#{charge[:id]}")
      ActiveRecord::Base.connection.execute(
        ActiveRecord::Base.sanitize_sql_array([ "SELECT pg_advisory_xact_lock(?)", lock_key ])
      )
      block.call
    end
  end

  def record_donations(plan)
    linked_any = false
    used_ids = []

    donations = plan[:allocations].map do |allocation|
      existing = hand_entered_match(plan[:donor], allocation, used_ids)
      if existing
        linked_any = true
        used_ids << existing.id
        existing.update!(stripe_attributes(plan[:invoice], allocation))
        existing
      else
        create_donation(plan[:donor], plan[:invoice], allocation)
      end
    end

    StripePendingCharge.where(stripe_charge_id: charge[:id]).delete_all
    Result.new(status: linked_any ? :linked : :imported, donations: donations)
  end

  def create_donation(donor, invoice, allocation)
    Donation.create!(
      donor: donor,
      amount: allocation.amount,
      date: charge_date,
      child_id: allocation.child&.id,
      project: allocation.child ? nil : allocation.project,
      payment_method: :stripe,
      status: :succeeded,
      **stripe_attributes(invoice, allocation)
    )
  end

  def stripe_attributes(invoice, allocation)
    {
      stripe_charge_id: charge[:id],
      stripe_customer_id: customer_id,
      stripe_subscription_id: allocation.subscription_id,
      stripe_invoice_id: invoice&.dig(:id)
    }
  end

  def hand_entered_match(donor, allocation, used_ids)
    scope = Donation.where(
      donor_id: donor.id,
      amount: allocation.amount,
      payment_method: :stripe,
      stripe_charge_id: nil,
      date: (charge_date - HAND_ENTRY_DATE_WINDOW)..(charge_date + HAND_ENTRY_DATE_WINDOW)
    ).where.not(id: used_ids)

    scope = if allocation.child
      scope.where(child_id: allocation.child.id)
    else
      scope.where(project_id: hand_entry_project_ids(allocation.project), sponsorship_id: nil)
    end

    scope.order(Arel.sql(Donation.sanitize_sql_array([ "ABS(date - ?::date)", charge_date ]))).first
  end

  # The app shows a donation without a project as General Donation, and most
  # hand-entered general donations are saved that way, so both count as a match.
  def hand_entry_project_ids(project)
    project == general_donation_project ? [ project.id, nil ] : [ project.id ]
  end

  def mark_pending(reason)
    pending = StripePendingCharge.find_or_initialize_by(stripe_charge_id: charge[:id])
    pending.update!(
      stripe_customer_id: customer_id,
      donor_name: donor_name,
      donor_email: donor_email,
      amount: charge[:amount],
      charge_date: charge_date,
      description: charge[:description],
      reason: reason
    )
    Result.new(status: :pending, donations: [], reason: reason)
  end

  # --- Donor ---------------------------------------------------------------

  def find_donor
    donor = Donation.where(stripe_customer_id: customer_id).first&.donor if customer_id.present?
    donor ||= Donor.where(merged_into_id: nil).find_by("LOWER(email) = ?", donor_email.downcase) if donor_email.present?
    donor ||= Donor.find_by("LOWER(email) = ?", donor_email.downcase) if donor_email.present?
    follow_merge_chain(donor)
  end

  def follow_merge_chain(donor)
    donor = Donor.find(donor.merged_into_id) while donor&.merged_into_id.present?
    donor
  end

  def customer_id
    value = charge[:customer]
    value.is_a?(Hash) ? value[:id] : value
  end

  def customer
    return @customer if defined?(@customer)

    @customer = charge[:customer].is_a?(Hash) ? charge[:customer] : gateway.customer(customer_id)
  end

  def donor_email
    @donor_email ||= [
      charge.dig(:billing_details, :email),
      charge[:receipt_email],
      customer&.dig(:email)
    ].find(&:present?)
  end

  def donor_name
    charge.dig(:billing_details, :name).presence || customer&.dig(:name)
  end

  def charge_date
    Time.at(charge[:created]).utc.to_date
  end

  # --- Child or project ----------------------------------------------------

  def allocations_for(invoice)
    return [ one_off_allocation ] unless invoice

    allocations = invoice[:lines].reject { |line| line[:amount].to_i <= 0 }.map { |line| line_allocation(invoice, line) }
    raise PendingError, "Invoice has no paid lines" if allocations.empty?

    reconcile_amounts(allocations)
  end

  def one_off_allocation
    child = child_from_metadata(charge[:metadata])
    project = project_from_metadata(charge[:metadata]) || general_donation_project
    Allocation.new(amount: charge[:amount], child: child, project: project)
  end

  def line_allocation(invoice, line)
    subscription_id = line.dig(:parent, :subscription_item_details, :subscription) ||
      invoice.dig(:parent, :subscription_details, :subscription)
    price = gateway.price(line.dig(:pricing, :price_details, :price))
    metadata = merged_metadata(invoice, line, price)
    allocation = Allocation.new(amount: line[:amount], subscription_id: subscription_id)

    allocation.child = child_from_metadata(metadata)
    allocation.project = project_from_metadata(metadata) unless allocation.child
    return allocation if allocation.child || allocation.project

    assign_from_label(allocation, plan_label(price, line), subscription_id.present?)
    allocation
  end

  def merged_metadata(invoice, line, price)
    [
      invoice.dig(:parent, :subscription_details, :metadata),
      price&.dig(:metadata),
      line[:metadata]
    ].compact.reduce({}) { |all, metadata| all.merge(metadata.to_h.transform_keys(&:to_sym)) }
  end

  def assign_from_label(allocation, label, from_subscription)
    if (match = label.to_s.match(SPONSORSHIP_PATTERN))
      allocation.child = child_by_name(match[1])
    elsif label.to_s.match?(GENERAL_PATTERN) || !from_subscription
      allocation.project = general_donation_project
    elsif (match = label.to_s.match(CAMPAIGN_PATTERN))
      allocation.project = Project.find_by(title: "Campaign #{match[1]}") ||
        raise(PendingError, "Campaign #{match[1]} isn't a project in the tracker")
    else
      raise PendingError, "Plan \"#{label}\" isn't one the sync recognizes"
    end
  end

  # The price nickname is the plan label used in Stripe exports. The line
  # description reads like "1 × <label> (at $100.00 / month)".
  def plan_label(price, line)
    price&.dig(:nickname).presence ||
      line[:description].to_s.sub(/\A\d+\s*[×x]\s*/, "").sub(/\s*\(at .*\)\z/, "")
  end

  def child_by_name(names)
    names = names.split(",").map(&:strip).reject(&:blank?)
    raise PendingError, "Plan names more than one child (#{names.join(', ')})" if names.size > 1

    matches = Child.where("LOWER(name) = ?", names.first.to_s.downcase).to_a
    raise PendingError, "#{names.first} isn't a child in the tracker yet. Add the child with the form, then enter this donation" if matches.empty?
    raise PendingError, "More than one child is named #{names.first}" if matches.size > 1

    matches.first
  end

  def child_from_metadata(metadata)
    child_id = metadata.to_h.transform_keys(&:to_sym)[:child_id]
    child_id.present? ? Child.find_by(id: child_id) : nil
  end

  def project_from_metadata(metadata)
    project_id = metadata.to_h.transform_keys(&:to_sym)[:project_id]
    project = project_id.present? ? Project.find_by(id: project_id) : nil
    project unless project&.project_type_sponsorship?
  end

  def general_donation_project
    Project.find_or_create_by!(title: "General Donation") do |project|
      project.project_type = :general
      project.system = true
    end
  end

  # Invoice lines are list prices. With one line, the charge amount is what
  # was paid. With several, they must add up to the charge.
  def reconcile_amounts(allocations)
    if allocations.size == 1
      allocations.first.amount = charge[:amount]
      return allocations
    end

    total = allocations.sum(&:amount)
    return allocations if total == charge[:amount]

    raise PendingError, "Invoice lines add up to #{format_cents(total)} but the charge was #{format_cents(charge[:amount])}"
  end

  def format_cents(cents)
    format("$%.2f", cents / 100.0)
  end
end
