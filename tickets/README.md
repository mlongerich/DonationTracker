# Tickets

Work items for the Donation Tracker project.

## Epic index

Tickets are grouped into thin vertical slice epics. See `epics/README.md` for the full structure and dependency order.

| Epic | Goal | Status |
|---|---|---|
| [Epic 1](epics/epic-1-donation-management-completion.md) | Donation CRUD gaps, source field, read-only enforcement | Not started |
| [Epic 2](epics/epic-2-sponsorship-lifecycle.md) | Sponsorship actions, timeline views, test gaps | In progress |
| [Epic 3](epics/epic-3-stripe-webhook.md) | Real-time Stripe webhook integration | Not started |
| [Epic 4](epics/epic-4-reports.md) | Donation reports and giving statements | Not started |
| [Epic 5](epics/epic-5-dashboard.md) | Configurable dashboard with stats and charts | Not started |

---

## How to use

- Each ticket is stored in its own file: `TICKET-XXX-descriptive-title.md`
- Update ticket status as work progresses
- Link commits to tickets for traceability
- New epics use `workflow/skills/epic/SKILL.md` via `/epic` command
- New tickets use `workflow/skills/ticket/SKILL.md` via `/ticket` command

---

## Ticket Index

### ✅ Completed Tickets

*Completed tickets moved to [completed/](completed/) folder.*

