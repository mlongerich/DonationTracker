# Stripe Donation Sync – TICKET-026

**Status:** Ready for review
**Owner:** Michael

The tracker adds Stripe donations by itself. A scheduled job on the server runs the sync at least once a day, and an optional Stripe webhook adds each payment within minutes. Nobody needs to copy rows from the PFA Online Payments sheet any more.

---

## How it works

```mermaid
flowchart LR
  cron[Server cron, every 6 hours] -->|POST /internal/stripe/sync| sync[StripeDonationSyncService]
  stripe[Stripe webhook charge.succeeded] -->|POST /api/webhooks/stripe| importer
  sync -->|each charge from the last 7 days| importer[StripeChargeImporter]
  sync -->|every charge still waiting| importer
  importer -->|matched| donation[Donation, through the app's own model]
  importer -->|donation entered by hand| link[Stripe IDs copied onto it]
  importer -->|cannot decide| pending[StripePendingCharge]
```

1. The server's cron calls the running API on its own loopback port. No second Rails process starts, so the API container's memory limit is not touched.
2. The sync lists every Stripe charge from the last 7 days and hands each one to the importer.
3. It also retries every charge still waiting for manual entry, however old.
4. The webhook, when switched on, hands each successful charge to the same importer straight away.

---

## Webhook or scheduled job

Both are in this change, and the scheduled job is the one to rely on.

| | Scheduled sync | Webhook |
|---|---|---|
| Delay | Up to 6 hours | Minutes |
| Misses a payment when the server is down | No, the next run catches it | Stripe retries for 3 days |
| Setup | Cron line and two keys | Stripe endpoint and a third key |
| Exposure | Server only, nginx does not proxy /internal | Public URL, checked by Stripe signature |

The scheduled sync meets the daily target alone. The webhook is optional and can be added later without code changes.

---

## Rules the importer follows

These are the same rules used when entering donations by hand.

- Only successful charges are stored. Failed charges and fully refunded charges are left out.
- Donors are matched by Stripe customer ID (through their earlier donations) or by email, ignoring case. Merged donors follow the merge to the donor they were merged into.
- New donors are never created by the sync. They go through the app's donor form.
- A charge that paid an invoice is split by the invoice's lines. A donor with one subscription per child gets one donation per child per charge, even though the Stripe export repeats each charge once per subscription.
- A sponsorship line maps to a child by metadata child_id first, then by the plan name "Monthly Sponsorship Donation for <child>". New children are never created by the sync. They go through the app's child form.
- The donation is created through the Donation model with child_id, so the app's own sponsorship flow runs and creates the sponsorship and its project as the form does.
- Single payments without a plan, and invoice items outside a subscription, go to General Donation. So does the "General Monthly Donation" plan.
- Amounts are the gross charge in cents, and the date is the charge's UTC date.

---

## Idempotency

- Every donation the sync creates keeps its Stripe charge ID, customer ID, subscription ID and invoice ID.
- A charge that already has a donation is skipped, so overlapping runs and webhook retries are safe.
- Each charge is handled inside a Postgres advisory lock, so the webhook and the cron job cannot both add the same charge at the same moment.
- Donations entered by hand since February 2026 have no Stripe IDs. Before creating a donation, the importer looks for one with the same donor, amount, child or project and payment method Stripe, dated within 2 days and with no charge ID. When it finds one, it copies the Stripe IDs onto it and adds nothing.

---

## Charges left for manual entry

When the rules cannot settle a charge, the importer stores a StripePendingCharge with the reason. Typical reasons are a new donor, a child who is not in the tracker yet, a plan name the sync does not recognize, invoice lines that do not add up to the charge, or a currency other than USD.

- `GET /api/admin/stripe_pending_charges` lists them, newest first, for signed in admins.
- Each sync run also reports how many are pending.
- Every run retries them. Once the donor or child has been added with the form, the next run imports the charge. If the donation has been entered by hand instead, the next run links it and removes the pending row.

An Admin page list for these rows is a follow-up.

---

## Keys and settings

Set these in the server's `.env`, next to `docker-compose.prod.yml`, then recreate the API container.

| Variable | Required | What it is |
|---|---|---|
| STRIPE_API_KEY | Yes | Restricted Stripe key with read access to Charges, Customers, Invoices and Prices. Nothing else. |
| STRIPE_SYNC_TOKEN | Yes | Shared secret the cron job sends. Generate with `openssl rand -hex 32`. |
| STRIPE_WEBHOOK_SECRET | No | Signing secret (whsec_...) of the Stripe webhook endpoint. Leave blank to skip the webhook. |

Without STRIPE_API_KEY or STRIPE_SYNC_TOKEN the sync endpoint answers 503 and changes nothing.

---

## Deploying

1. Deploy the code. The container runs the new migration on start.
2. In Stripe, go to Developers, then API keys, then Create restricted key. Give it read access to Charges, Customers, Invoices and Prices.
3. Add STRIPE_API_KEY and STRIPE_SYNC_TOKEN to `.env` and run `docker compose -f docker-compose.prod.yml up -d api`.
4. Run the sync once by hand and read the counts it prints.

```bash
deployment/scripts/stripe-sync.sh
```

5. Add the cron line on the server (`crontab -e`), adjusting the path to where the repo lives.

```cron
15 */6 * * * /var/www/donation-tracker/deployment/scripts/stripe-sync.sh >> /var/log/stripe-sync.log 2>&1
```

6. Optional webhook. In Stripe, go to Developers, then Webhooks, then Add endpoint. Use `https://donations.projectsforasia.com/api/webhooks/stripe` and the event `charge.succeeded`. Copy its signing secret into STRIPE_WEBHOOK_SECRET and recreate the API container. No nginx change is needed because the path sits under /api.

To backfill a longer period once, call the endpoint with a days parameter (at most 90).

```bash
STRIPE_SYNC_URL="http://127.0.0.1:3001/internal/stripe/sync?days=60" deployment/scripts/stripe-sync.sh
```

---

## Not covered

- Refunds after a donation was added. A later refund does not change the donation.
- Subscription cancellations. Sponsorships are not ended automatically.
- The old CSV importer is unchanged and still available on the Admin page.

---

## Sources

- Stripe API version 2025-08-27.basil, pinned by the stripe gem 15.5.0. In this version a charge no longer names its invoice, so the invoice is found through InvoicePayment. https://docs.stripe.com/changelog/basil
- Stripe webhook signatures. https://docs.stripe.com/webhooks#verify-official-libraries
