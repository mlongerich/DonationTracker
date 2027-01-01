# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::StripeReviewFlags", type: :request do
  let(:child) { create(:child, name: "Somchai") }
  let!(:flag) { StripeReviewFlag.create!(record: child, reason: "New child from Stripe", stripe_charge_id: "ch_1") }

  describe "GET /api/stripe_review_flags" do
    it "lists records the Stripe import created" do
      get "/api/stripe_review_flags"

      expect(response.parsed_body["stripe_review_flags"].first)
        .to include("id" => flag.id, "record_type" => "Child", "record_id" => child.id,
                    "record_name" => "Somchai", "record_email" => nil, "reason" => "New child from Stripe")
    end

    it "includes a donor's email" do
      flag.update!(record: create(:donor, email: "new@example.com"))
      get "/api/stripe_review_flags"

      expect(response.parsed_body["stripe_review_flags"].first["record_email"]).to eq("new@example.com")
    end
  end

  it "hides a donor's placeholder email, as the rest of the app does" do
    flag.update!(record: create(:donor, email: "WalkIn@mailinator.com"))
    get "/api/stripe_review_flags"

    expect(response.parsed_body["stripe_review_flags"].first["record_email"]).to be_nil
  end

  describe "DELETE /api/stripe_review_flags/:id" do
    it "clears the flag" do
      expect { delete "/api/stripe_review_flags/#{flag.id}" }.to change(StripeReviewFlag, :count).by(-1)
    end

    it "keeps the flagged record" do
      expect { delete "/api/stripe_review_flags/#{flag.id}" }.not_to change(Child, :count)
    end

    it "returns 404 for an unknown flag" do
      delete "/api/stripe_review_flags/0"

      expect(response).to have_http_status(:not_found)
    end
  end
end
