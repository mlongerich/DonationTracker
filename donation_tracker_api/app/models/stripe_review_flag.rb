# frozen_string_literal: true

# Marks a donor or child the Stripe import created, until an admin has checked it.
#
# The donation is already imported. The flag only asks someone to confirm the
# name, and to merge the donor if they were in the tracker under another email.
# Deleting the flag means "looks good" and leaves the record as it is.
#
# @example List what still needs a look
#   StripeReviewFlag.needing_review
#
# @see StripeDonorMatcher and StripeChildMatcher, which create these
# @see Api::StripeReviewFlagsController for the admin endpoints
# @see StripePendingCharge for charges that were not imported
class StripeReviewFlag < ApplicationRecord
  belongs_to :record, polymorphic: true

  validates :reason, presence: true

  # Archived and merged records have been dealt with already.
  scope :needing_review, -> {
    where(record_type: "Donor", record_id: Donor.kept.select(:id))
      .or(where(record_type: "Child", record_id: Child.kept.select(:id)))
  }
end