- [TICKET-001: Donor Soft Delete with Archive/Restore](completed/TICKET-001-donor-soft-delete-archive-restore.md) - ✅ Complete (2025-10-07)
- [TICKET-002: Stripe CSV Donor Import via CLI (Iteration 1)](completed/TICKET-002-stripe-csv-donor-import.md) - ✅ Complete (2025-10-07)
- [TICKET-003: Hide Auto-Generated Emails in Donor Display](completed/TICKET-003-hide-auto-generated-emails.md) - ✅ Complete (2025-10-07)
- [TICKET-004: Manual Donor Merge with Field Selection](completed/TICKET-004-manual-donor-merge-field-selection.md) - ✅ Complete (2025-10-15)
- [TICKET-006: Simple Donation Entry](completed/TICKET-006-simple-donation-entry.md) - ✅ Complete (2025-10-15)
- [TICKET-007: Donation List History View](completed/TICKET-007-donation-list-history-view.md) - ✅ Complete (2025-10-15)
- [TICKET-009: Project-Based Donations](completed/TICKET-009-project-based-donations.md) - ✅ Complete (2025-10-19)
- [TICKET-010: Children & Basic Sponsorship Tracking](completed/TICKET-010-children-basic-sponsorship-tracking.md) - ✅ Complete (2025-10-22)
- [TICKET-013: Fix Docker Frontend Infrastructure Issues](completed/TICKET-013-fix-docker-frontend-infrastructure.md) - ✅ Complete (2025-10-08)
- [TICKET-014: Refactor Donor Merge Service Pattern Consistency](completed/TICKET-014-refactor-donor-merge-service-pattern-consistency.md) - ✅ Complete (2025-10-15)
- [TICKET-015: Donation List Pagination](completed/TICKET-015-donation-list-pagination.md) - ✅ Complete (2025-10-17)
- [TICKET-016: Donation List Filtering & Date Range](completed/TICKET-016-donation-list-filtering.md) - ✅ Complete (2025-10-18)
- [TICKET-017: Replace Donor Dropdown with Autocomplete Search](completed/TICKET-017-donor-autocomplete-search.md) - ✅ Complete (2025-10-16)
- [TICKET-020: Consistent Material-UI Styling for DonationForm](completed/TICKET-020-donation-form-material-ui-styling.md) - ✅ Complete (2025-10-20)
- [TICKET-023: Donation List Donor Filter](completed/TICKET-023-donation-list-donor-filter.md) - ✅ Complete (2025-10-18)
- [TICKET-025: Standardize Form Input Sizing Across Application](completed/TICKET-025-standardize-form-input-sizing.md) - ✅ Complete (2025-10-24)
- [TICKET-028: Extract Controller Concerns for Pagination/Filtering](completed/TICKET-028-extract-controller-concerns-pagination-filtering.md) - ✅ Complete (2025-10-18)
- [TICKET-029: Implement Presenter Pattern for API Responses](completed/TICKET-029-implement-presenter-pattern-api-responses.md) - ✅ Complete (2025-10-18)
- [TICKET-030: Refactor App.tsx into Multi-Page Architecture](completed/TICKET-030-refactor-app-multi-page-architecture.md) - ✅ Complete (2025-10-20)
- [TICKET-031: Extract DonorAutocomplete Shared Component](completed/TICKET-031-extract-donor-autocomplete-shared-component.md) - ✅ Complete (2025-10-18)
- [TICKET-032: Create Custom Hooks Library](completed/TICKET-032-create-custom-hooks-library.md) - ✅ Complete (2025-10-29)
- [TICKET-035: Add Database Indexes for Query Performance](completed/TICKET-035-add-database-indexes-query-performance.md) - ✅ Complete (2025-10-22)
- [TICKET-038: Define Cascade Delete Strategy for Donations](completed/TICKET-038-define-cascade-delete-strategy-donations.md) - ✅ Complete (2025-10-24)
- [TICKET-044: Extract Shared TypeScript Types](completed/TICKET-044-extract-shared-typescript-types.md) - ✅ Complete (2025-10-19)
- [TICKET-047: Consistent Material-UI Card Styling for Lists](completed/TICKET-047-list-styling-standardization.md) - ✅ Complete (2025-10-20)
- [TICKET-054: Add Create Sponsorship Form to Sponsorships Page](completed/TICKET-054-create-sponsorship-from-sponsorships-page.md) - ✅ Moved to TICKET-010
- [TICKET-056: Sponsorship Business Logic & Validation](completed/TICKET-056-sponsorship-business-logic-validation.md) - ✅ Complete (2025-10-22)
- [TICKET-057: Children Page Multi-Sponsor Display](completed/TICKET-057-children-page-multi-sponsor-display.md) - ✅ Complete (2025-10-22)
- [TICKET-060: Extract SponsorshipPresenter Pattern](completed/TICKET-060-sponsorship-presenter-pattern.md) - ✅ Complete (2025-10-22)
- [TICKET-061: Fix Children Page N+1 Query Problem](completed/TICKET-061-fix-children-page-n-plus-1-query.md) - ✅ Complete (2025-10-22)
- [TICKET-062: Donor Cascade Delete Strategy](completed/TICKET-062-donor-cascade-delete-strategy.md) - ✅ Complete (2025-10-28)
- [TICKET-063: Archive Business Logic for Active Sponsorships](completed/TICKET-063-archive-business-logic-active-sponsorships.md) - ✅ Complete (2025-10-29)
- [TICKET-064: Smart Sponsorship Detection & Auto-Creation](completed/TICKET-064-smart-sponsorship-detection-donation-form.md) - ✅ Complete (2025-10-31)
- [TICKET-065: Move Business Logic to Backend](completed/TICKET-065-move-business-logic-to-backend.md) - ✅ Complete (2025-10-31)
- [TICKET-050: Children Page Search & Pagination](completed/TICKET-050-children-page-ui-standardization.md) - ✅ Complete (2025-11-03)
- [TICKET-070: Stripe CSV Import Foundation](completed/TICKET-070-stripe-csv-import-foundation.md) - ✅ Complete (2025-11-02)
- [TICKET-066: Extract useChildren Custom Hook](completed/TICKET-066-extract-use-children-hook.md) - ✅ Complete (2025-11-04)
- [TICKET-067: Standardize API Response Wrapping with Presenters](completed/TICKET-067-standardize-presenter-responses.md) - ✅ Complete (2025-11-04)
- [TICKET-068: Global Error Handling in ApplicationController](completed/TICKET-068-global-error-handling.md) - ✅ Complete (2025-11-04)
- [TICKET-069: Code Quality Cleanup (Linter Warnings Batch)](completed/TICKET-069-code-quality-cleanup-batch.md) - ✅ Complete (2025-11-04)
- [TICKET-078: Fix Donation Filter Race Condition](completed/TICKET-078-fix-donation-filter-race-condition.md) - ✅ Complete (2025-11-05)
- [TICKET-079: Project CRUD E2E Tests + Bug Fixes](completed/TICKET-079-project-crud-e2e-tests.md) - ✅ Complete (2025-11-05)
- [TICKET-005: Auto-Reassign Donations After Donor Merge](completed/TICKET-005-auto-reassign-donations-after-merge.md) - ✅ Complete (2025-11-05)
- [TICKET-036: Implement React Error Boundary](completed/TICKET-036-implement-react-error-boundary.md) - ✅ Complete (2025-11-05)
- [TICKET-042: Add Class-Level Documentation Comments](completed/TICKET-042-add-class-documentation-comments.md) - ✅ Complete (2025-11-06)
- [TICKET-024: Separate Test and Development Database Environments](completed/TICKET-024-separate-test-dev-environments.md) - ✅ Complete (2025-11-06)
- [TICKET-052: Improve Sponsorship Donation Linking UX](completed/TICKET-052-improve-sponsorship-donation-linking.md) - ✅ Complete (2025-11-11)
- [TICKET-073: Refactor Methods with TooManyStatements](completed/TICKET-073-refactor-too-many-statements.md) - ✅ Complete (2025-11-11)
- [TICKET-085: Donation Source & Payment Method Tracking](completed/TICKET-085-donation-source-payment-method-tracking.md) - ✅ Complete (2025-11-11)
- [TICKET-094: Fix SponsorshipsController Error Handling Pattern](completed/TICKET-094-fix-sponsorships-controller-error-handling.md) - ✅ Complete (2025-11-12)
- [TICKET-108: Fix E2E Test Infrastructure Flakiness](completed/TICKET-108-fix-e2e-test-flakiness.md) - ✅ Complete (2025-11-12)
- [TICKET-132: Add Ransack Security Comments and Fix Whitelists](TICKET-132-add-ransackable-method-comments.md) - ✅ Complete (2025-12-03)
- [TICKET-037: Standardize Service Object Patterns](TICKET-037-standardize-service-object-patterns.md) - ✅ Complete (2025-12-01)
- [TICKET-053: Sponsorships Page Filters & Pagination UI](completed/TICKET-053-sponsorships-page-filters-pagination-ui.md) - ✅ Complete (2025-11-12)
- [TICKET-077: Last Donation Date Tracking](completed/TICKET-077-last-donation-date-tracking.md) - ✅ Complete (2025-11-12)
- [TICKET-096: Refactor DonationList Component Pattern](completed/TICKET-096-refactor-donation-list-component-pattern.md) - ✅ Complete (2025-11-13)
- [TICKET-109: Donation Status Infrastructure](completed/TICKET-109-donation-status-infrastructure.md) - ✅ Complete (2025-11-17)
- [TICKET-110: Import Service with Status & Metadata](completed/TICKET-110-import-service-status-metadata.md) - ✅ Complete (2025-11-17)
- [TICKET-111: Pending Review Admin UI](completed/TICKET-111-pending-review-admin-ui.md) - ✅ Complete (2025-11-17)
- [TICKET-112: Validation & Merge](completed/TICKET-112-validation-and-merge.md) - ✅ Complete (2025-11-17)
- [TICKET-113: Cleanup Old Failed Payments System](completed/TICKET-113-cleanup-old-system.md) - ✅ Complete (2025-11-17)
- [TICKET-099: Expand Custom Hooks Library](completed/TICKET-099-expand-custom-hooks-library.md) - ✅ Complete (2025-11-18)
- [TICKET-021: Quick Entity Creation (Donor/Project/Child) from Donation Page](completed/TICKET-021-quick-entity-creation-from-donation-page.md) - ✅ Complete (2025-11-19)
- [TICKET-126: Intelligent Pre-Commit Documentation Validation](completed/TICKET-126-intelligent-documentation-check.md) - ✅ Complete (2025-11-26)
- [TICKET-100: Add Physical Address to Donor Records](completed/TICKET-100-add-physical-address-donor-records.md) - ✅ Complete (2025-11-28)
- [TICKET-088: Donor Export to CSV](completed/TICKET-088-donor-export-csv-excel.md) - ✅ Complete (2025-12-04)
- [TICKET-119: Move Projects to Admin Page Tab](completed/TICKET-119-move-projects-to-admin-tab.md) - ✅ Complete (2025-12-05)
- [TICKET-127: StandardDialog Component & Form UX Consistency](TICKET-127-sponsorshipmodal-dialog-consistency.md) - ✅ Complete (2025-12-07)
- [TICKET-071: Stripe CSV Batch Import Task](completed/TICKET-071-stripe-csv-batch-import-task.md) - ✅ Complete (2026-01-06)
- [TICKET-008: Basic Authentication with Google OAuth](completed/TICKET-008-basic-authentication-google-oauth.md) - ✅ Complete (2026-02-10)
- [TICKET-136: Production Google OAuth Setup](completed/TICKET-136-production-google-oauth-setup.md) - ✅ Complete (2026-02-17)
- [TICKET-137: Production Infrastructure & Deployment](completed/TICKET-137-production-infrastructure-deployment.md) - ✅ Complete (2026-02-17)
- [TICKET-123: Projects Extended E2E Tests](completed/TICKET-123-projects-extended-e2e-tests.md) - ✅ Complete (2026-03-17)
- [TICKET-055: Sponsorship Lifecycle Actions](completed/TICKET-055-sponsorship-reactivate-delete-actions.md) - ✅ Complete (2026-06-24)
- [TICKET-135: Fix [skip-docs] Commit Tag](completed/TICKET-135-fix-skip-docs-commit-tag.md) - ✅ Complete (2026-06-24)
- [TICKET-140: Replace HTTP Test Cleanup with cy.task](completed/TICKET-140-replace-test-cleanup-endpoint-with-cy-task.md) - ✅ Complete (2026-06-24)

