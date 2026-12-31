# frozen_string_literal: true

# A successful Stripe charge that the automatic sync could not add as a donation.
#
# The sync leaves a charge here when it cannot decide safely, for example:
# - the donor is new (donors are created through the app's form)
# - the sponsored child is not in the tracker yet
# - the plan label is not one the sync recognizes
#
# Every sync run retries these charges. When an admin enters the donation by
# hand, the next run matches it (donor, amount, child or project, date), copies
# the Stripe IDs onto it and deletes the pending row.
#
# @example List charges waiting for manual entry
#   StripePendingCharge.order(charge_date: :desc)
#
# @see StripeChargeImporter for the rules that create these rows
# @see StripeDonationSyncService for the retry loop
class StripePendingCharge < ApplicationRecord
  validates :stripe_charge_id, presence: true, uniqueness: true
  validates :amount, presence: true, numericality: { greater_than: 0 }
  validates :charge_date, presence: true
  validates :reason, presence: true
end
