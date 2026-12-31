# frozen_string_literal: true

# Stores Stripe charges the automatic sync could not turn into donations,
# so an admin can enter them by hand. See StripePendingCharge.
class CreateStripePendingCharges < ActiveRecord::Migration[8.0]
  def change
    create_table :stripe_pending_charges do |t|
      t.string :stripe_charge_id, null: false
      t.string :stripe_customer_id
      t.string :donor_name
      t.string :donor_email
      t.integer :amount, null: false
      t.date :charge_date, null: false
      t.text :description
      t.text :reason, null: false
      t.timestamps
    end

    add_index :stripe_pending_charges, :stripe_charge_id, unique: true
  end
end
