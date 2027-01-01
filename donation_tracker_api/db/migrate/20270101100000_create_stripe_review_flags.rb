# frozen_string_literal: true

# Marks donors and children the Stripe import created, so an admin can check them.
# See StripeReviewFlag.
class CreateStripeReviewFlags < ActiveRecord::Migration[8.1]
  def change
    create_table :stripe_review_flags do |t|
      t.references :record, polymorphic: true, null: false, index: { unique: true }
      t.string :stripe_charge_id
      t.text :reason, null: false
      t.timestamps
    end
  end
end
