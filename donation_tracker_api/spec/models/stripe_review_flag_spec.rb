# frozen_string_literal: true

require "rails_helper"

RSpec.describe StripeReviewFlag, type: :model do
  def flag(record)
    described_class.create!(record: record, reason: "New donor from Stripe", stripe_charge_id: "ch_1")
  end

  it "requires a reason" do
    expect(described_class.new(record: create(:donor), reason: nil)).not_to be_valid
  end

  it "is removed with its donor" do
    donor = create(:donor)
    flag(donor)

    expect { donor.destroy! }.to change(described_class, :count).by(-1)
  end

  it "is removed with its child" do
    child = create(:child)
    flag(child)

    expect { child.destroy! }.to change(described_class, :count).by(-1)
  end

  it "needs review while its donor is active" do
    expect(described_class.needing_review).to eq([ flag(create(:donor)) ])
  end

  it "does not need review once its donor was archived or merged" do
    flag(create(:donor)).record.discard

    expect(described_class.needing_review).to be_empty
  end
end
