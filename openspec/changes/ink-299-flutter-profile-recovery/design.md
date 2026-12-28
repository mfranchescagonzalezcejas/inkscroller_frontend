# Design

## Context

See `proposal.md` for motivation and `specs/authenticated-profile-recovery/spec.md` for behavior. The auth notifier already checks verified users' backend profiles and tracks `profileCompletionPending`; `RegisterPage` already has a metadata-only completion mode. The router currently excludes verified users from auth-only screens, so recovery needs a deliberate exception. Profile retrieval already has separate loading/error/profile state in the profile feature.

## Goals / Non-Goals

**Goals:** Connect an authoritative incomplete-profile result to the existing completion UI; keep retrieval failures retryable and separate; preserve account identity and other app state; refresh profile-derived state only after persistence succeeds.

**Non-Goals:** Change backend contracts or age-rating rules, add auth providers, implement WU2/WU3, or add cache/infrastructure behavior.

## Decisions

1. **Keep the existing recovery UI and write use case.** Extend the current auth/profile orchestration instead of creating another registration or profile-edit flow. The existing update contract writes username and birth date together; when one field is already authoritative, prefill it and preserve it in the validated submission rather than inventing a replacement.
2. **Use successful profile retrieval as the only completeness authority.** A request failure is a retrieval error, not evidence that required fields are missing. Preserve a pending recovery flag across transient failures when already established, and provide retry; never clear auth or infer missing values from Firebase metadata.
3. **Route by verified user plus explicit pending state.** Make the recovery exception narrow and exempt the recovery destination from redirecting back to itself. Guests and unverified users retain existing routing.
4. **Fence async state by account and submission.** Keep profile completion checks deduplicated and reject results for a UID that is no longer current. Prevent a second write while completion is in progress; only successful persistence clears pending state.
5. **Refresh existing providers after successful persistence.** Reload the authoritative profile and any profile-derived preference resolution through current provider APIs; do not overwrite unrelated user preferences or introduce a new preference model.
6. **Preserve age policy.** Missing/unknown birth date continues to resolve Safe; age eligibility remains at the existing 16/18 boundaries. Recovery never selects a rating automatically.
7. **Fence asynchronous work by session, not only UID.** Every auth-session transition advances a process-local monotonic generation. Profile checks, completion writes, profile reloads, router recovery state, and display-name synchronization must capture and validate that generation before applying results. A → B → A therefore cannot revive an earlier A response.
8. **Own completion synchronization outside the widget.** The auth/profile state layer coordinates persisted profile response, authoritative reload, provider synchronization, and router refresh. The recovery page may navigate when mounted, but it does not own the refresh or invalidation. If reload fails after persistence, retain the authoritative persisted profile as complete, surface a retryable profile error, and do not route back to registration.
9. **Keep preferences intact.** Profile-derived content-rating state recomputes from the synchronized authoritative profile; the recovery flow does not re-fetch, rewrite, or reset stored reading preferences.

Alternatives rejected: forcing sign-up again (risks identity duplication); treating every HTTP/profile error as missing metadata (false redirects and loss of retry semantics); constructing a second profile completion screen (duplicates validation and navigation behavior); defaulting a birth date or All rating (fabricates user data/privilege).

## Risks / Trade-offs

- [Router/provider refresh ordering] → Verify redirect behavior on state changes and cover same-session and cold-start recovery without a loop.
- [Session ABA race] → Exercise A → B and A → B → A with delayed profile/check/write results; reject results from older session generations even when UIDs match.
- [Widget disposal during completion] → Complete persistence and reload in notifier/provider state before publishing the route refresh; widget navigation remains optional and mounted-guarded.
- [Failed post-persistence reload] → Preserve the persisted response in profile state and keep retry state separate from completion-pending state.
- [Firebase display-name synchronization] → Capture the originating session, invoke only while it is current, and never apply a late response to the next session.
- [Partial stored metadata with a two-field update contract] → Prepopulate valid existing values and require explicit confirmation/validated values for only missing data; verify the endpoint's response and persistence behavior with synthetic tests, without live requests.
- [Age-rating state refresh] → Re-resolve from refreshed authoritative profile while retaining Safe until that result is available.
- [Existing config mismatch] → OpenSpec CLI reports `Unknown artifact ID in rules: "apply"`, `"verify"`, and `"archive"`; use its supported spec-driven artifact output and record this as a tooling limitation, not an implementation change.

## Migration Plan

No backend or persistent client-data migration. Roll back by reverting the local candidate's source, tests, and OpenSpec artifacts; existing Firebase identity and backend records are untouched by this client implementation.