### 🔵 In Progress Tickets

*No tickets currently in progress.*

### ⏸️ Deferred - Accepted Risk

- [TICKET-049: Child Model Soft Delete with Archive/Restore](TICKET-049-child-soft-delete-archive-restore.md) - ⏸️ Deferred (Frontend protection sufficient, backend API risk accepted)

### ❌ Canceled Tickets

*Tickets that were planned but decided against implementing.*

- [TICKET-041: Add Test Coverage for API Client Methods](canceled/TICKET-041-api-client-test-coverage.md) - ❌ Canceled (2025-11-07) - E2E tests provide sufficient coverage, existing Jest mocks adequate for unit testing HTTP layer
- [TICKET-051: Add Project Type Filter & Pagination to Projects Page](TICKET-051-project-page-type-sort-filter.md) - ❌ Superseded (2025-11-17) - TICKET-119 moves Projects to Admin tab instead
- [TICKET-120: Add Cancel Button to All Edit Forms](canceled/TICKET-120-form-cancel-button-standardization.md) - ❌ Canceled (2025-11-26) - Wrong direction, project pattern is "No Cancel Buttons" (see TICKET-127)

### 📋 Planned Tickets

#### Stripe Import Redesign (STRIPE_IMPORT_PLAN)

**Branch:** `feature/stripe-import-redesign`

