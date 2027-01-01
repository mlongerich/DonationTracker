# frozen_string_literal: true

require "rails_helper"

RSpec.describe StripeGateway do
  around do |example|
    original = Stripe.api_key
    Stripe.api_key = "rk_test_123"
    example.run
  ensure
    Stripe.api_key = original
  end

  let(:gateway) { described_class.new }

  def list_of(*items)
    Stripe::ListObject.construct_from(object: "list", data: items, has_more: false, url: "/v1/test")
  end

  it "refuses to start without an API key" do
    Stripe.api_key = nil

    expect { described_class.new }.to raise_error(StripeGateway::NotConfiguredError)
  end

  describe "#invoice_for_charge" do
    it "treats a charge without a PaymentIntent as one-off" do
      expect(gateway.invoice_for_charge({ id: "ch_1", payment_intent: nil })).to be_nil
    end

    it "finds the invoice through the charge's PaymentIntent" do
      allow(Stripe::InvoicePayment).to receive(:list).and_return(list_of({ id: "inpay_1", invoice: "in_1" }))
      allow(Stripe::Invoice).to receive(:retrieve).with("in_1").and_return(
        Stripe::Invoice.construct_from(id: "in_1", lines: { object: "list", data: [ { amount: 100 } ], has_more: false, url: "/v1/invoices/in_1/lines" })
      )
      gateway.invoice_for_charge({ id: "ch_1", payment_intent: "pi_1" })

      expect(Stripe::InvoicePayment).to have_received(:list)
        .with({ payment: { type: "payment_intent", payment_intent: "pi_1" }, limit: 1 })
    end

    it "returns the invoice with its lines as plain hashes" do
      allow(Stripe::InvoicePayment).to receive(:list).and_return(list_of({ id: "inpay_1", invoice: "in_1" }))
      allow(Stripe::Invoice).to receive(:retrieve).with("in_1").and_return(
        Stripe::Invoice.construct_from(id: "in_1", lines: { object: "list", data: [ { amount: 100 } ], has_more: false, url: "/v1/invoices/in_1/lines" })
      )

      expect(gateway.invoice_for_charge({ id: "ch_1", payment_intent: "pi_1" })[:lines]).to eq([ { amount: 100 } ])
    end

    it "returns nil when the PaymentIntent paid no invoice" do
      allow(Stripe::InvoicePayment).to receive(:list).and_return(list_of)

      expect(gateway.invoice_for_charge({ id: "ch_1", payment_intent: "pi_1" })).to be_nil
    end
  end

  describe "#refunded_charge_ids_since" do
    it "names each refunded charge once" do
      allow(Stripe::Refund).to receive(:list).and_return(
        list_of({ id: "re_1", charge: "ch_1" }, { id: "re_2", charge: "ch_1" }, { id: "re_3", charge: nil })
      )

      expect(gateway.refunded_charge_ids_since(7.days.ago)).to eq(%w[ch_1])
    end
  end

  it "asks Stripe for each price only once" do
    allow(Stripe::Price).to receive(:retrieve).and_return(Stripe::Price.construct_from(id: "price_1", nickname: "Plan"))
    2.times { gateway.price("price_1") }

    expect(Stripe::Price).to have_received(:retrieve).once
  end

  it "treats a deleted customer as unknown" do
    allow(Stripe::Customer).to receive(:retrieve).and_return(Stripe::Customer.construct_from(id: "cus_1", deleted: true))

    expect(gateway.customer("cus_1")).to be_nil
  end
end
