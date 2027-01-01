# frozen_string_literal: true

# Thin wrapper around the Stripe API calls the donation sync needs.
#
# Returns plain hashes (symbol keys) so the import logic can be tested
# without Stripe objects. Only reads from Stripe, never writes.
#
# Uses Stripe API version 2025-08-27.basil (pinned by the stripe gem). In this
# version a charge no longer names its invoice, so the invoice is found
# through the InvoicePayment list.
#
# Prices and customers are cached for the life of the gateway, so one sync
# run asks Stripe for each only once.
#
# @example List recent charges
#   StripeGateway.new.each_charge_since(7.days.ago) { |charge| puts charge[:id] }
#
# @see StripeChargeImporter for how charges become donations
# @see StripeDonationSyncService for the scheduled sync
class StripeGateway
  class NotConfiguredError < StandardError; end

  def initialize
    raise NotConfiguredError, "STRIPE_API_KEY is not set" if Stripe.api_key.blank?

    @prices = {}
    @customers = {}
  end

  def each_charge_since(time)
    Stripe::Charge.list({ created: { gte: time.to_i }, limit: 100 }).auto_paging_each do |charge|
      yield charge.to_hash
    end
  end

  # The charges refunded since the given time, however old the charges are.
  def refunded_charge_ids_since(time)
    Stripe::Refund.list({ created: { gte: time.to_i }, limit: 100 })
      .auto_paging_each.filter_map { |refund| stripe_id(refund[:charge]) }.uniq
  end

  def charge(charge_id)
    Stripe::Charge.retrieve(charge_id).to_hash
  end

  # Returns the invoice the charge paid, with all its lines, or nil for a
  # one-off charge.
  def invoice_for_charge(charge)
    # Invoices are always paid through a PaymentIntent, so a charge without
    # one is a one-off payment.
    payment_intent = stripe_id(charge[:payment_intent])
    return nil if payment_intent.blank?

    invoice_payment = Stripe::InvoicePayment.list(
      { payment: { type: "payment_intent", payment_intent: payment_intent }, limit: 1 }
    ).data.first
    return nil unless invoice_payment

    invoice = Stripe::Invoice.retrieve(stripe_id(invoice_payment[:invoice]))
    invoice.to_hash.merge(lines: invoice.lines.auto_paging_each.map(&:to_hash))
  end

  def price(price_id)
    return nil if price_id.blank?

    @prices[price_id] ||= Stripe::Price.retrieve(price_id).to_hash
  end

  def customer(customer_id)
    return nil if customer_id.blank?
    return @customers[customer_id] if @customers.key?(customer_id)

    customer = Stripe::Customer.retrieve(customer_id).to_hash
    @customers[customer_id] = customer[:deleted] ? nil : customer
  end

  private

  def stripe_id(value)
    value.is_a?(Hash) ? value[:id] : value
  end
end