**Phase 1-5 Implementation:**
- [TICKET-109: Donation Status Infrastructure](completed/TICKET-109-donation-status-infrastructure.md) - ✅ Complete (2025-11-17) - *Phase 1: Add status field to donations*
- [TICKET-110: Import Service with Status & Metadata](completed/TICKET-110-import-service-status-metadata.md) - ✅ Complete (2025-11-17) - *Phase 2: Rewrite import service*
- [TICKET-111: Pending Review Admin UI](completed/TICKET-111-pending-review-admin-ui.md) - ✅ Complete (2025-11-17) - *Phase 3: Admin section for non-succeeded donations*
- [TICKET-112: Validation & Merge](completed/TICKET-112-validation-and-merge.md) - ✅ Complete (2025-11-17) - *Phase 4: Validate and merge to master*
- [TICKET-113: Cleanup Old System](completed/TICKET-113-cleanup-old-system.md) - ✅ Complete (2025-11-17) - *Phase 5: Remove old code*

**Supersedes:**
- TICKET-076: Failed Stripe Payments Tracking - ❌ **SUPERSEDED** - Work preserved in `backup/ticket-076-complete` branch

**See:** [docs/STRIPE_IMPORT_PLAN.md](../docs/STRIPE_IMPORT_PLAN.md) - ✅ COMPLETE (2025-11-17)

