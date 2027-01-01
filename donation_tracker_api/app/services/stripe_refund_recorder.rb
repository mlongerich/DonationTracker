# frozen_string_literal: true

# Applies a Stripe charge's refund to the donations that charge paid for.
#
# - Full refund: every donation is marked refunded. The amount stays as
#   history, and reports leave refunded donations out.
# - Partial refund of one USD donation: the amount is lowered to what was kept.
# - Anything else (a partial refund of several donations or in another
#   currency, or donations that add up to more than the charge): they are
#   marked needs_attention, because it isn't clear which one it was for.
#
# Safe to run again with the same charge. A partial refund is always worked
# out from the charge, never from the donation's current amount, and a
# donation someone has already settled is not sent to review again.
#
# @example
#   StripeRefundRecorder.new(charge_hash, donations).record # => true if anything changed
#
# @see StripeChargeImporter for finding the charge's donations
class StripeRefundRecorder
  def initialize(charge, donations)
    @charge = charge
    @donations = donations
  end

  def record
    return false unless refunded_amount.positive?
    return mark_refunded if charge[:refunded] && !more_than_charged?
    return lower_amount if donations.one? && usd? && !charge[:refunded]

    send_to_review
  end

  private

  attr_reader :charge, :donations

  def refunded_amount
    charge[:amount_refunded].to_i
  end

  def usd?
    charge[:currency].to_s.casecmp?("usd")
  end

  # The older CSV import could store one charge's ID on two children's donations.
  def more_than_charged?
    usd? && donations.sum(&:amount) > charge[:amount]
  end

  def mark_refunded
    change(donations.reject(&:refunded?)) { { status: :refunded } }
  end

  def lower_amount
    kept = charge[:amount] - refunded_amount
    change(donations.reject { |donation| donation.refunded? || donation.amount == kept }) { { amount: kept } }
  end

  def send_to_review
    reason = "Stripe refunded #{money(refunded_amount)} of #{money(charge[:amount])}. " \
             "Check which donation it was for"
    unsettled = donations.reject { |donation| donation.refunded? || donation.needs_attention_reason == reason }
    change(unsettled) { { status: :needs_attention, needs_attention_reason: reason } }
  end

  def change(affected)
    affected.each { |donation| donation.update!(yield) }
    affected.any?
  end

  def money(cents)
    return format("$%.2f", cents / 100.0) if usd?

    format("%.2f %s", cents / 100.0, charge[:currency].to_s.upcase)
  end
end
