# frozen_string_literal: true

module Webhooks
  # Receives Stripe webhooks so donations appear minutes after a payment.
  #
  # Optional: the daily sync adds the same charges. When both run, the second
  # one finds the charge already imported.
  #
  # Handles charge.succeeded only. Other events are acknowledged and ignored.
  # Every request must carry a valid Stripe signature for STRIPE_WEBHOOK_SECRET.
  #
  # Routed under /api so the existing nginx /api location reaches it. It does
  # not use the app's sign-in token.
  #
  # @example Stripe Dashboard endpoint
  #   https://donations.projectsforasia.com/api/webhooks/stripe
  #
  # @see StripeChargeImporter for the per-charge rules
  class StripeController < ActionController::API
    HANDLED_EVENTS = %w[charge.succeeded].freeze

    def create
      secret = ENV["STRIPE_WEBHOOK_SECRET"].to_s
      return render(json: { error: "Webhook not configured" }, status: :service_unavailable) if secret.blank?

      event = Stripe::Webhook.construct_event(request.body.read, request.headers["Stripe-Signature"].to_s, secret)
      handle(event) if HANDLED_EVENTS.include?(event.type)
      render json: { received: true }
    rescue JSON::ParserError, Stripe::SignatureVerificationError
      render json: { error: "Invalid signature" }, status: :bad_request
    rescue StripeGateway::NotConfiguredError => error
      render json: { error: error.message }, status: :service_unavailable
    end

    private

    # Errors other than the ones above return 500, so Stripe retries later.
    def handle(event)
      charge = event.data.object.to_hash
      result = StripeChargeImporter.new(charge, gateway: StripeGateway.new).import
      Rails.logger.info("Stripe webhook #{event.id} charge #{charge[:id]}: #{result.status} #{result.reason}")
    end
  end
end
