# frozen_string_literal: true

# Finds the child a Stripe sponsorship plan names, or creates one and flags it
# for review.
#
# Only an exact name (ignoring case) counts as a match, so Somchay is never
# used for Somchai. The new child's flag says when a name is close, in case it
# was a typo.
#
# A plan that names two children is one sponsorship, so it gets one child with
# both names, such as "Sarud and Saran".
#
# @example
#   matcher = StripeChildMatcher.new(names: "Somchai", charge_id: "ch_1")
#   child = matcher.find || matcher.create!
#
# @see StripeChargeImporter for the plan names it reads
# @see StripeReviewFlag for the review flag
class StripeChildMatcher
  NAME_SEPARATOR = /,|&|\s+and\s+/i
  PLAN_PREFIX = /\A\s*Monthly Sponsorship (?:Donation )?for\s+/i
  LONG_NAME_LENGTH = 6

  attr_reader :name

  def initialize(names:, charge_id:)
    parts = names.to_s.split(NAME_SEPARATOR).map { |part| part.sub(PLAN_PREFIX, "").strip }.reject(&:blank?)
    pending!("Plan doesn't name a child") if parts.empty?

    @name = parts.to_sentence(two_words_connector: " and ", last_word_connector: " and ")
    @charge_id = charge_id
  end

  # Returns nil when the child is new.
  def find
    matches = Child.where("LOWER(name) = ?", name.downcase).to_a
    pending!("More than one child is named #{name}") if matches.size > 1

    matches.first
  end

  def create!
    reason = review_reason
    child = Child.create!(name: name)
    StripeReviewFlag.create!(record: child, stripe_charge_id: charge_id, reason: reason)
    child
  end

  private

  attr_reader :charge_id

  def review_reason
    close = close_names
    return "New child from Stripe" if close.empty?

    "New child from Stripe. The name is close to #{close.join(', ')}"
  end

  def close_names
    limit = name.length >= LONG_NAME_LENGTH ? 2 : 1
    Child.order(:name).pluck(:name).select do |other|
      DidYouMean::Levenshtein.distance(name.downcase, other.downcase) <= limit
    end
  end

  def pending!(reason)
    raise StripeChargeImporter::PendingError, reason
  end
end
