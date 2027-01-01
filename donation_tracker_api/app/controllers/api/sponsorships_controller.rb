# frozen_string_literal: true

# Handles CRUD operations for sponsorships via REST API endpoints.
#
# This controller provides:
# - Index endpoint with pagination and filtering (Ransack)
# - Optional child_id filtering for child-specific sponsorships
# - Create endpoint with donor, child, and project associations
# - Destroy endpoint that hard-deletes when no donations exist, or returns 422 if donations exist
# - End endpoint that soft-ends a sponsorship by setting end_date
# - Reactivate endpoint that clears end_date on an ended sponsorship
# - Update endpoint for monthly_amount and start_date
#
# All responses use SponsorshipPresenter for consistent JSON formatting
# with computed fields like donor_name, child_name, and donations_count.
#
# @example Create a new sponsorship
#   POST /api/sponsorships
#   { "sponsorship": { "donor_id": 1, "child_id": 2, "monthly_amount": 5000, "start_date": "2025-01-01" } }
#
# @see SponsorshipPresenter for response format
# @see PaginationConcern for pagination helpers
# @see RansackFilterable for filtering logic
# @see TICKET-064 for smart sponsorship detection
# @see TICKET-055 for lifecycle actions
module Api
  class SponsorshipsController < ApplicationController
    include PaginationConcern
    include RansackFilterable

    def index
      child_id = params[:child_id]

      if child_id.present?
        child = Child.find(child_id)
        sponsorships = child.sponsorships.includes(:donor, :child)
        json_data = CollectionPresenter.new(sponsorships, SponsorshipPresenter).as_json

        render json: { sponsorships: json_data }, status: :ok
      else
        scope = Sponsorship.includes(:donor, :child).all
        filtered_scope = apply_ransack_filters(scope)
        sponsorships = paginate_collection(filtered_scope.order(created_at: :desc))
        json_data = CollectionPresenter.new(sponsorships, SponsorshipPresenter).as_json

        render json: {
          sponsorships: json_data,
          meta: pagination_meta(sponsorships)
        }, status: :ok
      end
    end

    def create
      sponsorship = Sponsorship.new(sponsorship_params)
      sponsorship.save!
      render json: { sponsorship: SponsorshipPresenter.new(sponsorship).as_json }, status: :created
    end

    def update
      sponsorship = Sponsorship.find(params[:id])
      sponsorship.update!(sponsorship_update_params)
      render json: { sponsorship: SponsorshipPresenter.new(sponsorship).as_json }, status: :ok
    end

    def destroy
      sponsorship = Sponsorship.find(params[:id])

      if sponsorship.has_donations?
        render json: { error: "Cannot delete sponsorship with donations. Use End instead." }, status: :unprocessable_entity
        return
      end

      sponsorship.destroy!
      head :no_content
    end

    def end
      sponsorship = Sponsorship.find(params[:id])
      end_date = params[:end_date].present? ? Date.parse(params[:end_date]) : Date.current

      if end_date > Date.current
        render json: { error: "End date cannot be in the future." }, status: :unprocessable_entity
        return
      end

      sponsorship.update!(end_date: end_date)
      render json: { sponsorship: SponsorshipPresenter.new(sponsorship).as_json }, status: :ok
    end

    def reactivate
      sponsorship = Sponsorship.find(params[:id])

      if sponsorship.active?
        render json: { error: "Sponsorship is already active." }, status: :unprocessable_entity
        return
      end

      sponsorship.update!(end_date: nil)
      render json: { sponsorship: SponsorshipPresenter.new(sponsorship).as_json }, status: :ok
    end

    private

    def sponsorship_params
      params.require(:sponsorship).permit(:donor_id, :child_id, :project_id, :monthly_amount, :start_date)
    end

    def sponsorship_update_params
      params.require(:sponsorship).permit(:monthly_amount, :start_date)
    end
  end
end
