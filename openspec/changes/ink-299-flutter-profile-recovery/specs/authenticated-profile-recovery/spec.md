# Spec Delta

## Purpose

Recover an existing authenticated user's incomplete backend profile through validated, explicit completion while preserving identity and unrelated application state.

## ADDED Requirements

### Requirement: Detect authoritative profile completeness
The client SHALL enter profile recovery only for a verified authenticated user whose successfully retrieved authoritative profile is missing a required username, birth date, or both.

#### Scenario: Complete authenticated profile
- **GIVEN** a verified authenticated user's profile retrieval succeeds with a non-empty username and valid birth date
- **WHEN** profile completeness is evaluated
- **THEN** the client SHALL treat the profile as complete and SHALL NOT route the user to profile recovery

#### Scenario: Missing username
- **GIVEN** a verified authenticated user's authoritative profile has a valid birth date and no usable username
- **WHEN** profile completeness is evaluated
- **THEN** the client SHALL route to profile completion without creating another account
- **AND** SHALL require a validated username before persistence

#### Scenario: Missing birth date
- **GIVEN** a verified authenticated user's authoritative profile has a username and no valid birth date
- **WHEN** profile completeness is evaluated
- **THEN** the client SHALL route to profile completion without creating another account
- **AND** SHALL require explicit validated birth-date input before persistence

#### Scenario: Both required fields are missing
- **GIVEN** a verified authenticated user's authoritative profile has no usable username or valid birth date
- **WHEN** profile completeness is evaluated
- **THEN** the client SHALL require validated user input for both fields before persistence

### Requirement: Keep profile retrieval state distinct from incomplete data
The client SHALL distinguish loading and failed profile retrieval from a successfully retrieved profile with missing fields.

#### Scenario: Profile is loading
- **GIVEN** an authenticated user's profile request is in progress
- **WHEN** the profile view is rendered
- **THEN** the client SHALL show a loading state and SHALL NOT infer that the profile is incomplete

#### Scenario: Network or server failure
- **GIVEN** an authenticated user's profile request fails due to network, offline, or server error
- **WHEN** the failure is handled
- **THEN** the client SHALL preserve the retrieval error as distinct from missing profile fields
- **AND** SHALL NOT clear authentication or fabricate profile data
- **AND** SHALL offer a recoverable retry path

#### Scenario: Retry after retrieval failure
- **GIVEN** an authenticated user's profile retrieval previously failed
- **WHEN** the user retries and the authoritative profile is successfully retrieved
- **THEN** the client SHALL evaluate completeness from that successful response

### Requirement: Persist explicit validated completion safely
The client SHALL persist only validated user-entered profile values and SHALL treat recovery as complete only after successful backend persistence.

#### Scenario: Persistence fails
- **GIVEN** the user submits valid missing profile data
- **WHEN** backend persistence fails
- **THEN** the client SHALL keep the user authenticated and in a recoverable completion state
- **AND** SHALL allow correction or retry without duplicate concurrent submission

#### Scenario: Completion succeeds
- **GIVEN** the user submits valid missing profile data
- **WHEN** backend persistence succeeds
- **THEN** the client SHALL refresh the authoritative profile and relevant preference state
- **AND** SHALL navigate out of recovery without changing Firebase identity, library, reading progress, or unrelated preferences

#### Scenario: Profile synchronization completes after recovery page disposal
- **GIVEN** profile persistence succeeds while the recovery route is being replaced or disposed
- **WHEN** the successful response is processed
- **THEN** authoritative profile and derived content-rating state SHALL synchronize independently of the recovery widget lifecycle
- **AND** no disposed widget reference or context SHALL be used

#### Scenario: Authoritative profile reload fails after persistence
- **GIVEN** profile persistence succeeds and a subsequent authoritative profile reload fails
- **WHEN** the reload failure is handled
- **THEN** the client SHALL retain the successfully persisted profile as complete
- **AND** SHALL expose a recoverable retry state without redirecting into registration again

#### Scenario: Duplicate submission
- **GIVEN** a profile completion submission is in progress
- **WHEN** the user attempts another submission
- **THEN** the client SHALL prevent a duplicate persistence request

### Requirement: Scope recovery to the current verified account
Profile recovery SHALL apply only to the current verified account and SHALL not redirect-loop or apply a stale result to another account.

#### Scenario: Guest and unverified users
- **GIVEN** the current session is a guest or an authenticated user whose email is unverified
- **WHEN** profile recovery is evaluated
- **THEN** existing guest and email-verification behavior SHALL be preserved
- **AND** profile completion SHALL NOT be triggered by an unverified profile lookup

#### Scenario: Logout, account switch, or stale response
- **GIVEN** a profile request started for one account
- **WHEN** that account logs out or another account becomes current before the response completes
- **THEN** the stale response SHALL NOT update the current account's profile or recovery state

#### Scenario: Same UID returns in a later session
- **GIVEN** an asynchronous profile operation started for account A
- **WHEN** the session changes A → B → A before the operation completes
- **THEN** the old A operation SHALL NOT update the later A session merely because the UID matches

#### Scenario: Failed sign-in clears stale recovery routing
- **GIVEN** the router has recovery state from an earlier authenticated session
- **WHEN** a new sign-in attempt fails
- **THEN** the stale recovery state SHALL NOT redirect the failed attempt into profile registration

#### Scenario: Firebase display-name synchronization is session-scoped
- **GIVEN** profile persistence starts for one authenticated session
- **WHEN** the session changes before its Firebase display-name synchronization completes
- **THEN** the result SHALL NOT mutate the profile or navigation state of a later session

#### Scenario: Recovery route stability
- **GIVEN** a verified user has an incomplete profile
- **WHEN** authentication and router state refresh during recovery
- **THEN** the client SHALL remain on the completion path until successful persistence and SHALL NOT enter a redirect loop

### Requirement: Preserve age eligibility restrictions
The client SHALL retain Safe content restrictions until authoritative birth-date eligibility is established and SHALL preserve the existing age thresholds.

#### Scenario: Unknown age, guest, or under 16
- **GIVEN** the session is a guest, age is unknown, or authoritative age is under 16
- **WHEN** effective content rating is resolved
- **THEN** the effective rating SHALL remain Safe

#### Scenario: Age 16–17
- **GIVEN** authoritative age is 16 or 17
- **WHEN** eligible content ratings are resolved
- **THEN** Suggestive MAY be eligible and All SHALL NOT be automatically selected

#### Scenario: Adult age
- **GIVEN** authoritative age is 18 or older
- **WHEN** eligible content ratings are resolved
- **THEN** All MAY be eligible but SHALL NOT be automatically selected

### Requirement: Localize recovery UI
All new user-visible profile recovery labels, validation messages, and failure feedback SHALL be available in English and Spanish.

#### Scenario: Localized profile recovery
- **GIVEN** the app locale is English or Spanish
- **WHEN** the user views or submits profile recovery
- **THEN** all new user-visible recovery strings SHALL use that locale
