# frozen_string_literal: true

# Finds the child a Stripe sponsorship plan names, or creates one and flags it
# for review.
#
# Only an exact name (ignoring case) counts as a match. A name that is close to
# an existing child's, such as Somchai and Somchay, is never guessed at. It
# raises PendingError so an admin can decide whether it is a typo.
#
# @example
#   matcher = StripeChildMatcher.new(names: "Somchai", charge_id: "ch_1")
#   child = matcher.find || matcher.create!
#
# @see StripeChargeImporter for the plan names it reads
# @see StripeReviewFlag for the review flag
class StripeChildMatcher
  NAME_SEPARATOR = /,|&|\s+and\s+/i
  LONG_NAME_LENGTH = 6

  attr_reader :name

  def initialize(names:, charge_id:)
    split = names.to_s.split(NAME_SEPARATOR).map(&:strip).reject(&:blank?)
    pending!("Plan names more than one child (#{split.join(', ')})") if split.size > 1
    pending!("Plan doesn't name a child") if split.empty?

    @name = split.first
    @charge_id = charge_id
  end

  # Returns nil when the child is new and safe to create.
  def find
    matches = Child.where("LOWER(name) = ?", name.downcase).to_a
    pending!("More than one child is named #{name}") if matches.size > 1
    return matches.first if matches.any?

    close = close_names
    return if close.empty?

    pending!("#{name} isn't a child in the tracker, but the name is close to #{close.join(', ')}. " \
             "Add the child with the form if they are different")
  end

  def create!
    child = Child.create!(name: name)
    StripeReviewFlag.create!(record: child, stripe_charge_id: charge_id, reason: "New child from Stripe")
    child
  end

  private

  attr_reader :charge_id

  def close_names
    limit = name.length >= LONG_NAME_LENGTH ? 2 : 1
    Child.pluck(:name).select do |other|
      DidYouMean::Levenshtein.distance(name.downcase, other.downcase) <= limit
    end
  end

  def pending!(reason)
    raise StripeChargeImporter::PendingError, reason
  end
end
