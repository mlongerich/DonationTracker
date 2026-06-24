---
author: both
created: 2025-12-07
updated: 2026-06-24
tags: [project, ticket, tooling, pre-commit]
---

# Standalone — TICKET-135: Fix [skip-docs] commit message tag in pre-commit hook

**Parent epic:** none (developer tooling fix)
**Status:** Not started
**Depends on:** none
**Unblocks:** none

---

## Business context

**Problem / user story**
The pre-commit doc-check hook documents `[skip-docs]` as a valid bypass tag, but the tag never works. Every commit that legitimately skips documentation — test fixes, formatting, infrastructure — requires `SKIP_DOC_CHECK=1` as an environment variable instead. The tag is advertised in the hook output but silently ignored.

**Scope boundary**
Delivers: `[skip-docs]` tag in a commit message (case-insensitive, anywhere in the message) bypasses documentation validation, consistent with how `SKIP_DOC_CHECK=1` behaves.
Does not deliver: changes to any other hook behaviour, new bypass mechanisms, or documentation validation logic changes.

**Acceptance criteria**
1. `git commit -m "fix: test updates [skip-docs]"` bypasses the documentation check and exits with success.
2. `git commit -m "fix: test updates [SKIP-DOCS]"` (uppercase) bypasses the check.
3. `[skip-docs]` in the commit message body (not just the first line) bypasses the check.
4. `SKIP_DOC_CHECK=1 git commit -m "..."` continues to bypass as before.
5. A commit message with no `[skip-docs]` tag and no env var still triggers normal validation.

---

## UX requirements

*No user-facing UI. Section omitted.*

---

## Technical constraints

**API / data contracts**
No endpoints affected.

**Patterns to follow**
The bypass logic lives in `scripts/check-documentation.sh`. The `SKIP_DOC_CHECK=1` check at line 5 is the reference pattern for how a bypass should look and feel.

**Architecture decisions**
The root cause is in `scripts/check-documentation.sh` lines 11-15. The commit message is read using `git log --format=%B -n 1` — which returns the last *committed* message, not the message being formed. Because this command succeeds, the `||` fallback to `cat .git/COMMIT_EDITMSG` is never reached. During a pre-commit hook, `.git/COMMIT_EDITMSG` holds the message for the commit in progress and is the correct source. The `grep` also uses `-q` (case-sensitive) instead of `-qi` (case-insensitive).

The fix must:
- Read commit message from `.git/COMMIT_EDITMSG` only (drop the `git log` path entirely)
- Use case-insensitive grep for the `[skip-docs]` pattern

---

## Quality requirements

**Test scenarios**
- After the fix, run `git commit -m "test [skip-docs]"` on a staged change that would normally trigger the doc check — confirm it passes.
- Run `git commit -m "test [SKIP-DOCS]"` — confirm it passes.
- Run a normal commit with a TICKET-XXX reference but no tag — confirm doc check still fires.
- Run `SKIP_DOC_CHECK=1 git commit -m "test"` — confirm it still bypasses.

**Edge cases**
- `.git/COMMIT_EDITMSG` does not exist on a fresh repo with no commits. The read should fall back to empty string so the hook does not error.
- The `[skip-docs]` text could appear anywhere in a multi-line commit message body.

---

## Security considerations

No new attack surface. The bypass still only affects the documentation check step, not the backend/frontend quality checks.

---

## Implementation notes

*(Leave blank before work starts.)*

---

## Post-ticket check

- [ ] Acceptance criteria met — verify each criterion.
- [ ] All automated tests for this ticket pass.
- [ ] If this ticket touched the dashboard UI: every interaction verified against `docs/design-guide.md`. New patterns added to the guide before committing.
- [ ] If any test broke during this ticket: root cause fixed (not the test). Finding logged.
- [ ] **Bubble up** — Did this ticket reveal anything that changes the epic scope, spec, business logic, or future ticket scope? If yes: update the relevant files now. Do not carry this forward.
- [ ] **Diffuse down** — Did this ticket establish new patterns, API contracts, or architectural decisions that the next ticket depends on? If yes: update the next ticket's Technical constraints section now, before work on it begins.
- [ ] `docs/notes.md` updated with anything unexpected.
- [ ] Work committed.
- **Notify Michael: state which ticket is done, what was delivered, and what the next ticket is. Stop here.**
