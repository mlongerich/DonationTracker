# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("spec/support/fake_stripe_gateway")

RSpec.describe StripeDonationSyncService do
  let(:gateway) { FakeStripeGateway.new }
  let!(:general) { create(:project, title: "General Donation", system: true) }
  let!(:donor) { create(:donor, email: "donor@example.com") }

  def sync(lookback_days: 7)
    described_class.new(gateway: gateway, lookback_days: lookback_days).sync
  end

  it "adds the charges created in the lookback window" do
    gateway.add_charge(stripe_charge(id: "ch_recent", created: 2.days.ago))
    gateway.add_charge(stripe_charge(id: "ch_old", created: 30.days.ago))
    sync

    expect(Donation.pluck(:stripe_charge_id)).to eq(%w[ch_recent])
  end

  it "reports what it did" do
    gateway.add_charge(stripe_charge(id: "ch_ok", created: 1.day.ago))
    gateway.add_charge(stripe_charge(id: "ch_failed", created: 1.day.ago, status: "failed", paid: false))
    gateway.add_charge(stripe_charge(id: "ch_no_email", created: 1.day.ago, email: nil, customer: "cus_new"))

    expect(sync).to eq(checked: 3, imported: 1, linked: 0, already_imported: 0, pending: 1, ignored: 1, errors: [])
  end

  it "retries charges left for manual entry after they fall outside the window" do
    gateway.add_charge(stripe_charge(id: "ch_waiting", created: 20.days.ago, email: nil, customer: "cus_late"))
    sync(lookback_days: 30)
    create(:donor, email: "late@example.com")
    gateway.customers["cus_late"] = { id: "cus_late", email: "late@example.com" }
    sync(lookback_days: 7)

    expect(Donation.pluck(:stripe_charge_id)).to eq(%w[ch_waiting])
  end

  it "carries on after one charge fails" do
    gateway.add_charge(stripe_charge(id: "ch_broken", created: 1.day.ago))
    gateway.add_charge(stripe_charge(id: "ch_fine", created: 1.day.ago))
    allow(gateway).to receive(:invoice_for_charge).and_call_original
    allow(gateway).to receive(:invoice_for_charge).with(hash_including(id: "ch_broken"))
                                                  .and_raise(Stripe::APIConnectionError, "timeout")

    expect(sync[:errors]).to eq([ { charge_id: "ch_broken", message: "timeout" } ])
  end

  it "still imports the other charges when one fails" do
    gateway.add_charge(stripe_charge(id: "ch_broken", created: 1.day.ago))
    gateway.add_charge(stripe_charge(id: "ch_fine", created: 1.day.ago))
    allow(gateway).to receive(:invoice_for_charge).and_call_original
    allow(gateway).to receive(:invoice_for_charge).with(hash_including(id: "ch_broken"))
                                                  .and_raise(Stripe::APIConnectionError, "timeout")
    sync

    expect(Donation.pluck(:stripe_charge_id)).to eq(%w[ch_fine])
  end
end
