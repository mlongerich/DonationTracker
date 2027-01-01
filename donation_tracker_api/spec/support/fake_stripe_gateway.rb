# frozen_string_literal: true

# In-memory stand-in for StripeGateway, used by the Stripe sync specs.
#
# @example
#   gateway = FakeStripeGateway.new
#   gateway.add_charge(stripe_charge(id: "ch_1"))
#   StripeDonationSyncService.new(gateway: gateway).sync
#
# @see StripeGateway for the real API calls
class FakeStripeGateway
  attr_reader :charges, :invoices, :prices, :customers

  def initialize
    @charges = {}
    @invoices = {}
    @prices = {}
    @customers = {}
    @refunds = []
  end

  def add_charge(charge, invoice: nil)
    charges[charge[:id]] = charge
    invoices[charge[:id]] = invoice if invoice
    charge
  end

  def each_charge_since(time, &block)
    charges.values.select { |charge| charge[:created] >= time.to_i }.each(&block)
  end

  def add_refund(charge_id, created:)
    @refunds << { charge: charge_id, created: created }
  end

  def refunded_charge_ids_since(time)
    @refunds.select { |refund| refund[:created] >= time }.map { |refund| refund[:charge] }.uniq
  end

  def charge(charge_id)
    charges.fetch(charge_id)
  end

  def invoice_for_charge(charge)
    invoices[charge[:id]]
  end

  def price(price_id)
    prices[price_id]
  end

  def customer(customer_id)
    customers[customer_id]
  end
end

# Builders for Stripe API hashes in the 2025-08-27.basil shape.
module StripeHashHelpers
  def stripe_charge(id:, amount: 10_000, email: "donor@example.com", customer: "cus_1", created: Time.current, **overrides)
    {
      id: id,
      object: "charge",
      amount: amount,
      currency: "usd",
      status: "succeeded",
      paid: true,
      refunded: false,
      amount_refunded: 0,
      balance_transaction: "txn_#{id}",
      created: created.to_i,
      customer: customer,
      payment_intent: "pi_#{id}",
      receipt_email: nil,
      description: nil,
      metadata: {},
      billing_details: { email: email, name: "Test Donor" }
    }.merge(overrides)
  end

  def stripe_invoice(id:, lines:, subscription: "sub_1")
    {
      id: id,
      object: "invoice",
      parent: { type: "subscription_details", subscription_details: { subscription: subscription, metadata: {} } },
      lines: lines
    }
  end

  def stripe_line(amount: 10_000, price: "price_1", description: nil, subscription: "sub_1", metadata: {})
    {
      object: "line_item",
      amount: amount,
      description: description,
      metadata: metadata,
      pricing: { type: "price_details", price_details: { price: price } },
      parent: { type: "subscription_item_details", subscription_item_details: { subscription: subscription } }
    }
  end
end

RSpec.configure do |config|
  config.include StripeHashHelpers
end
