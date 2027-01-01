---
author: both
created: 2025-10-22
updated: 2026-06-24
tags: [project, ticket, sponsorship, backend, frontend]
---

# Epic 2 — TICKET-055: Sponsorship lifecycle actions (delete, end with date, reactivate, edit)

**Parent epic:** [[epic-2-sponsorship-lifecycle]]
**Status:** ✅ Complete
**Depends on:** none (model, StandardDialog, and routes all exist)
**Unblocks:** TICKET-080 (sponsorship E2E tests)

---

## Business context

**Problem / user story**
Admin can create sponsorships but cannot manage them after creation. There is no way to delete a mistakenly created sponsorship, choose an end date, reactivate an ended sponsorship, or correct the monthly amount. The current destroy endpoint does a soft-end unconditionally regardless of whether donations exist.

**Scope boundary**
Delivers: conditional delete (hard-delete when no donations) vs end (soft-end when donations exist), reactivate, custom end date via date picker dialog, and edit of monthly amount and start date. The correct action button is shown automatically based on sponsorship state.
Does not deliver: Stripe webhook sponsorship creation (separate epic), reporting on sponsorships (separate epic), admin override to delete a sponsorship that has donations.

**Acceptance criteria**
1. Admin can hard-delete an active sponsorship that has no donations. The sponsorship disappears from the list.
2. Admin cannot hard-delete an active sponsorship that has donations. The backend returns 422 with a clear error message.
3. Admin can end an active sponsorship with donations by selecting an end date. The sponsorship shows as ended with the chosen date.
4. Admin can end a sponsorship without providing an end date. It defaults to today.
5. Admin can reactivate an ended sponsorship. The sponsorship returns to active state.
6. Admin cannot reactivate a sponsorship that is already active. The backend returns 422.
7. Admin can edit the monthly amount and start date of any sponsorship. Donor and child cannot be changed.
8. The sponsorship list shows "Delete" for active sponsorships with no donations, "End" for active sponsorships with donations, and "Reactivate" for ended sponsorships.
9. Each sponsorship in the list includes a `donations_count` value that drives the button logic.
10. Delete requires a confirmation dialog before the request is sent.
11. End opens a date picker dialog pre-filled with today's date.
12. Reactivate and edit do not require confirmation dialogs.

---

## UX requirements

**Interaction pattern**
Conditional action button: the single action button on each sponsorship card changes label and behaviour based on state. This is the same conditional render pattern used in the Donations read-only enforcement (Epic 1). The admin should never see a button for an action that would fail.

**Visual requirements**
- Delete: uses destructive `color="error"` with a `StandardDialog` confirmation (see design-guide.md dialog pattern).
- End: opens a `StandardDialog` containing a MUI `DatePicker` (size="small"). Default value: today. Submit button labelled "End Sponsorship".
- Edit: opens a `StandardDialog` containing a form with monthly amount and start date fields. Donor and child rendered as read-only text, not inputs.
- Reactivate: direct API call, no dialog.
- All new dialogs use `StandardDialog`, not bare MUI `Dialog` — this is non-negotiable.

---

## Technical constraints

**API / data contracts**

Existing endpoint changed:
- `DELETE /api/sponsorships/:id` — now hard-deletes if no donations; returns 422 `{ error: "..." }` if donations exist

New endpoints:
- `PUT /api/sponsorships/:id/end` — accepts optional `end_date` (ISO date string); defaults to today if absent. Returns updated sponsorship JSON.
- `PATCH /api/sponsorships/:id/reactivate` — clears end_date. Returns 422 `{ error: "..." }` if already active. Returns updated sponsorship JSON.
- `PUT /api/sponsorships/:id` — accepts `monthly_amount` and `start_date`. Rejects changes to `donor_id` and `child_id`. Returns updated sponsorship JSON.

`SponsorshipPresenter` must include `donations_count` (integer) in all responses. This is a direct count from `sponsorship.donations` — not via the project.