---

#### Admin Page UX Improvements
- [TICKET-114: Add Clear Filters Button to Admin Page](TICKET-114-admin-clear-filters-button.md) - 📋 Planned (🟢 Low, XS) - *Quick filter reset*
- [TICKET-115: Add Edit Donation Status to Admin Page](TICKET-115-admin-edit-donation-status.md) - 📋 Planned (🔴 High, M) - *Manual status correction*
- [TICKET-116: Add Archive Functionality to Admin Page](TICKET-116-admin-archive-donations.md) - 📋 Planned (🟡 Medium, S) - *Soft delete for invalid donations*
- [TICKET-117: Standardize Admin Page Card Design](TICKET-117-admin-consistent-card-design.md) - 📋 Planned (🟢 Low, XS) - *Visual consistency*
- [TICKET-118: Add Source Tracking to Donations](TICKET-118-donation-source-tracking.md) - 📋 Planned (🟡 Medium, S) - *CSV/webhook/manual audit trail*

#### Infrastructure & Deployment
- [TICKET-138: Automated Deployment Script](TICKET-138-automated-deployment-script.md) - ⏸️ Blocked (🟡 Medium, L) - *Implementation complete, blocked pending real deployment to test*

#### Feature Development
- [TICKET-011: Recurring Donation Tracking](TICKET-011-recurring-donation-tracking.md) - 📋 Planned
- [TICKET-012: Stripe Webhook Integration](TICKET-012-stripe-webhook-integration.md) - 📋 Planned
- [TICKET-018: Fix Donation Amount Decimal Formatting](TICKET-018-donation-amount-decimal-formatting.md) - 📋 Planned
- [TICKET-019: Multi-Page Architecture with React Router](TICKET-019-multi-page-architecture-react-router.md) - 📋 Planned
- [TICKET-022: Anonymous Donation Support](TICKET-022-anonymous-donation-support.md) - 📋 Planned
- [TICKET-046: Add Project Filter to Donations Page](TICKET-046-donation-list-project-filter.md) - 📋 Planned
- [TICKET-086: Delete Donation Within 24-Hour Window](TICKET-086-delete-donation-24-hour-window.md) - 📋 Planned (🟡 Medium, S) - *Quick error correction*
- [TICKET-087: Donor Bulk Operations](TICKET-087-donor-bulk-operations.md) - 📋 Planned (🟡 Medium, M) - *Archive/restore/export multiple donors*
- [TICKET-089: Archived Donor Donation Visibility Policy](TICKET-089-archived-donor-donation-visibility.md) - 📋 Planned (🟡 Medium, S) - *Business rule + indicator*
- [TICKET-090: Fix Cypress in Docker (Alpine ARM64)](TICKET-090-fix-cypress-docker-alpine-arm64.md) - 📋 Planned (🟡 Medium, M) - *Switch to Debian base image*
- [TICKET-091: Admin Page with CSV Import GUI](TICKET-091-admin-page-csv-import-gui.md) - 📋 Planned (🔴 High, M) - *CSV import via web interface*

#### Stripe Integration

