# frozen_string_literal: true

# Lists and clears the "please check" flags on donors and children that the
# Stripe import created.
#
# This controller provides:
# - Index endpoint with every record still waiting for a check, newest first
# - Destroy endpoint that clears one flag and keeps the record
#
# @example Mark a new donor as checked
#   DELETE /api/stripe_review_flags/12
#
# @see StripeReviewFlag for what a flag means
# @see StripeReviewFlagPresenter for response format
module Api
  class StripeReviewFlagsController < ApplicationController
    def index
      flags = StripeReviewFlag.needing_review.includes(:record).order(id: :desc)
      render json: { stripe_review_flags: CollectionPresenter.new(flags, StripeReviewFlagPresenter).as_json }
    end

    def destroy
      StripeReviewFlag.find(params[:id]).destroy!
      head :no_content
    end
  end
end
