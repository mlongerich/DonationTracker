# frozen_string_literal: true

require "rails_helper"

RSpec.describe "POST /api/webhooks/stripe", type: :request do
  let(:secret) { "whsec_test_123" }
  let(:charge) { { id: "ch_1", object: "charge", status: "succeeded", paid: true } }
  let(:importer) { instance_double(StripeChargeImporter, import: StripeChargeImporter::Result.new(status: :imported, donations: [])) }

  around do |example|
    original_secret = ENV["STRIPE_WEBHOOK_SECRET"]
    original_key = Stripe.api_key
    ENV["STRIPE_WEBHOOK_SECRET"] = secret
    Stripe.api_key = "rk_test_123"
    example.run
  ensure
    ENV["STRIPE_WEBHOOK_SECRET"] = original_secret
    Stripe.api_key = original_key
  end

  before { allow(StripeChargeImporter).to receive(:new).and_return(importer) }

  def payload(type)
    { id: "evt_1", object: "event", type: type, data: { object: charge } }.to_json
  end

  def deliver(body, signing_secret: secret)
    timestamp = Time.now.to_i
    signature = Stripe::Webhook::Signature.compute_signature(Time.at(timestamp), body, signing_secret)
    post "/api/webhooks/stripe", params: body,
                                 headers: { "Stripe-Signature" => "t=#{timestamp},v1=#{signature}", "CONTENT_TYPE" => "application/json" }
  end

  it "imports the charge from a signed charge.succeeded event" do
    deliver(payload("charge.succeeded"))

    expect(StripeChargeImporter).to have_received(:new).with(hash_including(id: "ch_1"), gateway: an_instance_of(StripeGateway))
  end

  it "acknowledges the event" do
    deliver(payload("charge.succeeded"))

    expect(response).to have_http_status(:ok)
  end

  it "rejects an event signed with another secret" do
    deliver(payload("charge.succeeded"), signing_secret: "whsec_other")

    expect(response).to have_http_status(:bad_request)
  end

  it "does not import an event with a bad signature" do
    deliver(payload("charge.succeeded"), signing_secret: "whsec_other")

    expect(StripeChargeImporter).not_to have_received(:new)
  end

  it "acknowledges other events without importing" do
    deliver(payload("customer.created"))

    expect(StripeChargeImporter).not_to have_received(:new)
  end

  it "returns 503 when the webhook secret isn't set" do
    ENV["STRIPE_WEBHOOK_SECRET"] = nil
    deliver(payload("charge.succeeded"))

    expect(response).to have_http_status(:service_unavailable)
  end
end
