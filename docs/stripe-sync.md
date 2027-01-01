# Stripe Donation Sync – TICKET-026

**Status:** Live since 2027-01-01
**Owner:** Michael

The tracker adds Stripe donations by itself. A Stripe webhook is the main path and adds each payment within a couple of minutes. A scheduled sync on the server runs once a day as the backup, so a missed webhook still lands within a day. Nobody needs to copy rows from the PFA Online Payments sheet any more.

---

## How it works

```mermaid
flowchart LR
  stripe[Stripe webhook charge.succeeded or charge.refunded] -->|POST /api/webhooks/stripe| job[StripeChargeImportJob, 1 minute later]
  job -->|charge read fresh from Stripe| importer[StripeChargeImporter]
  cron[Backup, server cron once a day] -->|POST /internal/stripe/sync| sync[StripeDonationSyncService]
  sync -->|each charge from the last 7 days| importer
  sync -->|every charge still waiting| importer
  sync -->|every charge refunded in the last 7 days| importer
  importer -->|refund of a donation already added| refund[StripeRefundRecorder]
  importer -->|matched| donation[Donation, through the app's own model]
  importer -->|donation entered by hand| link[Stripe IDs copied onto it]
  importer -->|new donor or child| flag[Created and flagged, StripeReviewFlag]
  importer -->|cannot decide| pending[StripePendingCharge]
```

1. Stripe sends `charge.succeeded` or `charge.refunded` to the webhook. The endpoint checks the Stripe signature, queues an import job for one minute later and answers 200 straight away.
2. The job reads the charge from the Stripe API by ID and hands it to the importer. The minute's wait lets Stripe finish linking a subscription payment to its invoice. Reading the charge fresh means the webhook endpoint's API version in Stripe doesn't matter.
3. The job runs inside the API process on the async queue, so there is no worker or Redis to run. A job that fails is retried twice, 5 minutes apart.
4. Once a day the server's cron calls the running API on its own loopback port. The sync lists every Stripe charge from the last 7 days, adds anything the webhook missed, retries every charge still waiting for manual entry and checks every charge refunded in the last 7 days, however old the charge is. No second Rails process starts, so the API container's memory limit is not touched.

---

## Webhook first, sync as backup

| | Webhook (main) | Daily sync (backup) |
|---|---|---|
| Delay | About 1 to 2 minutes | Up to a day |
| When the server is down | Stripe retries the event for up to 3 days | The next run catches it |
| When the API restarts with a job queued | The job is lost, the sync picks the charge up | Not affected |
| Exposure | Public URL, checked by Stripe signature | Server only, nginx does not proxy /internal |

Both paths go through the same importer, so a charge seen by both is added once.

---

## Rules the importer follows

These are the same rules used when entering donations by hand.

- Only successful charges are stored. Failed charges and charges fully refunded before they were added are left out.
- Donors are matched by Stripe customer ID (through their earlier donations) or by email, ignoring case. Merged donors follow the merge to the donor they were merged into.
- A new donor is created from Stripe's name, email, phone and address, and flagged for review. If an active donor has the same name, the flag names them as a possible duplicate.
- A new donor without an email gets the same @mailinator.com placeholder as in the donor form, built from the phone, then the address, then the name. A donor who already has that placeholder is reused.
- A charge that paid an invoice is split by the invoice's lines. A donor with one subscription per child gets one donation per child per charge, even though the Stripe export repeats each charge once per subscription.
- A sponsorship line maps to a child by metadata child_id first, then by the plan name "Monthly Sponsorship Donation for <child>" or "Monthly Sponsorship for <child>".
- A child who is not in the tracker is created and flagged for review. When the name is close to an existing child's (Bundit and Buntita, for example), the flag says so in case it was a typo.
- A plan that names two children is one sponsorship, so it gets one child with both names, such as "Sarud and Saran".
- When a charge has to wait for any reason, no donor or child is created for it.
- The donation is created through the Donation model with child_id, so the app's own sponsorship flow runs and creates the sponsorship and its project as the form does.
- Single payments without a plan, and invoice items outside a subscription, go to General Donation. So does the "General Monthly Donation" plan. The "Hope House Monthly Donation" plan has its own project with that name.
- Amounts are the gross charge in cents, and the date is the charge's UTC date.

---

## Refunds

| Refund | What happens to the donation |
|---|---|
| Full | Marked Refunded. The amount stays as history. |
| Partial, one USD donation | The amount is lowered to what was kept. |
| Partial, charge split between several donations or not in USD | Marked Needs Attention with the refunded amount, because Stripe does not say which donation it was for. It still counts in full until someone settles it. |
| Full, but the donations with that Stripe ID add up to more than the charge | Marked Needs Attention, because only one of them was refunded. |
| Full, and the payment looks entered by hand without a Stripe ID | The hand entry is marked Needs Attention, because it may be for another payment of the same amount. |

- Refunded donations are left out of the donation report and the donor export. The Donations page labels them Refunded.
- Donations from the older CSV import store the balance transaction ID (txn_...) instead of the charge ID. The importer looks for both, so refunds reach them too.
- A partial refund is always worked out from the charge, so seeing it twice does not take it off twice.
- A donation someone has settled is not sent to review again for the same refund. The app has no screen for editing a donation yet, so settling one means changing its status or amount in the database.

---

## Idempotency

