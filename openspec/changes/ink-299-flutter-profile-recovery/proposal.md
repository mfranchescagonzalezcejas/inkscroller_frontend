# Proposal

## Why

Authenticated Firebase users can have backend profiles with missing required metadata. Existing checks must distinguish a confirmed incomplete profile from a failed profile request, and route the former into existing completion UI without requiring account creation again.

## What Changes

- Recover verified authenticated users with authoritative incomplete profiles through the existing profile-completion flow.
- Keep profile retrieval errors/loading distinct from confirmed missing metadata; make retry and persistence failure recoverable.
- Preserve account identity, unrelated app state, age eligibility safeguards, and guest/unverified behavior.
- Add deterministic regression coverage and localized user-visible copy only where needed.

## Capabilities

### New Capabilities
- `authenticated-profile-recovery`: Recovery of incomplete backend profile metadata for existing authenticated users.

### Modified Capabilities
- None. Existing `auth-password-reset` describes password reset and username editing, not authenticated profile recovery as a system behavior.

## Impact

Potential Flutter auth state/notifier, GoRouter redirect, profile completion presentation, preference/profile refresh, localization, and focused tests. No backend, infrastructure, production, dependency, CI, or authentication-provider changes. Rollback: revert this local candidate’s focused source, test, and spec changes; no persisted backend data is changed by the implementation itself.
