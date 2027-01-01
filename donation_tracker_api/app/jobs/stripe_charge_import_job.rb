# frozen_string_literal: true

# Imports one Stripe charge shortly after its webhook arrives.
#
# The webhook only queues this job, so Stripe gets its answer at once and
# the Stripe API calls happen outside the request. The short delay also lets
# Stripe finish linking a subscription payment to its invoice.
#
# The job reads the charge from the Stripe API by ID instead of trusting the
# webhook payload, so the webhook endpoint's API version doesn't matter.
#
# Runs on the in-process :async adapter (no worker or Redis). A job lost to a
# restart, or one that runs out of retries, is picked up by the scheduled
# sync, which is the backup path.
#
# @example Queue an import
#   StripeChargeImportJob.set(wait: 1.minute).perform_later("ch_123")
#
# @see Webhooks::StripeController for the main path
# @see StripeDonationSyncService for the backup path
class StripeChargeImportJob < ApplicationJob
  queue_as :default

  retry_on Stripe::APIConnectionError, Stripe::RateLimitError, Stripe::APIError, wait: 5.minutes, attempts: 3

  def perform(charge_id)
    gateway = StripeGateway.new
    result = StripeChargeImporter.new(gateway.charge(charge_id), gateway: gateway).import
    Rails.logger.info("Stripe charge #{charge_id}: #{result.status} #{result.reason}".strip)
  end
end