**⭐ PERMANENT (Production Code):**
- [TICKET-076: Failed Stripe Payments Tracking](TICKET-076-failed-stripe-payments-tracking.md) - ⏸️ **Paused - Superseded by TICKET-109/110/111** (🔴 High, M) - *Work preserved in backup/ticket-076-complete branch*

**🗑️ TEMPORARY (One-Time Use):**
- [TICKET-071: Stripe CSV Batch Import Task](completed/TICKET-071-stripe-csv-batch-import-task.md) - ✅ Complete (2026-01-06) - *MVP batch import - delete after TICKET-026 webhooks stable*
- [TICKET-072: Import Error Recovery UI](TICKET-072-import-error-recovery-ui.md) - 📋 Planned (🟢 Low, M) - *Optional: skip if <10 failures*

**POST-MVP (Future Enhancements):**
- [TICKET-026: Stripe Webhook Integration](TICKET-026-stripe-import-webhook-integration.md) - 🔵 Live, watching the first real payments (🟡 Medium, M) - *Webhook first, daily sync as backup, creates and flags new donors and children, Hope House has its own project, see docs/stripe-sync.md*
- [TICKET-027: Stripe Description Mapping Management](TICKET-027-stripe-description-mapping-management.md) - 📋 Planned (🟢 Low, S) - *Admin UI for mapping rules*

#### Sponsorship & Children Features
- [TICKET-048: Stripe Sponsorship & Child Extraction](TICKET-048-stripe-sponsorship-child-extraction.md) - 📋 Planned (🟡 Medium, M)
- [TICKET-058: Donor Sponsorship List Endpoint](TICKET-058-donor-sponsorship-list-endpoint.md) - 📋 Planned (🟢 Low, S)
- [TICKET-059: Child Info Display on Donation Pages](TICKET-059-child-info-display-donation-pages.md) - 📋 Planned (🟡 Medium, S)
- [TICKET-061: Auto-Create Sponsorship from Donation](TICKET-061-auto-create-sponsorship-from-donation.md) - 📋 Planned (🟡 Medium, M)
- [TICKET-092: Child Name+Gender Uniqueness Validation](TICKET-092-child-name-gender-uniqueness-validation.md) - 📋 Planned (🟡 Medium, S) - *Prevent duplicate children*
- [TICKET-093: Project Icons on Projects Page](TICKET-093-project-icons-on-projects-page.md) - 📋 Planned (🟢 Low, XS) - *Visual clarity*
- [TICKET-101: Donation Photo Upload (Check Images)](TICKET-101-donation-photo-upload-check-images.md) - 📋 Planned (🔴 High, L) - *Required photo for check donations*
- [TICKET-102: Child Photo Upload](TICKET-102-child-photo-upload.md) - 📋 Planned (🟡 Medium, M) - *Optional profile photos for sponsored children*
- [TICKET-103: Monthly Donation Report](TICKET-103-monthly-donation-report.md) - 📋 Planned (🔴 High, M) - *Individual row per donation with totals*
- [TICKET-104: Quarterly Donation Report](TICKET-104-quarterly-donation-report.md) - 📋 Planned (🔴 High, M) - *Consolidated by donor with gross/net amounts*
- [TICKET-105: Annual Donation Report](TICKET-105-annual-donation-report.md) - 📋 Planned (🔴 High, S) - *Year-end report for tax receipts*
- [TICKET-106: Admin Override for Donation Deletion](TICKET-106-admin-override-donation-deletion.md) - 📋 Planned (🟡 Medium, M) - *Admin bypass for 24-hour delete restriction*
- [TICKET-133: Individual Donor Giving Statements](TICKET-133-individual-donor-giving-statements.md) - 📋 Planned (🔴 High, M) - *Personalized PDF statements for donor tax documentation*

#### Testing & Quality Assurance

