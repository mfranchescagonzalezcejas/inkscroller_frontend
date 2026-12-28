# INK-299 WU1 — Authenticated Flutter profile recovery
Branch: `fix/299-flutter-profile-recovery` · Delivery: local candidate only · Runner: FVM Flutter/Dart

## Specs

### S1 — Recover authenticated incomplete profiles
Authorized scope: Flutter client profile recovery only. Acceptance criteria: “Recover authenticated users with incomplete backend profiles without forcing registration again, losing their Firebase identity or silently fabricating missing profile data.” “Distinguish authenticated complete profiles from authenticated incomplete profiles.” “Reuse existing profile completion and onboarding flows wherever appropriate.” “Require explicit validated user input and successful persistence.” “Handle missing username, missing birth date and both missing.” “Preserve existing authentication, library, reading progress and unrelated preferences.” “Prevent redirect loops, duplicate submissions and stale cross-account state.” “Preserve guest and unverified-user behavior.” “Refresh authoritative profile and relevant preference state after successful completion.” “Handle failed persistence with recoverable UI states.”

### S2 — Do not infer completion from a failed profile read
Authorized scope: profile-state and auth-routing handling needed by S1. Acceptance criteria: “Distinguish authoritative missing fields from loading, network errors, offline states and failed profile retrieval.” A profile error remains retryable and does not fabricate incomplete/complete status or clear a previously established recovery requirement.

### S3 — Preserve age-rating eligibility and Safe default
Authorized scope: recovery must not alter age policy or the existing WU2 content-rating implementation. Acceptance criteria: “Keep Safe restrictions until authoritative age eligibility is established.” “Preserve the existing age eligibility policy: - Guest, unknown age or under 16: Safe. - Ages 16–17: eligible for Suggestive. - Ages 18+: eligible for All.” “Never automatically select All or invent a birth date.”

### S4 — Localized, synthetic, behavior-level verification
Acceptance criteria: “Localize any new user-visible strings.” “Do not introduce new authentication providers.” “Use deterministic synthetic data. Do not access real user credentials.” Cover the requested scenarios: complete authenticated profile; missing username; missing birth date; both missing; loading profile; network/server failure; retry after retrieval failure; failed persistence; successful completion and navigation; duplicate submission prevention; guest; unverified user; under-16; age 16–17; adult; logout/account switching; stale asynchronous response; existing preferences preserved.

### S5 — Scope and safety limits
In scope: this Flutter client work unit and its OpenSpec/ODD artifacts and tests. Excluded verbatim: “No backend modifications.” “No infrastructure or production changes.” “No live API requests.” “No physical-device installation.” “No WU2 content rating model/cache implementation.” “No WU3 language implementation.” “No CI/CD changes.” “No dependency upgrades.” “No global tooling changes.” “No additional worktrees.” “No application of the preserved configuration stash.” “No RDD operations beyond read-only mode verification.” “No historical authority repair or deletion.” “No provider-defect reports.” “No Jira or Notion mutations.” “No commit, push, MR, merge, tag, release or deployment.”

### S6 — R1 session-bound recovery and synchronization
Authorized scope: the existing INK-299 WU1 Flutter candidate only. Acceptance criteria: address the seven R1 correction requirements verbatim in L4, particularly session-scoped asynchronous operations, route-state isolation, provider synchronization independent of RegisterPage lifecycle, and a recoverable post-persistence profile reload failure.

## Tasks

- T1 (S1–S5): Inline implementation with behavior-first tests; one cohesive Flutter recovery change plus OpenSpec docs; status: partial (implementation and functional checks complete; independent item-4 verifier unavailable due scratch disk quota); Risk: item 4 (UID-scoped async checks and duplicate-submit races); commit: none (commits explicitly excluded).
- T2 (S6): Inline bounded R1 correction with behavior-first regressions for session identity, provider synchronization ordering, retries, and router integration; status: partial (all executable requested checks passed; independent item-4 verification not run because R1 prohibits isolated SDK copies; no independent verdict claimed); Risk: item 4 (concurrent account/session transitions); commit: none.

## Log

- L1 (2026-12-28) — Original request verbatim:

