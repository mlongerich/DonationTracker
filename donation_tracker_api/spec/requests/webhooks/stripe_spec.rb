# frozen_string_literal: true

require "rails_helper"

RSpec.describe "POST /api/webhooks/stripe", type: :request do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:secret) { "whsec_test_123" }
  let(:charge) { { id: "ch_1", object: "charge", status: "succeeded", paid: true } }

  around do |example|
    original = ENV["STRIPE_WEBHOOK_SECRET"]
    ENV["STRIPE_WEBHOOK_SECRET"] = secret
    example.run
  ensure
    ENV["STRIPE_WEBHOOK_SECRET"] = original
  end

  def payload(type)
    { id: "evt_1", object: "event", type: type, data: { object: charge } }.to_json
  end

  def deliver(body, signing_secret: secret)
    timestamp = Time.now.to_i
    signature = Stripe::Webhook::Signature.compute_signature(Time.at(timestamp), body, signing_secret)
    post "/api/webhooks/stripe", params: body,
                                 headers: { "Stripe-Signature" => "t=#{timestamp},v1=#{signature}", "CONTENT_TYPE" => "application/json" }
  end

  it "queues the charge's import from a signed charge.succeeded event" do
    expect { deliver(payload("charge.succeeded")) }.to have_enqueued_job(StripeChargeImportJob).with("ch_1")
  end

  it "queues the charge's import from a signed charge.refunded event" do
    expect { deliver(payload("charge.refunded")) }.to have_enqueued_job(StripeChargeImportJob).with("ch_1")
  end

  it "waits a minute before importing, so Stripe can link the charge to its invoice" do
    freeze_time do
      expect { deliver(payload("charge.succeeded")) }
        .to have_enqueued_job(StripeChargeImportJob).at(1.minute.from_now)
    end
  end

  it "acknowledges the event" do
    deliver(payload("charge.succeeded"))

    expect(response).to have_http_status(:ok)
  end

  it "rejects an event signed with another secret" do
    deliver(payload("charge.succeeded"), signing_secret: "whsec_other")

    expect(response).to have_http_status(:bad_request)
  end

  it "does not queue an import for a bad signature" do
    expect { deliver(payload("charge.succeeded"), signing_secret: "whsec_other") }
      .not_to have_enqueued_job(StripeChargeImportJob)
  end

  it "acknowledges other events without importing" do
    expect { deliver(payload("customer.created")) }.not_to have_enqueued_job(StripeChargeImportJob)
  end

  it "returns 503 when the webhook secret isn't set" do
    ENV["STRIPE_WEBHOOK_SECRET"] = nil
    deliver(payload("charge.succeeded"))

    expect(response).to have_http_status(:service_unavailable)
  end
end