**E2E Test Coverage:**
- [TICKET-080: Sponsorship Management E2E Tests](TICKET-080-sponsorship-management-e2e-tests.md) - 📋 Planned (🔴 High, L) - *End/reactivate/delete actions + filters + duplicate detection*
- [TICKET-081: Donor Archive/Restore Extended E2E Tests](TICKET-081-donor-archive-restore-extended-e2e-tests.md) - 📋 Planned (🟢 Low, S) - *Data preservation validation*
- [TICKET-082: Smart Sponsorship Detection E2E Tests](TICKET-082-smart-sponsorship-detection-e2e-tests.md) - 📋 Planned (🟡 Medium, M) - *Auto-creation workflows*
- [TICKET-083: Multi-Page Integration E2E Tests](TICKET-083-multi-page-integration-e2e-tests.md) - 📋 Planned (🟢 Low, S) - *State persistence + cross-page workflows*
- [TICKET-084: Error Handling & Form Validation E2E Tests](TICKET-084-error-handling-validation-e2e-tests.md) - 📋 Planned (🟡 Medium, M) - *Validation + API errors*
- [TICKET-121: Children Management E2E Tests](TICKET-121-children-management-e2e-tests.md) - 📋 Planned (🟡 Medium, S - 2-3h) - *Child CRUD, archive/restore, gender field, search/filtering*
- [TICKET-122: Donations Extended E2E Tests](TICKET-122-donations-extended-e2e-tests.md) - 📋 Planned (🟡 Medium, M - 3-4h) - *Edit/delete, status filtering, payment method filtering, project/sponsorship linking*
- [TICKET-124: Cross-Feature Integration E2E Tests](TICKET-124-cross-feature-integration-e2e-tests.md) - 📋 Planned (🟡 Medium, M - 3h) - *Donation→Project, Donation→Sponsorship, cascade delete prevention*
- [TICKET-125: Accessibility E2E Tests](TICKET-125-accessibility-e2e-tests.md) - 📋 Planned/POST-MVP (🟢 Low, M - 2-3h) - *Keyboard navigation, ARIA labels, focus management, WCAG 2.1 AA*

#### Code Quality & Architecture Improvements

**Medium Priority:**
- [TICKET-034: Create Query Objects for Complex Database Queries](TICKET-034-create-query-objects-complex-database-queries.md) - 📋 Planned (🟡 Medium, M) - *Updated with ChildrenController example*
- [TICKET-033: Implement Policy Objects for Authorization](TICKET-033-implement-policy-objects-authorization.md) - 📋 Planned (🟡 Medium, M)
- [TICKET-131: Extend Custom Hooks with CRUD Methods](TICKET-131-extend-custom-hooks-crud-methods.md) - 📋 Planned (🟡 Medium, M - 3-4h) - *Move API calls from pages to hooks (DRY)*

**Low Priority:**
- [TICKET-039: Add Donation Status Enum Validation](TICKET-039-add-donation-status-enum-validation.md) - 📋 Planned (🟢 Low, S)
- [TICKET-040: Implement Context API for Donor/Donation State](TICKET-040-implement-context-api-donor-donation-state.md) - 📋 Planned (🟢 Low, L)
- [TICKET-043: Refine Controller Concerns Implementation](TICKET-043-refine-controller-concerns-implementation.md) - 📋 Planned (🟢 Low, S)
- [TICKET-045: Refactor DonorImportService Complexity](TICKET-045-refactor-donor-import-service-complexity.md) - 📋 Planned (🟢 Low, M)
- [TICKET-098: Evaluate Form Objects Pattern](TICKET-098-evaluate-form-objects-pattern.md) - 📋 Planned (🟢 Low, S) - *Research ticket for complex form validation*

---

## Quick Stats

- **Total Tickets:** 120
- **Completed:** 71 (59%)
- **In Progress:** 0
- **Planned:** 47
- **Blocked:** 0
- **Estimated Hours Remaining:** ~193.5 hours (~4.8 weeks)
- **Deferred/Accepted Risk:** 1
- **Canceled/Superseded:** 3 (TICKET-041, TICKET-051, TICKET-120)

### By Category

- **Infrastructure & Deployment:** 1 planned (~10h), 2 completed
  - ✅ TICKET-136 (Production Google OAuth Setup - complete)
  - ✅ TICKET-137 (Production Infrastructure & Deployment - complete)
  - 📋 TICKET-138 (Automated Deployment Script - planned)
