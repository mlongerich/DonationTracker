# frozen_string_literal: true

# Finds the donor behind a Stripe charge, or creates one and flags it for review.
#
# Matching order:
# 1. Stripe customer ID, through an earlier donation
# 2. Email, ignoring case
# Merged donors follow the merge to the donor they were merged into.
#
# A donor is only created when Stripe has an email for them. When an active
# donor already has the same name, the flag names them as a possible duplicate.
#
# @example
#   matcher = StripeDonorMatcher.new(charge_id: "ch_1", customer_id: "cus_1", name: "Jane", email: "jane@example.com")
#   donor = matcher.find || matcher.create!
#
# @see StripeChargeImporter for the rest of the import
# @see StripeReviewFlag for the review flag
class StripeDonorMatcher
  def initialize(charge_id:, customer_id:, name:, email:)
    @charge_id = charge_id
    @customer_id = customer_id
    @name = name
    @email = email
  end

  def find
    follow_merge_chain(find_by_customer || find_by_email)
  end

  # Raises PendingError when Stripe doesn't have enough to create a donor.
  def ensure_creatable!
    return if email.present?

    raise StripeChargeImporter::PendingError,
          "New donor without an email in Stripe. Add the donor with the form, then enter this donation by hand"
  end

  def create!
    ensure_creatable!
    same_name = donors_with_same_name.to_a
    donor = Donor.create!(name: name, email: email)
    StripeReviewFlag.create!(record: donor, stripe_charge_id: charge_id, reason: review_reason(same_name))
    donor
  rescue ActiveRecord::RecordInvalid => error
    raise StripeChargeImporter::PendingError, "Couldn't create the donor. #{error.message}"
  end

  def donors_with_same_name
    return Donor.none if name.blank?

    Donor.kept.where("LOWER(name) = ?", name.strip.downcase)
  end

  private

  attr_reader :charge_id, :customer_id, :name, :email

  def find_by_customer
    Donation.where(stripe_customer_id: customer_id).first&.donor if customer_id.present?
  end

  def find_by_email
    return if email.blank?

    matches = Donor.where("LOWER(email) = ?", email.downcase)
    matches.find_by(merged_into_id: nil) || matches.first
  end

  def follow_merge_chain(donor)
    donor = Donor.find(donor.merged_into_id) while donor&.merged_into_id.present?
    donor
  end

  def review_reason(same_name)
    return "New donor from Stripe" if same_name.empty?

    "New donor from Stripe. Possible duplicate of #{same_name.map { |donor| "#{donor.name} (#{donor.email})" }.join(', ')}"
  end
end