- Every donation the sync creates keeps its Stripe charge ID, customer ID, subscription ID and invoice ID.
- A charge that already has a donation is skipped, so overlapping runs and webhook retries are safe.
- Imports take turns under one Postgres advisory lock, so the webhook and the cron job cannot both add the same charge or create the same donor at the same moment.
- Donations entered by hand since February 2026 have no Stripe IDs. Before creating a donation, the importer looks for one with the same donor, amount, child or project and payment method Stripe, dated within 2 days and with no charge ID. When it finds one, it copies the Stripe IDs onto it and adds nothing. A donation saved without a project counts as General Donation, because that is how the app shows it.
- A sponsorship or Hope House payment that was entered by hand as a general donation waits for an admin to move it, so it is not counted twice. The same goes for a payment entered by hand for a donor with the same name but another email.

---

## Charges left for manual entry

When the rules cannot settle a charge, the importer stores a StripePendingCharge with the reason. Typical reasons are a payment that looks already entered by hand in another place, a plan name the sync does not recognize, invoice lines that do not add up to the charge, or a currency other than USD.

- `GET /api/admin/stripe_pending_charges` lists them, newest first, for signed in admins.
- Each sync run also reports how many are pending.
- Every run retries them. Once the donor or child has been added with the form, the next run imports the charge. If the donation has been entered by hand instead, the next run links it and removes the pending row.

The Admin page shows these charges under Pending Review, marked Not imported.

---

## New donors and children to check

Each donor or child the importer creates gets a StripeReviewFlag. The Admin page lists them under Pending Review with a Looks good button, and the tab shows how many items need a look.

- `GET /api/stripe_review_flags` lists the flags, newest first. Archived and merged records are left out.
- `DELETE /api/stripe_review_flags/:id` clears a flag and keeps the record.
- To deal with a duplicate donor, merge the two on the Donors page. The flag then disappears by itself.

---

## Keys and settings

Set these in the server's `.env`, next to `docker-compose.prod.yml`, then recreate the API container.

| Variable | Required | What it is |
|---|---|---|
| STRIPE_API_KEY | Yes | Restricted Stripe key with read access to Charges and Refunds, Customers, Invoices and Prices. Nothing else. Both paths use it. |
| STRIPE_WEBHOOK_SECRET | Yes | Signing secret (whsec_...) of the Stripe webhook destination. |
| STRIPE_SYNC_TOKEN | Yes | Shared secret the backup cron job sends. Generate with `openssl rand -hex 32`. |

Without STRIPE_WEBHOOK_SECRET the webhook answers 503, and without STRIPE_SYNC_TOKEN the sync endpoint does. Neither changes anything then.

---

## Deploying

### 1. Restricted API key

1. In the Stripe Dashboard, in live mode, open Developers, then API keys, then Create secret key. Choose Building your own integration, then Custom permissions.
2. Name it "Donation tracker sync".
3. Set Read on Charges and Refunds, Customers, Invoices and Prices. Leave everything else at None.
4. Create the key and copy it (rk_live_...) into STRIPE_API_KEY in the server's `.env`.

### 2. Webhook destination

1. In the Stripe Dashboard, in live mode and not in a sandbox or test mode, open Developers, then Webhooks, then Add destination (older dashboards say Add endpoint).
2. Choose events from your account, then select only `charge.succeeded` and `charge.refunded`.
3. Choose the Snapshot payload, not Thin, because the endpoint reads the charge ID from the snapshot. Then choose Webhook endpoint as the destination type.
4. Set the endpoint URL to `https://donations.projectsforasia.com/api/webhooks/stripe` and create the destination.
5. On the destination's page, reveal the signing secret (whsec_...) and copy it into STRIPE_WEBHOOK_SECRET in `.env`.

No nginx change is needed because the path sits under /api.

### 3. Deploy

1. Generate the sync token with `openssl rand -hex 32` and put it in STRIPE_SYNC_TOKEN in `.env`.
2. Deploy the code. The container runs the new migration on start.
3. Recreate the API container so it reads the new variables, with `docker compose -f docker-compose.prod.yml up -d api`.

### 4. Backup sync

1. Run the sync once by hand and read the counts it prints. This is also the first live check of the API key.

```bash
deployment/scripts/stripe-sync.sh
```

2. Add the cron line on the server (`crontab -e`), adjusting the path to where the repo lives. It runs daily at 2.15 server time (UTC). The deploy user cannot write to /var/log, so the log goes to its home folder.

```cron
15 2 * * * /var/www/donation-tracker/deployment/scripts/stripe-sync.sh >> /home/deploy/logs/stripe-sync.log 2>&1
```

To backfill a longer period once, call the endpoint with a days parameter (at most 90).

```bash
STRIPE_SYNC_URL="http://127.0.0.1:3001/internal/stripe/sync?days=60" deployment/scripts/stripe-sync.sh
```

### 5. Check the webhook

After the next real payment, the destination's page in Stripe shows the delivery with a 200 response. The API log shows the import a minute later.

```bash
docker logs donation-tracker-api 2>&1 | grep "Stripe charge"
```

Stripe's "Send test event" button sends a made up charge ID. The job then logs a Stripe "No such charge" error and adds nothing, which is expected.

---

## Not covered

- Refunds that fail after Stripe reported them. The donation stays Refunded.
- Disputes and chargebacks.
- Subscription cancellations. Sponsorships are not ended automatically.
- The old CSV importer is unchanged and still available on the Admin page.

---

## Sources

- Stripe API version 2025-08-27.basil, pinned by the stripe gem 15.5.0. In this version a charge no longer names its invoice, so the invoice is found through InvoicePayment. https://docs.stripe.com/changelog/basil
- Stripe webhook signatures. https://docs.stripe.com/webhooks#verify-official-libraries
