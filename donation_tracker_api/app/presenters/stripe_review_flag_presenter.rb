# frozen_string_literal: true

# Formats StripeReviewFlag objects for JSON API responses.
#
# @example
#   StripeReviewFlagPresenter.new(flag).as_json
#   # => { id: 1, record_type: "Donor", record_id: 5, record_name: "Jane", ... }
#
# @see BasePresenter for inheritance pattern
# @see StripeReviewFlag model
class StripeReviewFlagPresenter < BasePresenter
  def as_json(_options = {})
    record = object.record

    {
      id: object.id,
      record_type: object.record_type,
      record_id: object.record_id,
      record_name: record.name,
      record_email: record.try(:email),
      reason: object.reason,
      created_at: object.created_at
    }
  end
end
