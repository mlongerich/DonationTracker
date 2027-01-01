# frozen_string_literal: true

require "rails_helper"

RSpec.describe "POST /internal/stripe/sync", type: :request do
  let(:token) { "sync-token-123" }
  let(:service) { instance_double(StripeDonationSyncService, sync: { checked: 2, imported: 1, errors: [] }) }

  around do |example|
    original = ENV["STRIPE_SYNC_TOKEN"]
    ENV["STRIPE_SYNC_TOKEN"] = token
    example.run
  ensure
    ENV["STRIPE_SYNC_TOKEN"] = original
  end

  before { allow(StripeDonationSyncService).to receive(:new).and_return(service) }

  def call_sync(auth: "Bearer #{token}", params: {})
    post "/internal/stripe/sync", params: params, headers: { "Authorization" => auth }
  end

  it "runs the sync and returns its counts" do
    call_sync

    expect(response.parsed_body).to eq("checked" => 2, "imported" => 1, "errors" => [])
  end

  it "rejects a wrong token" do
    call_sync(auth: "Bearer wrong")

    expect(response).to have_http_status(:unauthorized)
  end

  it "does not run the sync for a wrong token" do
    call_sync(auth: "Bearer wrong")

    expect(StripeDonationSyncService).not_to have_received(:new)
  end

  it "rejects every request when no token is configured" do
    ENV["STRIPE_SYNC_TOKEN"] = nil
    call_sync(auth: "Bearer ")

    expect(response).to have_http_status(:service_unavailable)
  end

  it "passes a custom lookback, capped at 90 days" do
    call_sync(params: { days: 400 })

    expect(StripeDonationSyncService).to have_received(:new).with(lookback_days: 90)
  end

  it "returns 503 when the Stripe key is missing" do
    allow(StripeDonationSyncService).to receive(:new).and_raise(StripeGateway::NotConfiguredError, "STRIPE_API_KEY is not set")
    call_sync

    expect(response).to have_http_status(:service_unavailable)
  end

  it "returns 502 when Stripe can't be reached" do
    allow(service).to receive(:sync).and_raise(Stripe::APIConnectionError, "down")
    call_sync

    expect(response).to have_http_status(:bad_gateway)
  end
end
