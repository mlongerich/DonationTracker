# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("spec/support/fake_stripe_gateway")

RSpec.describe StripeChargeImporter do
  let(:gateway) { FakeStripeGateway.new }
  let!(:general) { create(:project, title: "General Donation", system: true) }
  let!(:donor) { create(:donor, email: "donor@example.com") }
  let(:created) { Time.utc(2026, 12, 4, 20, 3) }

  def import(charge)
    described_class.new(charge, gateway: gateway).import
  end

  def sponsorship_invoice(id:, child_name:, amount: 10_000, subscription: "sub_1", price: "price_#{child_name}")
    gateway.prices[price] = { id: price, nickname: "Monthly Sponsorship Donation for #{child_name}", metadata: {} }
    stripe_invoice(id: id, subscription: subscription,
                   lines: [ stripe_line(amount: amount, price: price, subscription: subscription) ])
  end

  describe "charges that are not stored" do
    it "ignores a failed charge" do
      result = import(stripe_charge(id: "ch_failed", status: "failed", paid: false))

      expect(result.status).to eq(:ignored)
    end

    it "does not create a donation for a failed charge" do
      expect { import(stripe_charge(id: "ch_failed", status: "failed", paid: false)) }
        .not_to change(Donation, :count)
    end

    it "ignores a fully refunded charge" do
      expect(import(stripe_charge(id: "ch_refunded", refunded: true)).status).to eq(:ignored)
    end
  end

  describe "one-off charge from an existing donor" do
    let(:charge) { stripe_charge(id: "ch_oneoff", amount: 5_000, created: created, description: "Thank you") }

    it "adds the donation to General Donation" do
      import(charge)

      expect(Donation.last.project).to eq(general)
    end

    it "keeps the Stripe charge ID" do
      import(charge)

      expect(Donation.last.stripe_charge_id).to eq("ch_oneoff")
    end

    it "uses the charge's UTC date and amount" do
      import(charge)

      expect(Donation.last.slice(:date, :amount, :payment_method, :status))
        .to eq("date" => Date.new(2026, 12, 4), "amount" => 5_000, "payment_method" => "stripe", "status" => "succeeded")
    end

    it "matches the donor by email regardless of case" do
      import(charge.merge(billing_details: { email: "DONOR@example.com" }))

      expect(Donation.last.donor).to eq(donor)
    end

    it "matches the donor by Stripe customer ID from an earlier donation" do
      other = create(:donor, email: "old@example.com")
      create(:donation, :stripe, donor: other, stripe_customer_id: "cus_known", date: 1.year.ago)
      import(charge.merge(customer: "cus_known", billing_details: { email: "new-address@example.com" }))

      expect(Donation.last.donor).to eq(other)
    end

    it "follows a merged donor to the donor it was merged into" do
      survivor = create(:donor, email: "survivor@example.com")
      donor.update!(merged_into_id: survivor.id)
      import(charge)

      expect(Donation.last.donor).to eq(survivor)
    end

    it "falls back to the Stripe customer's email" do
      gateway.customers["cus_1"] = { id: "cus_1", email: "donor@example.com" }
      import(charge.merge(billing_details: { email: nil }))

      expect(Donation.last.donor).to eq(donor)
    end
  end

  describe "sponsorship charge" do
    let!(:child) { create(:child, name: "Buntita") }
    let(:charge) { stripe_charge(id: "ch_sponsor", created: created) }

    before { gateway.add_charge(charge, invoice: sponsorship_invoice(id: "in_1", child_name: "Buntita")) }

    it "adds the donation to the child's sponsorship" do
      import(charge)

      expect(Donation.last.sponsorship.child).to eq(child)
    end

    it "uses the app's own sponsorship flow, which creates the sponsorship project" do
      import(charge)

      expect(Donation.last.project.title).to eq("Sponsor Buntita")
    end

    it "keeps the subscription and invoice IDs" do
      import(charge)

      expect(Donation.last.slice(:stripe_subscription_id, :stripe_invoice_id))
        .to eq("stripe_subscription_id" => "sub_1", "stripe_invoice_id" => "in_1")
    end

    it "records what was charged when a single line's list price differs" do
      import(charge.merge(amount: 9_000))

      expect(Donation.last.amount).to eq(9_000)
    end

    it "matches the child by metadata child_id before the plan name" do
      other = create(:child, name: "Paopaowalee")
      gateway.invoices["ch_sponsor"][:lines].first[:metadata] = { "child_id" => other.id.to_s }
      import(charge)

      expect(Donation.last.sponsorship.child).to eq(other)
    end

    it "reads the plan name from the line description when the price has no nickname" do
      gateway.prices["price_Buntita"][:nickname] = nil
      gateway.invoices["ch_sponsor"][:lines].first[:description] =
        "1 × Monthly Sponsorship Donation for Buntita (at $100.00 / month)"
      import(charge)

      expect(Donation.last.sponsorship.child).to eq(child)
    end
  end

  describe "donor with one subscription per child" do
    let!(:buntita) { create(:child, name: "Buntita") }
    let!(:paopaowalee) { create(:child, name: "Paopaowalee") }
    let(:first_charge) { stripe_charge(id: "ch_a", created: created) }
    let(:second_charge) { stripe_charge(id: "ch_b", created: created + 3.minutes) }

    before do
      gateway.add_charge(first_charge, invoice: sponsorship_invoice(id: "in_a", child_name: "Paopaowalee", subscription: "sub_a"))
      gateway.add_charge(second_charge, invoice: sponsorship_invoice(id: "in_b", child_name: "Buntita", subscription: "sub_b"))
    end

    it "counts each charge once, for the child its invoice paid" do
      import(first_charge)
      import(second_charge)

      expect(Donation.order(:id).map { |donation| [ donation.stripe_charge_id, donation.sponsorship.child.name ] })
        .to eq([ %w[ch_a Paopaowalee], %w[ch_b Buntita] ])
    end
  end

  describe "invoice with several lines" do
    let!(:wan) { create(:child, name: "Wan") }
    let!(:orawan) { create(:child, name: "Orawan") }
    let(:charge) { stripe_charge(id: "ch_multi", amount: 20_000, created: created) }

    before do
      gateway.prices["price_wan"] = { nickname: "Monthly Sponsorship Donation for Wan", metadata: {} }
      gateway.prices["price_orawan"] = { nickname: "Monthly Sponsorship Donation for Orawan", metadata: {} }
    end

    def add_invoice(second_amount)
      gateway.add_charge(charge, invoice: stripe_invoice(id: "in_multi", lines: [
        stripe_line(amount: 10_000, price: "price_wan"),
        stripe_line(amount: second_amount, price: "price_orawan")
      ]))
    end

    it "adds one donation per line when the lines add up to the charge" do
      add_invoice(10_000)

      expect { import(charge) }.to change(Donation, :count).by(2)
    end

    it "leaves the charge for manual entry when the lines don't add up" do
      add_invoice(15_000)

      expect(import(charge).reason).to eq("Invoice lines add up to $250.00 but the charge was $200.00")
    end
  end

  describe "General Monthly Donation plan" do
    let(:charge) { stripe_charge(id: "ch_general", created: created) }

    it "adds the donation to General Donation" do
      gateway.prices["price_general"] = { nickname: "$100 - General Monthly Donation", metadata: {} }
      gateway.add_charge(charge, invoice: stripe_invoice(id: "in_g", lines: [ stripe_line(price: "price_general") ]))
      import(charge)

      expect(Donation.last.project).to eq(general)
    end
  end

  describe "charges left for manual entry" do
    let(:charge) { stripe_charge(id: "ch_pending", amount: 100_000, created: created, email: "new@example.com") }

    before do
      gateway.prices["price_unknown"] = { nickname: "Christmas Hampers", metadata: {} }
      gateway.add_charge(charge, invoice: stripe_invoice(id: "in_unknown", lines: [ stripe_line(amount: 100_000, price: "price_unknown") ]))
    end

    it "does not create the donor when the plan can't be settled" do
      expect { import(charge) }.not_to change(Donor, :count)
    end

    it "records what the admin needs to enter it" do
      import(charge)

      expect(StripePendingCharge.last.slice(:stripe_charge_id, :donor_email, :amount, :charge_date))
        .to eq("stripe_charge_id" => "ch_pending", "donor_email" => "new@example.com",
               "amount" => 100_000, "charge_date" => Date.new(2026, 12, 4))
    end

    it "keeps one pending row when the same charge is seen again" do
      import(charge)

      expect { import(charge) }.not_to change(StripePendingCharge, :count)
    end

    it "leaves a plan it doesn't recognize" do
      gateway.prices["price_odd"] = { nickname: "Christmas Hampers", metadata: {} }
      gateway.add_charge(charge.merge(billing_details: { email: "donor@example.com" }),
                         invoice: stripe_invoice(id: "in_odd", lines: [ stripe_line(price: "price_odd") ]))

      expect(import(gateway.charge("ch_pending")).reason).to eq("Plan \"Christmas Hampers\" isn't one the sync recognizes")
    end

    it "leaves a charge in another currency" do
      expect(import(charge.merge(currency: "thb", billing_details: { email: "donor@example.com" })).reason)
        .to eq("Charged in THB, not USD")
    end

    it "removes the pending row once the charge can be settled" do
      import(charge)
      gateway.prices["price_unknown"][:nickname] = "$1000 - General Monthly Donation"
      import(charge)

      expect(StripePendingCharge.count).to eq(0)
    end
  end

  describe "new donor" do
    let(:charge) { stripe_charge(id: "ch_new_donor", created: created, customer: "cus_new", email: "new@example.com") }

    it "creates the donor from Stripe's name and email" do
      import(charge)

      expect(Donor.last.slice(:name, :email)).to eq("name" => "Test Donor", "email" => "new@example.com")
    end

    it "adds the donation to the new donor" do
      import(charge)

      expect(Donation.last.donor).to eq(Donor.find_by!(email: "new@example.com"))
    end

    it "flags the donor for review" do
      import(charge)

      expect(StripeReviewFlag.last.slice(:record, :reason, :stripe_charge_id))
        .to eq("record" => Donor.last, "reason" => "New donor from Stripe", "stripe_charge_id" => "ch_new_donor")
    end

    it "says who it may duplicate when an active donor has the same name" do
      twin = create(:donor, name: "test donor", email: "twin@example.com")
      import(charge)

      expect(StripeReviewFlag.last.reason)
        .to eq("New donor from Stripe. Possible duplicate of test donor (twin@example.com)")
      expect(twin.reload).to be_kept
    end

    it "creates the donor once for two charges" do
      import(charge)

      expect { import(charge.merge(id: "ch_new_donor_2", customer: "cus_other")) }.not_to change(Donor, :count)
    end

    def no_email(**details)
      charge.merge(billing_details: { email: nil, name: "Walk In", **details })
    end

    it "gives a donor without an email the app's placeholder from their name" do
      import(no_email)

      expect(Donor.last.email).to eq("WalkIn@mailinator.com")
    end

    it "builds the placeholder from the phone number when there is one" do
      import(no_email(phone: "+1 555 123 4567"))

      expect(Donor.last.email).to eq("anonymous-15551234567@mailinator.com")
    end

    it "calls a donor without a name or email Anonymous" do
      import(no_email(name: nil))

      expect(Donor.last.slice(:name, :email)).to eq("name" => "Anonymous", "email" => "Anonymous@mailinator.com")
    end

    it "reuses the donor who already has that placeholder" do
      existing = create(:donor, name: "Walk In", email: "WalkIn@mailinator.com")
      import(no_email)

      expect(Donation.last.donor).to eq(existing)
    end

    it "stores the phone and address Stripe has" do
      import(charge.merge(billing_details: { email: "new@example.com", name: "Jane", phone: nil,
                                             address: { line1: "1 Main St", city: "Albany", state: "NY", postal_code: "12207", country: "US" } }))

      expect(Donor.last.slice(:address_line1, :city, :state, :zip_code, :country))
        .to eq("address_line1" => "1 Main St", "city" => "Albany", "state" => "NY", "zip_code" => "12207", "country" => "US")
    end

    it "drops a zip code the app would reject instead of refusing the donor" do
      import(charge.merge(billing_details: { email: "new@example.com", name: "Jane", address: { postal_code: "nope", country: "US" } }))

      expect(Donor.last.zip_code).to be_nil
    end

    it "leaves the charge pending when the donor can't be saved" do
      result = import(charge.merge(billing_details: { email: "not an email", name: "Walk In" }))

      expect(result.reason).to start_with("Couldn't create the donor")
    end

    it "does not double count a donation entered by hand under another email" do
      twin = create(:donor, name: "Test Donor", email: "twin@example.com")
      create(:donation, :stripe, donor: twin, project: general, amount: 10_000, date: Date.new(2026, 12, 4))

      expect(import(charge).reason)
        .to eq("Looks already entered by hand for Test Donor (twin@example.com), whose email in Stripe is different")
    end
  end

  describe "new child" do
    let(:charge) { stripe_charge(id: "ch_new_child", created: created) }

    def import_plan(label, amount: 10_000)
      gateway.prices["price_plan"] = { nickname: label, metadata: {} }
      gateway.add_charge(charge.merge(amount: amount),
                         invoice: stripe_invoice(id: "in_plan", lines: [ stripe_line(amount: amount, price: "price_plan") ]))
      import(gateway.charge("ch_new_child"))
    end

    it "creates the child named by the plan" do
      import_plan("Monthly Sponsorship Donation for Somchai")

      expect(Child.last.name).to eq("Somchai")
    end

    it "sponsors the new child with the donation" do
      import_plan("Monthly Sponsorship Donation for Somchai")

      expect(Donation.last.sponsorship.child.name).to eq("Somchai")
    end

    it "flags the child for review" do
      import_plan("Monthly Sponsorship Donation for Somchai")

      expect(StripeReviewFlag.last.slice(:record, :reason)).to eq("record" => Child.last, "reason" => "New child from Stripe")
    end

    it "reads plans worded Monthly Sponsorship for" do
      bundit = create(:child, name: "Bundit")
      import_plan("Monthly Sponsorship for Bundit")

      expect(Donation.last.sponsorship.child).to eq(bundit)
    end

    it "creates a child whose name is close to an existing one" do
      create(:child, name: "Somchay")
      import_plan("Monthly Sponsorship Donation for Somchai")

      expect(Donation.last.sponsorship.child.name).to eq("Somchai")
    end

    it "says which name is close, in case it was a typo" do
      create(:child, name: "Somchay")
      import_plan("Monthly Sponsorship Donation for Somchai")

      expect(StripeReviewFlag.last.reason).to eq("New child from Stripe. The name is close to Somchay")
    end

    it "imports an exact match even when another name is close" do
      create(:child, name: "Buntita")
      bundit = create(:child, name: "Bundit")
      import_plan("Monthly Sponsorship for Bundit")

      expect(Donation.last.sponsorship.child).to eq(bundit)
    end

    it "creates one child with both names when the plan names two" do
      import_plan("Monthly sponsorship for Sarud and Saran")

      expect(Donation.last.sponsorship.child.name).to eq("Sarud and Saran")
    end

    it "writes both names the same way however the plan separates them" do
      both = create(:child, name: "Sarud and Saran")
      import_plan("Monthly Sponsorship Donation for Sarud,Monthly Sponsorship Donation for Saran")

      expect(Donation.last.sponsorship.child).to eq(both)
    end

    it "does not split a name that contains the letters and" do
      import_plan("Monthly Sponsorship for Sandra")

      expect(Child.last.name).to eq("Sandra")
    end

    it "does not double count a sponsorship entered by hand as a general donation" do
      create(:donation, :stripe, donor: donor, project: nil, amount: 10_000, date: Date.new(2026, 12, 4))

      expect(import_plan("Monthly Sponsorship Donation for Somchai").reason)
        .to eq("Already entered by hand as a general donation, but the plan is for Somchai. Move that donation there")
    end

    it "does not create the child when the donation is left pending" do
      create(:donation, :stripe, donor: donor, project: nil, amount: 10_000, date: Date.new(2026, 12, 4))

      expect { import_plan("Monthly Sponsorship Donation for Somchai") }.not_to change(Child, :count)
    end
  end

  describe "Hope House plan" do
    let(:charge) { stripe_charge(id: "ch_hope", amount: 2_500, created: created) }

    before do
      gateway.prices["price_hope"] = { nickname: "Hope House Monthly Donation", metadata: {} }
      gateway.add_charge(charge, invoice: stripe_invoice(id: "in_hope", lines: [ stripe_line(amount: 2_500, price: "price_hope") ]))
    end

    it "goes to its own project" do
      import(charge)

      expect(Donation.last.project.slice(:title, :project_type))
        .to eq("title" => "Hope House Monthly Donation", "project_type" => "general")
    end

    it "does not double count a payment entered by hand as a general donation" do
      create(:donation, :stripe, donor: donor, project: nil, amount: 2_500, date: Date.new(2026, 12, 4))

      expect(import(charge).reason).to start_with("Already entered by hand as a general donation, but the plan is for Hope House Monthly Donation")
    end
  end

  describe "repeat runs" do
    let(:charge) { stripe_charge(id: "ch_repeat", created: created) }

    it "does not add a charge twice" do
      import(charge)

      expect { import(charge) }.not_to change(Donation, :count)
    end

    it "reports the second run as already imported" do
      import(charge)

      expect(import(charge).status).to eq(:already_imported)
    end
  end

  describe "donation already entered by hand" do
    let(:charge) { stripe_charge(id: "ch_manual", amount: 5_000, created: created) }
    let!(:manual) do
      create(:donation, :stripe, donor: donor, project: general, amount: 5_000, date: Date.new(2026, 12, 5))
    end

    it "copies the Stripe IDs onto it instead of adding a duplicate" do
      expect { import(charge) }.not_to change(Donation, :count)
    end

    it "stores the charge ID on the hand-entered donation" do
      import(charge)

      expect(manual.reload.stripe_charge_id).to eq("ch_manual")
    end

    it "reports the charge as linked" do
      expect(import(charge).status).to eq(:linked)
    end

    it "adds a new donation when the hand-entered one is more than 2 days away" do
      manual.update!(date: Date.new(2026, 12, 1))

      expect { import(charge) }.to change(Donation, :count).by(1)
    end

    context "when it was saved without a project, which the app shows as General Donation" do
      before { manual.update!(project: nil) }

      it "does not add a duplicate" do
        expect { import(charge) }.not_to change(Donation, :count)
      end

      it "stores the charge ID on the hand-entered donation" do
        import(charge)

        expect(manual.reload.stripe_charge_id).to eq("ch_manual")
      end

      it "does not link a charge that belongs to another project" do
        campaign = create(:project, title: "Campaign 42", project_type: :campaign)
        import(charge.merge(metadata: { project_id: campaign.id.to_s }))

        expect(manual.reload.stripe_charge_id).to be_nil
      end
    end

    it "matches a hand-entered sponsorship donation by child" do
      child = create(:child, name: "Buntita")
      sponsored = create(:donation, :stripe, donor: donor, child_id: child.id, amount: 10_000, date: Date.new(2026, 12, 4))
      sponsor_charge = stripe_charge(id: "ch_manual_sponsor", created: created)
      gateway.add_charge(sponsor_charge, invoice: sponsorship_invoice(id: "in_m", child_name: "Buntita"))
      import(sponsor_charge)

      expect(sponsored.reload.stripe_charge_id).to eq("ch_manual_sponsor")
    end
  end

  describe "donation stored under the older balance transaction ID" do
    let(:charge) { stripe_charge(id: "ch_old", created: created, balance_transaction: "txn_old") }
    let!(:old) { create(:donation, :stripe, donor: donor, project: general, amount: 10_000, stripe_charge_id: "txn_old") }

    it "is not added again" do
      expect { import(charge) }.not_to change(Donation, :count)
    end

    it "is marked refunded when the charge is" do
      import(charge.merge(refunded: true, amount_refunded: 10_000))

      expect(old.reload.status).to eq("refunded")
    end
  end

  describe "refund after the donation was added" do
    let(:charge) { stripe_charge(id: "ch_back", created: created) }
    let(:refunded) { charge.merge(refunded: true, amount_refunded: 10_000) }

    before { import(charge) }

    it "marks the donation refunded" do
      import(refunded)

      expect(Donation.find_by(stripe_charge_id: "ch_back").status).to eq("refunded")
    end

    it "reports the refund" do
      expect(import(refunded).status).to eq(:refunded)
    end

    it "reports the second run as already imported" do
      import(refunded)

      expect(import(refunded).status).to eq(:already_imported)
    end
  end

  describe "refund before the donation was added" do
    it "adds only the amount kept after a partial refund" do
      import(stripe_charge(id: "ch_part", created: created, amount_refunded: 4_000))

      expect(Donation.last.amount).to eq(6_000)
    end

    it "removes the pending row of a charge that was fully refunded" do
      baht = stripe_charge(id: "ch_baht", currency: "thb", created: created)
      import(baht)

      expect { import(baht.merge(refunded: true, amount_refunded: 10_000)) }.to change(StripePendingCharge, :count).by(-1)
    end

    it "does not create a donor for a refunded charge" do
      charge = stripe_charge(id: "ch_new", email: "new@example.com", customer: nil, refunded: true, amount_refunded: 10_000)

      expect { import(charge) }.not_to change(Donor, :count)
    end
  end

  describe "refunded charge that looks entered by hand" do
    let(:charge) { stripe_charge(id: "ch_typed", created: created, refunded: true, amount_refunded: 10_000) }
    let!(:manual) { create(:donation, :stripe, donor: donor, project: general, amount: 10_000, date: Date.new(2026, 12, 4)) }

    it "asks someone to check, because it may be for another payment of the same amount" do
      import(charge)

      expect(manual.reload.status).to eq("needs_attention")
    end

    it "names the refunded charge" do
      import(charge)

      expect(manual.reload.needs_attention_reason).to include("ch_typed")
    end

    it "does not ask again once someone has settled it" do
      import(charge)
      manual.reload.update!(status: :succeeded)
      import(charge)

      expect(manual.reload.status).to eq("succeeded")
    end
  end
end
