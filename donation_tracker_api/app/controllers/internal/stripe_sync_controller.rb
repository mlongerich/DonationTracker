# frozen_string_literal: true

module Internal
  # Runs the Stripe donation sync when the server's scheduler calls it.
  #
  # Not routed through nginx: only reachable on the API port from the server
  # itself (see deployment/scripts/stripe-sync.sh). Also protected by a shared
  # token, STRIPE_SYNC_TOKEN, sent as a Bearer token.
  #
  # Returns the run's counts as JSON. 503 when the sync isn't configured,
  # 502 when Stripe can't be reached.
  #
  # @example Trigger a sync from the server
  #   curl -X POST -H "Authorization: Bearer $STRIPE_SYNC_TOKEN" \
  #     http://127.0.0.1:3001/internal/stripe/sync
  #
  # @see StripeDonationSyncService for what a run does
  class StripeSyncController < ActionController::API
    MAX_LOOKBACK_DAYS = 90

    before_action :authenticate_scheduler

    def create
      result = StripeDonationSyncService.new(lookback_days: lookback_days).sync
      Rails.logger.info("Stripe sync: #{result.except(:errors).to_json} errors=#{result[:errors].size}")
      render json: result
    rescue StripeGateway::NotConfiguredError => error
      render json: { error: error.message }, status: :service_unavailable
    rescue Stripe::StripeError => error
      Rails.logger.error("Stripe sync could not reach Stripe: #{error.message}")
      render json: { error: "Stripe request failed: #{error.message}" }, status: :bad_gateway
    end

    private

    def authenticate_scheduler
      expected = ENV["STRIPE_SYNC_TOKEN"].to_s
      return render(json: { error: "STRIPE_SYNC_TOKEN is not set" }, status: :service_unavailable) if expected.blank?

      provided = request.headers["Authorization"].to_s.delete_prefix("Bearer ")
      return if ActiveSupport::SecurityUtils.secure_compare(provided, expected)

      render json: { error: "Unauthorized" }, status: :unauthorized
    end

    def lookback_days
      days = params[:days].presence&.to_i || StripeDonationSyncService::DEFAULT_LOOKBACK_DAYS
      days.clamp(1, MAX_LOOKBACK_DAYS)
    end
  end
end