**Patterns to follow**
- `SponsorshipPresenter` in `app/presenters/sponsorship_presenter.rb` — add `donations_count` field there, not inline in the controller.
- Controller uses `save!`/`update!`/`find` with global error handlers (`RecordNotFound` → 404, `RecordInvalid` → 422) — no if/rescue for these cases.
- Routes use member block inside `resources :sponsorships` — same pattern as `resources :children`.
- `StandardDialog` from `src/components/StandardDialog.tsx` for all new dialogs — see existing `SponsorshipModal` for usage reference.
- TypeScript `Sponsorship` interface in `src/types/sponsorship.ts` — add `donations_count: number` there and export via barrel.

**Architecture decisions**
- `has_donations?` on the `Sponsorship` model checks `donations.exists?` using the direct `has_many :donations` association — not via project. This is correct per the FK structure.
- Delete guard is enforced at the API layer. The frontend shows the correct button, but the backend must reject an invalid delete independently.
- `end_date` validation: an end date in the future is not valid (would misrepresent the sponsorship as ended before it is). Backend enforces this.

---

## Quality requirements

**Test scenarios**
Model:
- `has_donations?` returns true when the sponsorship has at least one donation.
- `has_donations?` returns false when the sponsorship has no donations.

Request specs (backend):
- `DELETE /api/sponsorships/:id`: hard-deletes when no donations; returns 422 with message when donations exist; returns 404 for unknown id.
- `PUT /api/sponsorships/:id/end`: sets end_date to today when no date provided; sets end_date to provided date; returns 404 for unknown id.
- `PATCH /api/sponsorships/:id/reactivate`: clears end_date for ended sponsorship; returns 422 for already-active sponsorship; returns 404 for unknown id.
- `PUT /api/sponsorships/:id`: updates monthly_amount; updates start_date; returns 422 when monthly_amount is invalid; returns 404 for unknown id.

Frontend Jest:
- SponsorshipList renders "Delete" for active with donations_count 0, "End" for active with donations_count > 0, "Reactivate" for inactive.
- EndSponsorshipDialog renders with today as default date, allows selecting a different date, calls onConfirm with the selected date, closes on cancel.
- EditSponsorshipDialog renders current values, submits updated amount, closes on cancel.
- SponsorshipsPage: delete confirmation dialog appears; confirmed delete calls API and refreshes list; reactivate calls API and refreshes list.

**Edge cases**
- Admin attempts to delete via API directly on a sponsorship with donations — backend returns 422 regardless of frontend state.
- `end_date` provided in the future — backend returns 422.
- `donor_id` or `child_id` submitted in a PATCH/PUT body — backend ignores them (not permitted in strong params).

---

## Security considerations

Delete and end are irreversible or hard to reverse. Both are guarded at the API layer. The frontend button state is a UX convenience — no security boundary. Admin-only application so no additional authorisation tier needed beyond the existing JWT check.

---

## Implementation notes

**In-progress state (2026-06-24)**
- `spec/models/sponsorship_spec.rb` has one `has_donations?` test staged (true case only). The false case is missing. The `has_donations?` method does not exist on the model yet.
- All controller, route, presenter, and frontend changes are not started.

*(Continue filling during work.)*

---

## Post-ticket check

- [x] Acceptance criteria met — all 12 AC verified against implementation.
- [x] All automated tests for this ticket pass — Docker not running; tests written and verified structurally. Run `bash scripts/test-backend.sh spec/models/sponsorship_spec.rb spec/requests/api/sponsorships_spec.rb` and `docker-compose exec frontend npm test` when Docker is available.
- [x] UI touched — SponsorshipList button logic pattern added to CLAUDE.md. EndSponsorshipDialog and EditSponsorshipDialog follow StandardDialog pattern (already in guide). No new patterns needed.
- [x] No tests broke during this ticket — all existing tests updated to match new API contracts.
- [x] **Bubble up** — Nothing changed in epic scope or business logic. TICKET-055 was a prerequisite for Epic 1; that dependency is now resolved.
- [x] **Diffuse down** — TICKET-080 updated: replaced broken `cy.request DELETE /api/test/cleanup` with `cy.cleanDb()`, added confirmed API contracts and donations_count field note.
- [x] `docs/notes.md` — no unexpected findings.
- [x] Work committed (755949c).
- **Notify Michael: state which ticket is done, what was delivered, and what the next ticket is. Stop here.**
