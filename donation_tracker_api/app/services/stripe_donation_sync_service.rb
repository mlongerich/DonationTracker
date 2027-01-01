# frozen_string_literal: true

# Backup path for Stripe donations. Runs once a day from the server's cron.
#
# The webhook (Webhooks::StripeController) adds charges within minutes. This
# sync catches anything it missed, such as an import job lost to a restart.
#
# Each run:
# 1. Lists every Stripe charge created in the lookback window (default 7 days)
#    and hands each to StripeChargeImporter.
# 2. Retries every StripePendingCharge outside that window, so a charge left
#    for manual entry is picked up once the donor or child exists, or once the
#    donation has been entered by hand.
# 3. Checks every other charge refunded in the window, however old the charge,
#    so a refund the webhook missed still reaches the donation.
#
# Already imported charges are skipped, so overlapping windows are safe.
# An error on one charge is recorded and the run carries on.
#
# @example Run a sync
#   StripeDonationSyncService.new.sync
#   # => { checked: 12, imported: 3, linked: 1, already_imported: 7,
#   #      pending: 1, ignored: 0, refunded: 0, errors: [] }
#
# @see StripeChargeImporter for the per-charge rules
# @see Internal::StripeSyncController for the endpoint cron calls
# @see Webhooks::StripeController for the main path
class StripeDonationSyncService
  DEFAULT_LOOKBACK_DAYS = 7
  COUNTED_STATUSES = %i[imported linked already_imported pending ignored refunded].freeze

  def initialize(gateway: StripeGateway.new, lookback_days: DEFAULT_LOOKBACK_DAYS)
    @gateway = gateway
    @since = lookback_days.to_i.days.ago
    @counts = COUNTED_STATUSES.index_with(0)
    @errors = []
    @seen = Set.new
  end

  def sync
    gateway.each_charge_since(since) { |charge| process(charge) }
    retry_pending_charges
    process_refunded_charges

    { checked: seen.size, **counts, errors: errors }
  end

  private

  attr_reader :gateway, :since, :counts, :errors, :seen

  def retry_pending_charges
    process_by_id(StripePendingCharge.pluck(:stripe_charge_id))
  end

  def process_refunded_charges
    process_by_id(gateway.refunded_charge_ids_since(since))
  rescue Stripe::StripeError => error
    errors << { charge_id: "refunds", message: error.message }
    Rails.logger.error("Stripe sync couldn't list refunds: #{error.class}: #{error.message}")
  end

  def process_by_id(charge_ids)
    (charge_ids - seen.to_a).each do |charge_id|
      process(gateway.charge(charge_id))
    rescue Stripe::StripeError => error
      record_error(charge_id, error)
    end
  end

  def process(charge)
    seen << charge[:id]
    result = StripeChargeImporter.new(charge, gateway: gateway).import
    counts[result.status] += 1
  rescue StandardError => error
    record_error(charge[:id], error)
  end

  def record_error(charge_id, error)
    seen << charge_id
    errors << { charge_id: charge_id, message: error.message }
    Rails.logger.error("Stripe sync failed for #{charge_id}: #{error.class}: #{error.message}")
  end
end
