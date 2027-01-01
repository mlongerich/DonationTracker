# frozen_string_literal: true

module Webhooks
  # Receives Stripe webhooks. This is the main way donations reach the
  # tracker, within a couple of minutes of each payment.
  #
  # Handles charge.succeeded and charge.refunded. Both carry the charge, and the
  # import reads it fresh from Stripe, so it sees any refund. Other events are
  # acknowledged and ignored.
  # Every request must carry a valid Stripe signature for STRIPE_WEBHOOK_SECRET.
  #
  # The controller only checks the signature and queues StripeChargeImportJob,
  # so Stripe gets a 200 straight away. The scheduled sync is the backup for
  # anything this path misses.
  #
  # Routed under /api so the existing nginx /api location reaches it. It does
  # not use the app's sign-in token.
  #
  # @example Stripe Dashboard endpoint
  #   https://donations.projectsforasia.com/api/webhooks/stripe
  #
  # @see StripeChargeImportJob for the import
  # @see StripeDonationSyncService for the backup path
  class StripeController < ActionController::API
    HANDLED_EVENTS = %w[charge.succeeded charge.refunded].freeze
    IMPORT_DELAY = 1.minute

    def create
      secret = ENV["STRIPE_WEBHOOK_SECRET"].to_s
      return render(json: { error: "Webhook not configured" }, status: :service_unavailable) if secret.blank?

      event = Stripe::Webhook.construct_event(request.body.read, request.headers["Stripe-Signature"].to_s, secret)
      queue_import(event) if HANDLED_EVENTS.include?(event.type)
      render json: { received: true }
    rescue JSON::ParserError, Stripe::SignatureVerificationError
      render json: { error: "Invalid signature" }, status: :bad_request
    end

    private

    def queue_import(event)
      charge_id = event.data.object.id
      StripeChargeImportJob.set(wait: IMPORT_DELAY).perform_later(charge_id)
      Rails.logger.info("Stripe webhook #{event.id}: queued import of #{charge_id}")
    end
  end
end
