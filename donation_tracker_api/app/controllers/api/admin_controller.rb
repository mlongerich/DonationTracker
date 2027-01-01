# frozen_string_literal: true

# Handles Stripe CSV imports and the automatic sync's review list via web interface.
#
# This controller provides:
# - Stripe CSV import (reuses StripeCsvBatchImporter from rake task)
# - Creates both donors and donations (via DonorService internally)
# - Stripe charges the automatic sync left for manual entry (StripePendingCharge)
#
# No business logic here - service handles all import logic.
#
# @see StripeCsvBatchImporter for Stripe import logic
# @see lib/tasks/stripe_import.rake for CLI equivalent
# @see StripeDonationSyncService for the automatic sync
module Api
  class AdminController < ApplicationController
    def stripe_pending_charges
      charges = StripePendingCharge.order(charge_date: :desc, id: :desc)
      render json: {
        stripe_pending_charges: charges.map do |charge|
          charge.as_json(only: %i[id stripe_charge_id donor_name donor_email amount charge_date description reason])
        end
      }
    end

    def import_stripe_payments
      # Save uploaded file temporarily (StripeCsvBatchImporter needs file path)
      # Use binary mode to preserve original encoding (handles non-UTF-8 CSV files)
      temp_file = Tempfile.new([ "stripe_import", ".csv" ])
      temp_file.binmode
      temp_file.write(params[:file].read)
      temp_file.rewind

      # Reuse existing service (same as rake task!)
      importer = StripeCsvBatchImporter.new(temp_file.path)
      result = importer.import

      render json: {
        success_count: result[:succeeded_count],
        skipped_count: result[:skipped_count],
        failed_count: result[:failed_count],
        needs_attention_count: result[:needs_attention_count],
        errors: result[:errors].map { |e| { row: e[:row], error: e[:message] } }
      }
    rescue StandardError => e
      render json: { error: "Import failed: #{e.message}" }, status: :internal_server_error
    ensure
      temp_file&.close
      temp_file&.unlink
    end
  end
end
