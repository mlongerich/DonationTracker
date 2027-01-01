# frozen_string_literal: true

require "zlib"

# Turns one Stripe charge into donations, or leaves it for manual entry.
#
# Rules (the same ones used when entering donations by hand):
# - Only successful charges are stored. Failed charges and charges refunded
#   before they were added are ignored.
# - A refund made after the donation was added is applied to it
#   (StripeRefundRecorder). Older donations are found by the charge's balance
#   transaction ID.
# - Donors are matched by Stripe customer ID (through earlier donations) or by
#   email. A new donor is created from Stripe's details and flagged. Without
#   an email they get the same placeholder as in the donor form.
# - A charge that paid an invoice is split by the invoice's lines, so a donor
#   with one subscription per child gets one donation per child per charge.
# - Sponsorship lines map to a child by metadata child_id, then by the plan name
#   "Monthly Sponsorship Donation for <child>" or "Monthly Sponsorship for
#   <child>". A new child is created and flagged.
# - The Hope House plan goes to its own project.
# - One-off charges, invoice items outside a subscription, and the general plan
#   go to General Donation.
# - A donation already entered by hand (same donor, amount, child or project,
#   payment method Stripe, date within 2 days, no Stripe charge ID) gets the
#   Stripe IDs copied onto it instead of a duplicate. One saved without a
#   project counts as General Donation.
#
# Anything the rules cannot settle becomes a StripePendingCharge with the
# reason, and then no donor or child is created either.
#
# Safe to run twice on the same charge (webhook and daily sync can overlap):
# donations are keyed by stripe_charge_id and imports take turns under one
# Postgres advisory lock, so two charges can't both create the same donor.
#
# @example Import a charge from the Stripe API
#   result = StripeChargeImporter.new(charge_hash, gateway: StripeGateway.new).import
#   result.status # => :imported, :linked, :already_imported, :refunded, :pending or :ignored
#
# @see StripeDonorMatcher and StripeChildMatcher for matching and creating records
# @see StripeRefundRecorder for what a refund does to a donation
# @see StripeGateway for the Stripe API calls
# @see StripeDonationSyncService for the scheduled run
# @see StripePendingCharge for charges left for manual entry
class StripeChargeImporter
  Result = Struct.new(:status, :donations, :reason, keyword_init: true)
  Allocation = Struct.new(:amount, :child, :new_child, :project, :subscription_id, keyword_init: true) do
    def purpose
      (child || new_child)&.name || project.title
    end
  end

  class PendingError < StandardError; end

  SPONSORSHIP_PATTERN = StripePaymentImportService::SPONSORSHIP_PATTERN
  GENERAL_PATTERN = /General Monthly Donation/i
  HOPE_HOUSE_PLAN = "Hope House Monthly Donation"
  CAMPAIGN_PATTERN = StripePaymentImportService::CAMPAIGN_PATTERN
  HAND_ENTRY_DATE_WINDOW = 2
  IMPORT_LOCK_KEY = Zlib.crc32("stripe_charge_import")

  def initialize(charge, gateway:)
    @charge = charge
    @gateway = gateway
  end

  def import
    return ignored("not successful") unless charge[:status] == "succeeded" && charge[:paid]

    within_import_lock { settle_existing } || import_new
  end

  private

  attr_reader :charge, :gateway

  def import_new
    plan = build_plan
    within_import_lock { settle_existing || (charge[:refunded] ? settle_refunded(plan) : record_donations(plan)) }
  rescue PendingError => error
    within_import_lock { settle_existing || (charge[:refunded] ? ignore_refunded : mark_pending(error.message)) }
  end

  def ignored(reason)
    Result.new(status: :ignored, donations: [], reason: reason)
  end

  # Gathers everything from Stripe before opening the database transaction.
  def build_plan
    raise PendingError, "Charged in #{charge[:currency].to_s.upcase}, not USD" unless charge[:currency].to_s.casecmp?("usd")

    donor_matcher.find # reads the customer from Stripe now, outside the lock
    invoice = gateway.invoice_for_charge(charge)
    { invoice: invoice, allocations: allocations_for(invoice) }
  end

  # A charge already in the tracker only needs its refund, if any, applied.
  def settle_existing
    donations = Donation.where(stripe_charge_id: stored_ids).order(:id).to_a
    return if donations.empty?

    clear_pending
    changed = StripeRefundRecorder.new(charge, donations).record
    Result.new(status: changed ? :refunded : :already_imported, donations: donations)
  end

  # Donations from the older CSV import carry the balance transaction ID instead.
  def stored_ids
    balance_transaction = charge[:balance_transaction]
    balance_transaction = balance_transaction[:id] if balance_transaction.is_a?(Hash)
    [ charge[:id], balance_transaction ].compact
  end

  def clear_pending
    StripePendingCharge.where(stripe_charge_id: charge[:id]).delete_all
  end

  # A refunded charge is not added. If it looks entered by hand, someone has to
  # check, because the entry may be for another payment of the same amount
  # (a donor who paid twice and got one back).
  def settle_refunded(plan)
    entries = refunded_hand_entries(plan)
    return ignore_refunded if entries.empty?

    clear_pending
    reason = "Stripe payment #{charge[:id]} for the same amount was refunded. Check whether this is that payment"
    entries.reject { |entry| entry.needs_attention_reason == reason }.each do |entry|
      entry.update!(status: :needs_attention, needs_attention_reason: reason)
    end
    Result.new(status: :pending, donations: entries, reason: reason)
  end

  def refunded_hand_entries(plan)
    donor = donor_matcher.find
    return [] unless donor

    plan[:allocations].each_with_object([]) do |allocation, entries|
      entry = hand_entered_match(donor, allocation, entries.map(&:id))
      entries << entry if entry && !entry.refunded?
    end
  end

  def ignore_refunded
    clear_pending
    ignored("fully refunded")
  end

  def within_import_lock(&block)
    ActiveRecord::Base.transaction do
      ActiveRecord::Base.connection.execute(
        ActiveRecord::Base.sanitize_sql_array([ "SELECT pg_advisory_xact_lock(?)", IMPORT_LOCK_KEY ])
      )
      block.call
    end
  end

  def record_donations(plan)
    donor = find_or_create_donor(plan[:allocations])
    linked_any = false
    used_ids = []

    donations = plan[:allocations].map do |allocation|
      existing = hand_entered_match(donor, allocation, used_ids)
      if existing
        linked_any = true
        used_ids << existing.id
        existing.update!(stripe_attributes(plan[:invoice], allocation))
        existing
      else
        refuse_misfiled_hand_entry(donor, allocation, used_ids)
        create_donation(donor, plan[:invoice], allocation)
      end
    end

    clear_pending
    StripeRefundRecorder.new(charge, donations).record
    Result.new(status: linked_any ? :linked : :imported, donations: donations)
  end

  def create_donation(donor, invoice, allocation)
    child = allocation.child || find_or_create_child(allocation.new_child)
    Donation.create!(
      donor: donor,
      amount: allocation.amount,
      date: charge_date,
      child_id: child&.id,
      project: child ? nil : allocation.project,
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
    return if allocation.new_child

    scope = hand_entries(allocation.amount).where(donor_id: donor.id).where.not(id: used_ids)
    scope = if allocation.child
      scope.where(child_id: allocation.child.id)
    else
      scope.where(project_id: hand_entry_project_ids(allocation.project), sponsorship_id: nil)
    end

    scope.order(Arel.sql(Donation.sanitize_sql_array([ "ABS(date - ?::date)", charge_date ]))).first
  end

  def hand_entries(amount)
    Donation.where(
      amount: amount,
      payment_method: :stripe,
      stripe_charge_id: nil,
      date: (charge_date - HAND_ENTRY_DATE_WINDOW)..(charge_date + HAND_ENTRY_DATE_WINDOW)
    )
  end

  # A sponsorship or project payment typed in as a general donation would be counted twice.
  def refuse_misfiled_hand_entry(donor, allocation, used_ids)
    return if allocation.project == general_donation_project

    misfiled = hand_entries(allocation.amount)
      .where(donor_id: donor.id, sponsorship_id: nil, project_id: hand_entry_project_ids(general_donation_project))
      .where.not(id: used_ids)
    return unless misfiled.exists?

    raise PendingError, "Already entered by hand as a general donation, but the plan is for #{allocation.purpose}. " \
                        "Move that donation there"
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

  def donor_matcher
    @donor_matcher ||= StripeDonorMatcher.new(
      charge_id: charge[:id], customer_id: customer_id,
      attributes: { name: donor_name, email: donor_email, phone: donor_phone, **donor_address }
    )
  end

  # Looks again inside the lock, in case another charge just created the donor.
  def find_or_create_donor(allocations)
    donor_matcher.find || begin
      refuse_hand_entry_under_another_email(allocations)
      donor_matcher.create!
    end
  end

  def refuse_hand_entry_under_another_email(allocations)
    entry = hand_entries(allocations.map(&:amount)).find_by(donor_id: donor_matcher.donors_with_same_name.select(:id))
    return unless entry

    raise PendingError, "Looks already entered by hand for #{entry.donor.name} (#{entry.donor.email}), " \
                        "whose email in Stripe is different"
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

  def donor_phone
    customer&.dig(:phone).presence || charge.dig(:billing_details, :phone)
  end

  def donor_address
    address = charge.dig(:billing_details, :address) || {}
    {
      address_line1: address[:line1],
      address_line2: address[:line2],
      city: address[:city],
      state: address[:state],
      zip_code: address[:postal_code],
      country: address[:country]
    }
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
      assign_child(allocation, match[1])
    elsif label.to_s.strip.casecmp?(HOPE_HOUSE_PLAN)
      allocation.project = hope_house_project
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

  def assign_child(allocation, names)
    matcher = StripeChildMatcher.new(names: names, charge_id: charge[:id])
    allocation.child = matcher.find
    allocation.new_child = matcher unless allocation.child
  end

  def find_or_create_child(new_child)
    new_child && (new_child.find || new_child.create!)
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

  def hope_house_project
    Project.find_or_create_by!(title: HOPE_HOUSE_PLAN) { |project| project.project_type = :general }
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