- **Feature Development:** 20 planned (~72.5h), 14 completed
  - New: TICKET-100 (Donor Address), TICKET-101 (Check Photos), TICKET-102 (Child Photos), TICKET-103/104/105 (Reports), TICKET-106 (Admin Delete Override), TICKET-133 (Donor Statements)
- **Stripe Integration:** 3 planned (~19h), 2 completed
  - **PERMANENT:** ✅ TICKET-070 (core service - complete), TICKET-076 (failed payments tracking - planned)
  - **TEMPORARY:** ✅ TICKET-071 (batch import - complete), TICKET-072 (error UI - optional)
  - **POST-MVP:** 🟢 TICKET-026 (webhooks - ready, updated for TICKET-112), TICKET-027 (mapping UI - future)
- **Admin Page Improvements:** 5 planned (~5h), 1 completed
  - ✅ TICKET-119: Move Projects to Admin Tab (complete)
  - TICKET-114/115/116/117/118 (filters, status edit, archive, design, source tracking)
- **Sponsorship & Children Features:** 7 planned (~29h), 11 completed
  - ✅ TICKET-077: Last Donation Date Tracking (complete)
  - ✅ TICKET-100: Add Physical Address to Donor Records (complete)
  - New: TICKET-102 (Child Photos)
  - ❌ TICKET-051: Superseded by TICKET-119
- **Testing & Quality Assurance:** 10 planned (~27h), 1 completed
  - ✅ TICKET-108: E2E Test Infrastructure (complete)
  - New: TICKET-121 (Children E2E), TICKET-122 (Donations E2E), TICKET-123 (Projects E2E), TICKET-124 (Cross-feature E2E), TICKET-125 (Accessibility E2E)
- **Code Quality & Architecture:** 10 planned (~32.5h), 30 completed
  - ✅ TICKET-099: Expand Custom Hooks Library (complete)
  - ❌ TICKET-120: Canceled (wrong direction - adds Cancel buttons)
  - New from CODE_SMELL_ANALYSIS (2025-11-26):
    - TICKET-127: Form & Dialog UX Consistency (2-3h)
    - TICKET-131: Extend Custom Hooks with CRUD Methods (3-4h)
    - TICKET-132: Add Ransackable Method Comments (0.5h)
- **Deferred/Accepted Risk:** 1 (TICKET-049)
- **Canceled/Superseded:** 3 (TICKET-041, TICKET-051, TICKET-120)

### Code Lifecycle Guide

**PERMANENT CODE (Keep Forever):**
- ✅ TICKET-070: `StripePaymentImportService` - Core donation processing (reused by webhooks) - **COMPLETE**
- 📋 TICKET-026: `Webhooks::StripeController` - Production webhook endpoint - **PLANNED**

**TEMPORARY CODE (MVP - Delete After Webhooks Stable):**
- ✅ TICKET-071: `StripeCsvBatchImporter` + rake task - MVP batch wrapper - **COMPLETE (2026-01-06)**
- 📋 TICKET-072: `ImportError` model + UI - Optional error review (skip if <10 failures) - **PLANNED**

**Implementation Order:**
1. ✅ TICKET-070 (foundation - PERMANENT) - **COMPLETE**
2. ✅ TICKET-071 (batch import - MVP TEMPORARY) - **COMPLETE (2026-01-06)**
3. ✅ Run CSV import (production data migration) - **VALIDATED**
4. TICKET-072 (only if >10 failures - OPTIONAL)
5. **POST-MVP:** TICKET-026 (webhooks - PERMANENT, reuses TICKET-070)
6. Delete TICKET-071 and TICKET-072 code (after TICKET-026 stable)
7. **POST-MVP:** TICKET-027 (mapping admin UI - FUTURE)

---

*For ticket template and conventions, see [CLAUDE.md](../CLAUDE.md)*

*Project documentation has been moved to the [docs/](../docs/) folder for better organization.*
