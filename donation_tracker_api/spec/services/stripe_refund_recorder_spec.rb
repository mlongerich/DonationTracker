# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("spec/support/fake_stripe_gateway")

RSpec.describe StripeRefundRecorder do
  let(:donor) { create(:donor) }

  def donation(amount: 10_000, **attributes)
    create(:donation, :stripe, donor: donor, amount: amount, stripe_charge_id: "ch_1", **attributes)
  end

  def record(donations, **charge)
    described_class.new(stripe_charge(id: "ch_1", **charge), donations).record
  end

  it "changes nothing when the charge has no refund" do
    expect(record([ donation ], amount_refunded: 0)).to be(false)
  end

  describe "full refund" do
    let(:full) { { refunded: true, amount_refunded: 10_000 } }

    it "marks the donation refunded" do
      kept = donation
      record([ kept ], **full)

      expect(kept.reload.status).to eq("refunded")
    end

    it "keeps the donation's amount as history" do
      kept = donation
      record([ kept ], **full)

      expect(kept.reload.amount).to eq(10_000)
    end

    it "marks every donation the charge paid for" do
      pair = [ donation(amount: 5_000), donation(amount: 5_000) ]
      record(pair, **full)

      expect(pair.map { |item| item.reload.status }).to eq(%w[refunded refunded])
    end

    it "sends donations to review when they add up to more than the charge" do
      pair = [ donation, donation ]
      record(pair, **full)

      expect(pair.map { |item| item.reload.status }).to eq(%w[needs_attention needs_attention])
    end

    it "reports no change the second time" do
      kept = donation
      record([ kept ], **full)

      expect(record([ kept.reload ], **full)).to be(false)
    end
  end

  describe "partial refund of one donation" do
    it "lowers the donation to the amount kept" do
      kept = donation
      record([ kept ], amount_refunded: 4_000)

      expect(kept.reload.amount).to eq(6_000)
    end

    it "leaves the donation counted" do
      kept = donation
      record([ kept ], amount_refunded: 4_000)

      expect(kept.reload.status).to eq("succeeded")
    end

    it "does not take the refund off twice" do
      kept = donation
      2.times { record([ kept.reload ], amount_refunded: 4_000) }

      expect(kept.reload.amount).to eq(6_000)
    end

    it "takes a second refund off the original charge" do
      kept = donation
      record([ kept ], amount_refunded: 4_000)
      record([ kept.reload ], amount_refunded: 7_000)

      expect(kept.reload.amount).to eq(3_000)
    end

    it "does not apply a refund in another currency to a dollar amount" do
      kept = donation(amount: 5_994)
      record([ kept ], amount: 200_000, currency: "thb", amount_refunded: 100_000)

      expect(kept.reload.slice(:amount, :status)).to eq("amount" => 5_994, "status" => "needs_attention")
    end
  end

  describe "partial refund of a charge split between several donations" do
    let(:pair) { [ donation(amount: 5_000), donation(amount: 5_000) ] }

    it "sends the donations to review" do
      record(pair, amount_refunded: 5_000)

      expect(pair.map { |item| item.reload.status }).to eq(%w[needs_attention needs_attention])
    end

    it "says how much was refunded" do
      record(pair, amount_refunded: 5_000)

      expect(pair.first.reload.needs_attention_reason).to include("$50.00 of $100.00")
    end

    it "does not ask again once someone has settled it" do
      record(pair, amount_refunded: 5_000)
      pair.first.update!(status: :succeeded)
      record(pair, amount_refunded: 5_000)

      expect(pair.first.reload.status).to eq("succeeded")
    end
  end
end
