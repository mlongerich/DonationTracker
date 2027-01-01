# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("spec/support/fake_stripe_gateway")

RSpec.describe StripeChargeImportJob do
  include ActiveJob::TestHelper

  let(:gateway) { FakeStripeGateway.new }
  let!(:general) { create(:project, title: "General Donation", system: true) }
  let!(:donor) { create(:donor, email: "donor@example.com") }

  before { allow(StripeGateway).to receive(:new).and_return(gateway) }

  it "imports the charge as Stripe has it now" do
    gateway.add_charge(stripe_charge(id: "ch_job", amount: 2_500))
    described_class.perform_now("ch_job")

    expect(Donation.find_by(stripe_charge_id: "ch_job").amount).to eq(2_500)
  end

  it "does nothing the second time for the same charge" do
    gateway.add_charge(stripe_charge(id: "ch_job"))
    described_class.perform_now("ch_job")

    expect { described_class.perform_now("ch_job") }.not_to change(Donation, :count)
  end

  it "tries again later when Stripe can't be reached" do
    allow(gateway).to receive(:charge).and_raise(Stripe::APIConnectionError, "down")

    expect { described_class.perform_now("ch_job") }.to have_enqueued_job(described_class)
  end
end
