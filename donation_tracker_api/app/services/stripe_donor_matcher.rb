# frozen_string_literal: true

# Finds the donor behind a Stripe charge, or creates one and flags it for review.
#
# Matching order:
# 1. Stripe customer ID, through an earlier donation
# 2. Email, ignoring case
# Merged donors follow the merge to the donor they were merged into.
#
# A donor without an email gets the same placeholder the donor form gives
# (Donor#set_defaults builds it from the phone, then the address, then the
# name), and a donor who already has that placeholder is reused.
#
# When an active donor already has the same name, the new donor's flag names
# them as a possible duplicate.
#
# @example
#   matcher = StripeDonorMatcher.new(charge_id: "ch_1", customer_id: "cus_1",
#                                    attributes: { name: "Jane", email: "jane@example.com" })
#   donor = matcher.find || matcher.create!
#
# @see StripeChargeImporter for the rest of the import
# @see Donor for the placeholder email rules
# @see StripeReviewFlag for the review flag
class StripeDonorMatcher
  # Dropped when the app would reject them, so a bad zip code doesn't block a donation.
  OPTIONAL_CHECKED_FIELDS = %i[phone zip_code].freeze

  def initialize(charge_id:, customer_id:, attributes:)
    @charge_id = charge_id
    @customer_id = customer_id
    @attributes = attributes
  end

  def find
    follow_merge_chain(find_by_customer || find_by_email)
  end

  def create!
    same_name = donors_with_same_name.to_a
    donor = Donor.create!(usable_attributes)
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

  attr_reader :charge_id, :customer_id, :attributes

  def name
    attributes[:name]
  end

  def email
    @email ||= attributes[:email].presence || Donor.new(usable_attributes).tap(&:valid?).email
  end

  def usable_attributes
    @usable_attributes ||= begin
      rejected = Donor.new(attributes).tap(&:valid?).errors.attribute_names & OPTIONAL_CHECKED_FIELDS
      attributes.except(*rejected)
    end
  end

  def find_by_customer
    Donation.where(stripe_customer_id: customer_id).first&.donor if customer_id.present?
  end

  def find_by_email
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