```text
# INK-299 — WU1: Flutter authenticated profile recovery

## Execution authorization

The project maintainer explicitly authorized temporarily disabling RDD at clone scope for InkScroller Flutter and continuing under ordinary repository policy.

This is a new development session, not a continuation of the previous blocked provider-consent transaction.

Verify the current RDD mode using the native read-only status command. Expected: global on, clone-local off.

Report RDD as disabled/unmanaged. Do not start RDD assessments, reviews, repairs, receipt operations, or provider-defect reporting. Preserve all historical authority records.

## Repository context

- Repository: inkscroller_frontend
- Directory: /home/merce/01_Projects/inkscroller_frontend
- Branch: fix/299-flutter-profile-recovery
- Baseline: baa6e304748c6a0dcbc9586d229eafa172a91334
- Jira: INK-299
- Work unit: WU1
- Flutter: 3.41.5 via FVM
- OpenSpec: 2.1.1
- Gentle AI: 5.4.0

Use the original project directory. Do not create additional worktrees.

Existing CodeGraph, Engram, ATL registry and OpenSpec configuration are available and have already been investigated. OpenSpec apply and verify rules have been normalized locally.

Do not repeat the tooling investigation or initialize CodeGraph.

## Confirmed functional evidence

The Flutter 1.1.1 to 1.1.2 release comparison showed no Dart source changes. The intervening changes affected release workflows and API environment selection.

Authenticated DEV diagnostics returned:
- Profile with birth date and username.
- Preferences with content_rating_filter=all.
- Correct catalogue filtering for safe, suggestive and all.

Authenticated internal PROD diagnostics returned:
- HTTP 200 profile with missing birth date and username.
- HTTP 200 preferences with content_rating_filter=null.
- Safe-only catalogue results regardless of requested rating.

Firebase authentication succeeded.

The current Flutter content rating resolution depends on authoritative profile birth date, not merely Firebase email verification.

The backend migration retained Firebase identities while starting with a fresh PostgreSQL database. This is consistent with the observed incomplete profile, but do not assume that every affected account has the same cause.

## Functional objective

Recover authenticated users with incomplete backend profiles without forcing registration again, losing their Firebase identity or silently fabricating missing profile data.

## Acceptance requirements

1. Distinguish authenticated complete profiles from authenticated incomplete profiles.
2. Distinguish authoritative missing fields from loading, network errors, offline states and failed profile retrieval.
3. Reuse existing profile completion and onboarding flows wherever appropriate.
4. Require explicit validated user input and successful persistence.
5. Handle missing username, missing birth date and both missing.
6. Preserve existing authentication, library, reading progress and unrelated preferences.
7. Prevent redirect loops, duplicate submissions and stale cross-account state.
8. Preserve guest and unverified-user behavior.
9. Keep Safe restrictions until authoritative age eligibility is established.
10. Preserve the existing age eligibility policy:
    - Guest, unknown age or under 16: Safe.
    - Ages 16–17: eligible for Suggestive.
    - Ages 18+: eligible for All.
11. Never automatically select All or invent a birth date.
12. Refresh authoritative profile and relevant preference state after successful completion.
13. Handle failed persistence with recoverable UI states.
14. Localize any new user-visible strings.
15. Do not introduce new authentication providers.

## Execution workflow

Follow AGENTS.md and the installed OpenSpec skills.

Execute one cohesive work unit:

1. CodeGraph-first targeted exploration.
2. OpenSpec proposal, specifications, design and tasks.
3. Behavior-first regression tests.
4. Minimal functional implementation.
5. Applicable unit, widget and integration tests using synthetic fixtures.
6. OpenSpec verification.
7. Formatting and static analysis via FVM.
8. Versioned documentation and conventional read-only candidate inspection.

Use existing Clean Architecture, Riverpod, get_it and GoRouter patterns.

Keep the implementation focused on the single causal invariant: authoritative incomplete-profile recovery.

Avoid unnecessary refactors and dependency updates. Forecast the change scope before editing and justify any expansion.

## Required regression scenarios

- Complete authenticated profile.
- Missing username.
- Missing birth date.
- Both fields missing.
- Loading profile.
- Network or server failure.
- Retry after profile retrieval failure.
- Failed profile persistence.
- Successful completion and navigation.
- Duplicate submission prevention.
- Guest session.
- Unverified authenticated user.
- Under-16 user.
- User aged 16–17.
- Adult user.
- Logout and account switching.
- Stale asynchronous profile response.
- Existing preferences preserved.

Use deterministic synthetic data. Do not access real user credentials.

## Validation

Use FVM for all Flutter and Dart commands.

Run applicable focused tests, the full existing test suite where feasible, static analysis, formatting checks and git diff --check.

Report actual commands, exit codes, test counts and failures. Do not claim physical-device or live API validation from synthetic tests.

## Strict exclusions

- No backend modifications.
- No infrastructure or production changes.
- No live API requests.
- No physical-device installation.
- No WU2 content rating model/cache implementation.
- No WU3 language implementation.
- No CI/CD changes.
- No dependency upgrades.
- No global tooling changes.
- No additional worktrees.
- No application of the preserved configuration stash.
- No RDD operations beyond read-only mode verification.
- No historical authority repair or deletion.
- No provider-defect reports.
- No Jira or Notion mutations.
- No commit, push, MR, merge, tag, release or deployment.

## Final checkpoint

Return a consolidated report containing:

- Baseline and branch.
- Root cause and supporting source evidence.
- ODD artifacts and completion status.
- Implemented behavior.
- Files changed and additions/deletions.
- Acceptance criteria matrix.
- Test commands and results.
- Static analysis and formatting results.
- Remaining limitations.
- Manual QA scenarios.
- Rollback strategy.
- RDD_MODE=disabled/unmanaged.
- HISTORICAL_AUTHORITY_MODIFIED=NO.
- ORIGINAL_STASH_MODIFIED=NO.
- BACKEND_MODIFIED=NO.
- INFRASTRUCTURE_MODIFIED=NO.
- PRODUCTION_MODIFIED=NO.
- REMOTE_MODIFIED=NO.
- COMMIT_CREATED=NO.
- WU1_STATUS.

Stop with the local candidate ready for maintainer inspection. Do not perform delivery operations.

Prioritize implementation and verification over repeated environment exploration. Only stop for genuine functional, safety or repository-policy blockers.
```
- L2 (2026-12-28): Added OpenSpec proposal/spec/design/tasks (4/4 valid; strict validation passed). Behavior-first router test initially failed compilation because `profileCompletionPending` was not accepted; retry and submission tests likewise exposed missing APIs. Implemented UID-scoped profile completion state, retry, duplicate-submit guard, router refresh/redirect, existing-field prefill, and post-persistence authoritative profile/content-rating refresh without reloading or overwriting unrelated preferences. Focused FVM tests passed 53 cases across auth notifier, auth router, recovery prefill widget, and content-rating resolution; full `fvm flutter test` passed 612 tests. Synthetic fixtures only. No new localized strings were required. `fvm dart format --output=none --set-exit-if-changed` passed after final formatting; `openspec validate ink-299-flutter-profile-recovery --strict` and `git diff --check` passed. `fvm flutter analyze` exited 1 with 9 `info` diagnostics in pre-existing one-line debug branches in `auth_notifier.dart`; no new analyzer diagnostics remain.
- L3 (2026-12-28): Independent verification was required for Risk item 4. The verifier first could not find FVM under its isolated HOME; parent confirmed the local 3.41.5 SDK and resumed the same verifier with an authorized scratch-copy hypothesis. Copying that SDK into scratch failed with `Se ha excedido la cuota de disco`; no tests or analysis ran in either verifier attempt. Scratch `/tmp/ink299-verify-1whbNV` was removed by the parent. Independent verdict remains unavailable; do not claim independent PASS. No RDD lifecycle or authority operation was performed.
- L4 (2026-12-28) — R1 request verbatim:

```text
INK-299 WU1 — bounded candidate correction R1.

Continue from the existing staged candidate. Do not restart the implementation or repeat tooling discovery.

Repository: ~/01_Projects/inkscroller_frontend
Branch: fix/299-flutter-profile-recovery
HEAD: baa6e304748c6a0dcbc9586d229eafa172a91334
Current staged patch SHA-256: e2abb70d43f0ce97421c4866ae3eb285f6e615e9f9bc76366506cc0a35b45117

Maintainer decisions:
- RDD remains disabled/unmanaged for this clone only.
- Follow ordinary repository policy, ODD, OpenSpec and strict TDD.
- Use the existing checkout. No new worktrees or isolated SDK copies.
- Preserve the original configuration stash and production candidate.
- Do not install GGA, upgrade dependencies, repair historical RDD authority or modify global tooling.

Address the following review findings:

1. Fix all nine curly_braces_in_flow_control_structures diagnostics in auth_notifier.dart. Require flutter analyze exit 0 without suppressions.

2. Inspect and reproduce the potential race between successful profile persistence, triggerRouterRefresh, RegisterPage disposal, authoritative profile reload and contentRatingResolutionProvider invalidation.

Ensure successful profile recovery and state synchronization do not depend on a mounted RegisterPage. Establish a deterministic ordering and avoid using WidgetRef or BuildContext after disposal.

3. Verify account isolation across asynchronous profile reads, submissions, Firebase displayName synchronization, profile reload and navigation. Cover A → B and A → B → A session transitions. UID equality alone must not be treated as proof that an asynchronous operation belongs to the current session.

4. Verify that router recovery state cannot leak across account changes, logout or failed sign-in. Test actual notifier/router integration, not only the pure redirect helper.

5. Verify the authoritative profile and preference providers after successful recovery. Preserve stored preferences. Refresh or invalidate account-scoped state only where required. Do not automatically select All, fabricate birth dates or introduce unrelated preference writes.

6. Verify that a failed profile reload after successful persistence is recoverable and does not create a registration loop or false completion state.

7. Verify that existing authoritative profile values are retained correctly, including form validation and failed submission retry.

Use behavior-first regression tests for confirmed defects. Do not rewrite unrelated authentication flows. Keep the correction minimal and forecast its size before editing.

Update the existing ODD and OpenSpec evidence with actual findings, tests and remaining limitations. Do not archive the change.

Verification:
- Focused regression tests.
- fvm flutter test --no-pub
- fvm flutter analyze --no-pub
- FVM Dart formatting check.
- openspec validate ink-299-flutter-profile-recovery --strict
- git diff --cached --check
- git diff --check

Stage only intended candidate files. Report the final staged patch hash, per-directory diff size, test counts and analyzer exit code.

No physical device is connected. Do not attempt device tests, live API calls or production access. Do not fabricate independent verification.

No commit, push, MR, merge, Jira mutation or deployment.

Stop with WU1_STATUS=READY_FOR_MAINTAINER_REVIEW or PARTIAL_VERIFICATION, according to actual evidence.
```
- L5 (2026-12-28): Fixed the nine `curly_braces_in_flow_control_structures` findings with braces and no suppression. Reproduced the completion ordering issue with a widget test that retries after persistence failure, starts an authoritative reload, disposes RegisterPage while the reload is pending, then completes the reload and asserts the profile/content-rating provider state and stored Safe preference. Added A→B→A tests for auth profile reads, completion writes, UserProfileNotifier reads/updates/displayName sync, plus actual auth-notifier/router signal checks for failed sign-in and logout. Introduced a monotonic session generation (not UID-only) and session-scoped router/profile provider state. AuthNotifier now owns post-persistence reload; it keeps recovery pending until reload resolves, preserves the persisted PATCH profile on reload failure, exposes retry via profile state, then refreshes router. RegisterPage only reads notifier via WidgetRef before await; after await it checks mounted before context navigation. Existing preferences are not re-fetched or written; content rating recomputes from synchronized UserProfile.

  Verification (all with the existing FVM SDK, no `pub get`): focused `fvm flutter test --no-pub` suite passed 73; `fvm flutter test --no-pub` passed 620; `fvm flutter analyze --no-pub` exit 0; `fvm dart format --output=none --set-exit-if-changed` passed; `openspec validate ink-299-flutter-profile-recovery --strict` passed; `git diff --cached --check` and `git diff --check` passed. No device/live API tests. Independent verification was not run because the user forbade isolated SDK copies; no independent PASS is claimed.
