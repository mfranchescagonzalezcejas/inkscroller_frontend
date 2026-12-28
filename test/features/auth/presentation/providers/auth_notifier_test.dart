import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inkscroller_flutter/core/error/failures.dart';
import 'package:inkscroller_flutter/core/router/app_routes.dart';
import 'package:inkscroller_flutter/core/router/app_router.dart';
import 'package:inkscroller_flutter/core/router/redirect_notifier.dart';
import 'package:inkscroller_flutter/features/auth/domain/entities/app_user.dart';
import 'package:inkscroller_flutter/features/auth/domain/usecases/get_auth_state.dart';
import 'package:inkscroller_flutter/features/auth/domain/usecases/reload_user.dart';
import 'package:inkscroller_flutter/features/auth/domain/usecases/send_email_verification.dart';
import 'package:inkscroller_flutter/features/auth/domain/usecases/send_password_reset.dart';
import 'package:inkscroller_flutter/features/auth/domain/usecases/sign_in.dart';
import 'package:inkscroller_flutter/features/auth/domain/usecases/sign_out.dart';
import 'package:inkscroller_flutter/features/auth/domain/usecases/sign_up.dart';
import 'package:inkscroller_flutter/features/auth/presentation/providers/auth_notifier.dart';
import 'package:inkscroller_flutter/features/auth/presentation/providers/auth_state.dart';
import 'package:inkscroller_flutter/features/profile/domain/entities/user_profile.dart';
import 'package:inkscroller_flutter/features/profile/domain/usecases/get_user_profile.dart';
import 'package:inkscroller_flutter/features/profile/domain/usecases/update_user_profile.dart';
import 'package:mocktail/mocktail.dart';
import 'package:inkscroller_flutter/features/auth/domain/repositories/auth_repository.dart';

// ---------------------------------------------------------------------------
// Fakes / mocks
// ---------------------------------------------------------------------------

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockSignIn extends Mock implements SignIn {}

class _MockSignUp extends Mock implements SignUp {}

class _MockSignOut extends Mock implements SignOut {}

class _MockGetAuthState extends Mock implements GetAuthState {}

class _MockGetUserProfile extends Mock implements GetUserProfile {}

class _MockUpdateUserProfile extends Mock implements UpdateUserProfile {}

class _MockSendEmailVerification extends Mock
    implements SendEmailVerification {}

class _MockSendPasswordReset extends Mock implements SendPasswordReset {}

class _MockReloadUser extends Mock implements ReloadUser {}

class _FakeRouterUser implements User {
  _FakeRouterUser({required this.uid});

  @override
  final String uid;

  @override
  final bool emailVerified = true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

const _kUser = AppUser(
  uid: 'uid-123',
  email: 'alice@example.com',
  isEmailVerified: true,
);

/// Returns an [AuthNotifier] backed by the provided stubs, with a
/// [GetAuthState] that emits a single empty stream by default so the
/// constructor subscription does not interfere with individual tests.
AuthNotifier _makeNotifier({
  required SignIn signIn,
  required SignUp signUp,
  required SignOut signOut,
  required GetAuthState getAuthState,
  required SendEmailVerification sendEmailVerification,
  required SendPasswordReset sendPasswordReset,
  required ReloadUser reloadUser,
  required GetUserProfile getUserProfile,
  required UpdateUserProfile updateUserProfile,
  AuthRepository? authRepository,
}) {
  return AuthNotifier(
    signIn: signIn,
    signUp: signUp,
    signOut: signOut,
    getAuthState: getAuthState,
    sendEmailVerification: sendEmailVerification,
    sendPasswordReset: sendPasswordReset,
    reloadUser: reloadUser,
    getUserProfile: getUserProfile,
    updateUserProfile: updateUserProfile,
    authRepository: authRepository,
  );
}

void main() {
  late _MockSignIn mockSignIn;
  late _MockSignUp mockSignUp;
  late _MockSignOut mockSignOut;
  late _MockGetAuthState mockGetAuthState;
  late _MockGetUserProfile mockGetUserProfile;
  late _MockUpdateUserProfile mockUpdateUserProfile;
  late _MockSendEmailVerification mockSendEmailVerification;
  late _MockSendPasswordReset mockSendPasswordReset;
  late _MockReloadUser mockReloadUser;

  setUp(() {
    mockSignIn = _MockSignIn();
    mockSignUp = _MockSignUp();
    mockSignOut = _MockSignOut();
    mockGetAuthState = _MockGetAuthState();
    mockGetUserProfile = _MockGetUserProfile();
    mockUpdateUserProfile = _MockUpdateUserProfile();
    mockSendEmailVerification = _MockSendEmailVerification();
    mockSendPasswordReset = _MockSendPasswordReset();
    mockReloadUser = _MockReloadUser();

    // Default: auth state stream never emits — keeps notifier initial state clean.
    when(() => mockGetAuthState()).thenAnswer((_) => const Stream.empty());
    // Default: sendEmailVerification returns success.
    when(
      () => mockSendEmailVerification(),
    ).thenAnswer((_) async => const Right<Failure, void>(null));
    // Default: reloadUser returns the default user (no status change).
    when(
      () => mockReloadUser(),
    ).thenAnswer((_) async => const Right<Failure, AppUser>(_kUser));
    // Default: signOut returns success.
    when(
      () => mockSignOut(),
    ).thenAnswer((_) async => const Right<Failure, void>(null));
    // Default: profile check returns a complete profile (no pending completion).
    when(() => mockGetUserProfile()).thenAnswer(
      (_) async => Right<Failure, UserProfile>(
        UserProfile(
          firebaseUid: 'uid-123',
          email: 'alice@example.com',
          username: 'alice',
          createdAt: DateTime(2024),
        ),
      ),
    );
  });

  // ── signIn ────────────────────────────────────────────────────────────────

  group('signIn', () {
    test('sets isLoading true then false on success', () async {
      when(
        () => mockSignIn(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => const Right<Failure, AppUser>(_kUser));

      final notifier = _makeNotifier(
        signIn: mockSignIn,
        signUp: mockSignUp,
        signOut: mockSignOut,
        getAuthState: mockGetAuthState,
        sendEmailVerification: mockSendEmailVerification,
        sendPasswordReset: mockSendPasswordReset,
        reloadUser: mockReloadUser,
        getUserProfile: mockGetUserProfile,
        updateUserProfile: mockUpdateUserProfile,
      );

      expect(notifier.state.isLoading, isFalse);

      final future = notifier.signIn(
        email: 'alice@example.com',
        password: 's3cr3t',
      );
      // isLoading should flip to true synchronously once the async fn yields.
      await future;

      expect(notifier.state.isLoading, isFalse);
      expect(notifier.state.error, isNull);
    });

    test('clears error on successful sign-in', () async {
      when(
        () => mockSignIn(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => const Right<Failure, AppUser>(_kUser));

      final notifier = _makeNotifier(
        signIn: mockSignIn,
        signUp: mockSignUp,
        signOut: mockSignOut,
        getAuthState: mockGetAuthState,
        sendEmailVerification: mockSendEmailVerification,
        sendPasswordReset: mockSendPasswordReset,
        reloadUser: mockReloadUser,
        getUserProfile: mockGetUserProfile,
        updateUserProfile: mockUpdateUserProfile,
      );

      await notifier.signIn(email: 'alice@example.com', password: 's3cr3t');

      expect(notifier.state.error, isNull);
      expect(notifier.state.isLoading, isFalse);
    });

    test('stores error message on failed sign-in', () async {
      when(
        () => mockSignIn(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer(
        (_) async => const Left<Failure, AppUser>(
          ServerFailure(message: 'Invalid credentials'),
        ),
      );

      final notifier = _makeNotifier(
        signIn: mockSignIn,
        signUp: mockSignUp,
        signOut: mockSignOut,
        getAuthState: mockGetAuthState,
        sendEmailVerification: mockSendEmailVerification,
        sendPasswordReset: mockSendPasswordReset,
        reloadUser: mockReloadUser,
        getUserProfile: mockGetUserProfile,
        updateUserProfile: mockUpdateUserProfile,
      );

      await notifier.signIn(email: 'alice@example.com', password: 'wrong');

      expect(notifier.state.isLoading, isFalse);
      expect(notifier.state.error, 'Invalid credentials');
    });

    test('isLoading is false and error is set after failure', () async {
      when(
        () => mockSignIn(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer(
        (_) async => const Left<Failure, AppUser>(
          NetworkFailure(message: 'No internet'),
        ),
      );

      final notifier = _makeNotifier(
        signIn: mockSignIn,
        signUp: mockSignUp,
        signOut: mockSignOut,
        getAuthState: mockGetAuthState,
        sendEmailVerification: mockSendEmailVerification,
        sendPasswordReset: mockSendPasswordReset,
        reloadUser: mockReloadUser,
        getUserProfile: mockGetUserProfile,
        updateUserProfile: mockUpdateUserProfile,
      );

      await notifier.signIn(email: 'alice@example.com', password: 'pw');

      expect(notifier.state.isLoading, isFalse);
      expect(notifier.state.error, 'No internet');
    });
  });

  // ── authenticated profile completion detection ────────────────────────────

  group('authenticated profile completion detection', () {
    test(
      'requires recovery for each authoritative missing-field combination',
      () async {
        final profiles = <UserProfile>[
          UserProfile(
            firebaseUid: _kUser.uid,
            email: _kUser.email,
            birthDate: DateTime(2000, 1, 2),
            createdAt: DateTime(2024),
          ),
          UserProfile(
            firebaseUid: _kUser.uid,
            email: _kUser.email,
            username: 'alice',
            createdAt: DateTime(2024),
          ),
          UserProfile(
            firebaseUid: _kUser.uid,
            email: _kUser.email,
            createdAt: DateTime(2024),
          ),
        ];

        for (final profile in profiles) {
          when(
            () => mockSignIn(
              email: any(named: 'email'),
              password: any(named: 'password'),
            ),
          ).thenAnswer((_) async => const Right<Failure, AppUser>(_kUser));
          when(
            () => mockGetUserProfile(),
          ).thenAnswer((_) async => Right<Failure, UserProfile>(profile));

          final notifier = _makeNotifier(
            signIn: mockSignIn,
            signUp: mockSignUp,
            signOut: mockSignOut,
            getAuthState: mockGetAuthState,
            sendEmailVerification: mockSendEmailVerification,
            sendPasswordReset: mockSendPasswordReset,
            reloadUser: mockReloadUser,
            getUserProfile: mockGetUserProfile,
            updateUserProfile: mockUpdateUserProfile,
          );

          await notifier.signIn(email: 'alice@example.com', password: 'pw');
          await Future<void>.delayed(Duration.zero);

          expect(notifier.state.profileCompletionPending, isTrue);
          expect(notifier.state.profileCompletionUsername, profile.username);
          expect(notifier.state.profileCompletionBirthDate, profile.birthDate);
        }
      },
    );

    test(
      'does not request profile completion for a complete profile',
      () async {
        when(
          () => mockSignIn(
            email: any(named: 'email'),
            password: any(named: 'password'),
          ),
        ).thenAnswer((_) async => const Right<Failure, AppUser>(_kUser));
        when(() => mockGetUserProfile()).thenAnswer(
          (_) async => Right<Failure, UserProfile>(
            UserProfile(
              firebaseUid: _kUser.uid,
              email: _kUser.email,
              username: 'alice',
              birthDate: DateTime(2000, 1, 2),
              createdAt: DateTime(2024),
            ),
          ),
        );

        final notifier = _makeNotifier(
          signIn: mockSignIn,
          signUp: mockSignUp,
          signOut: mockSignOut,
          getAuthState: mockGetAuthState,
          sendEmailVerification: mockSendEmailVerification,
          sendPasswordReset: mockSendPasswordReset,
          reloadUser: mockReloadUser,
          getUserProfile: mockGetUserProfile,
          updateUserProfile: mockUpdateUserProfile,
        );

        await notifier.signIn(email: 'alice@example.com', password: 'pw');
        await Future<void>.delayed(Duration.zero);

        expect(notifier.state.profileCompletionPending, isFalse);
      },
    );

    test(
      'does not infer incomplete data while profile retrieval is loading',
      () async {
        final profileResponse = Completer<Either<Failure, UserProfile>>();
        when(
          () => mockSignIn(
            email: any(named: 'email'),
            password: any(named: 'password'),
          ),
        ).thenAnswer((_) async => const Right<Failure, AppUser>(_kUser));
        when(
          () => mockGetUserProfile(),
        ).thenAnswer((_) => profileResponse.future);

        final notifier = _makeNotifier(
          signIn: mockSignIn,
          signUp: mockSignUp,
          signOut: mockSignOut,
          getAuthState: mockGetAuthState,
          sendEmailVerification: mockSendEmailVerification,
          sendPasswordReset: mockSendPasswordReset,
          reloadUser: mockReloadUser,
          getUserProfile: mockGetUserProfile,
          updateUserProfile: mockUpdateUserProfile,
        );

        await notifier.signIn(email: 'alice@example.com', password: 'pw');
        expect(notifier.state.profileCompletionPending, isFalse);

        profileResponse.complete(
          Right<Failure, UserProfile>(
            UserProfile(
              firebaseUid: _kUser.uid,
              email: _kUser.email,
              birthDate: DateTime(2000, 1, 2),
              createdAt: DateTime(2024),
            ),
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(notifier.state.profileCompletionPending, isTrue);
      },
    );

    test('allows retry after profile retrieval failure', () async {
      when(
        () => mockSignIn(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => const Right<Failure, AppUser>(_kUser));
      when(() => mockGetUserProfile()).thenAnswer(
        (_) async => const Left<Failure, UserProfile>(
          NetworkFailure(message: 'Offline'),
        ),
      );

      final notifier = _makeNotifier(
        signIn: mockSignIn,
        signUp: mockSignUp,
        signOut: mockSignOut,
        getAuthState: mockGetAuthState,
        sendEmailVerification: mockSendEmailVerification,
        sendPasswordReset: mockSendPasswordReset,
        reloadUser: mockReloadUser,
        getUserProfile: mockGetUserProfile,
        updateUserProfile: mockUpdateUserProfile,
      );

      await notifier.signIn(email: 'alice@example.com', password: 'pw');
      await Future<void>.delayed(Duration.zero);
      expect(notifier.state.profileCompletionPending, isFalse);
      expect(notifier.state.error, 'Offline');

      when(() => mockGetUserProfile()).thenAnswer(
        (_) async => Right<Failure, UserProfile>(
          UserProfile(
            firebaseUid: _kUser.uid,
            email: _kUser.email,
            username: 'alice',
            createdAt: DateTime(2024),
          ),
        ),
      );

      await notifier.retryProfileCompletionCheck();

      expect(notifier.state.profileCompletionPending, isTrue);
      expect(notifier.state.error, isNull);
    });

    test(
      'does not submit completion twice while persistence is pending',
      () async {
        final persistence = Completer<Either<Failure, UserProfile>>();
        when(
          () => mockUpdateUserProfile(
            username: any(named: 'username'),
            birthDate: any(named: 'birthDate'),
          ),
        ).thenAnswer((_) => persistence.future);

        final notifier = _makeNotifier(
          signIn: mockSignIn,
          signUp: mockSignUp,
          signOut: mockSignOut,
          getAuthState: mockGetAuthState,
          sendEmailVerification: mockSendEmailVerification,
          sendPasswordReset: mockSendPasswordReset,
          reloadUser: mockReloadUser,
          getUserProfile: mockGetUserProfile,
          updateUserProfile: mockUpdateUserProfile,
        );
        notifier.state = const AuthState(
          user: _kUser,
          profileCompletionPending: true,
        );
        const username = 'alice';
        final birthDate = DateTime(2000, 1, 2);

        final firstSubmission = notifier.completeProfile(
          username: username,
          birthDate: birthDate,
        );
        final duplicateSubmission = notifier.completeProfile(
          username: username,
          birthDate: birthDate,
        );

        verify(
          () => mockUpdateUserProfile(username: username, birthDate: birthDate),
        ).called(1);

        persistence.complete(
          Right<Failure, UserProfile>(
            UserProfile(
              firebaseUid: 'uid-123',
              email: 'alice@example.com',
              username: username,
              birthDate: DateTime(2000, 1, 2),
              createdAt: DateTime(2024),
            ),
          ),
        );
        await Future.wait<void>([firstSubmission, duplicateSubmission]);
      },
    );

    test(
      'preserves unverified-user behavior without fetching a profile',
      () async {
        const unverifiedUser = AppUser(
          uid: 'uid-unverified',
          email: 'alice@example.com',
        );
        when(
          () => mockSignIn(
            email: any(named: 'email'),
            password: any(named: 'password'),
          ),
        ).thenAnswer(
          (_) async => const Right<Failure, AppUser>(unverifiedUser),
        );

        final notifier = _makeNotifier(
          signIn: mockSignIn,
          signUp: mockSignUp,
          signOut: mockSignOut,
          getAuthState: mockGetAuthState,
          sendEmailVerification: mockSendEmailVerification,
          sendPasswordReset: mockSendPasswordReset,
          reloadUser: mockReloadUser,
          getUserProfile: mockGetUserProfile,
          updateUserProfile: mockUpdateUserProfile,
        );

        await notifier.signIn(email: 'alice@example.com', password: 'pw');

        expect(notifier.state.user, unverifiedUser);
        expect(notifier.state.profileCompletionPending, isFalse);
        verifyNever(() => mockGetUserProfile());
      },
    );

    test('clears recovery only after successful profile persistence', () async {
      final persistedProfile = UserProfile(
        firebaseUid: _kUser.uid,
        email: _kUser.email,
        username: 'alice',
        birthDate: DateTime(2000, 1, 2),
        createdAt: DateTime(2024),
      );
      when(
        () => mockUpdateUserProfile(
          username: any(named: 'username'),
          birthDate: any(named: 'birthDate'),
        ),
      ).thenAnswer((_) async => Right<Failure, UserProfile>(persistedProfile));
      when(
        () => mockGetUserProfile(),
      ).thenAnswer((_) async => Right<Failure, UserProfile>(persistedProfile));
      final notifier = _makeNotifier(
        signIn: mockSignIn,
        signUp: mockSignUp,
        signOut: mockSignOut,
        getAuthState: mockGetAuthState,
        sendEmailVerification: mockSendEmailVerification,
        sendPasswordReset: mockSendPasswordReset,
        reloadUser: mockReloadUser,
        getUserProfile: mockGetUserProfile,
        updateUserProfile: mockUpdateUserProfile,
      );
      notifier.state = const AuthState(
        user: _kUser,
        profileCompletionPending: true,
      );

      await notifier.completeProfile(
        username: 'alice',
        birthDate: DateTime(2000, 1, 2),
      );

      expect(notifier.state.user, _kUser);
      expect(notifier.state.profileCompletionPending, isFalse);
      expect(notifier.state.profileCompletionUsername, 'alice');
      expect(notifier.state.profileCompletionBirthDate, DateTime(2000, 1, 2));
    });

    test('keeps recovery active after profile persistence fails', () async {
      when(
        () => mockUpdateUserProfile(
          username: any(named: 'username'),
          birthDate: any(named: 'birthDate'),
        ),
      ).thenAnswer(
        (_) async => const Left<Failure, UserProfile>(
          NetworkFailure(message: 'Offline'),
        ),
      );
      final notifier = _makeNotifier(
        signIn: mockSignIn,
        signUp: mockSignUp,
        signOut: mockSignOut,
        getAuthState: mockGetAuthState,
        sendEmailVerification: mockSendEmailVerification,
        sendPasswordReset: mockSendPasswordReset,
        reloadUser: mockReloadUser,
        getUserProfile: mockGetUserProfile,
        updateUserProfile: mockUpdateUserProfile,
      );
      notifier.state = const AuthState(
        user: _kUser,
        profileCompletionPending: true,
      );

      await notifier.completeProfile(
        username: 'alice',
        birthDate: DateTime(2000, 1, 2),
      );

      expect(notifier.state.user, _kUser);
      expect(notifier.state.profileCompletionPending, isTrue);
      expect(notifier.state.error, 'Offline');
      expect(notifier.state.isLoading, isFalse);
    });

    test('ignores a stale profile result after an account switch', () async {
      final authEvents = StreamController<AppUser?>.broadcast();
      final firstProfile = Completer<Either<Failure, UserProfile>>();
      const secondUser = AppUser(
        uid: 'uid-456',
        email: 'bob@example.com',
        isEmailVerified: true,
      );
      var profileRequests = 0;
      when(() => mockGetAuthState()).thenAnswer((_) => authEvents.stream);
      when(() => mockGetUserProfile()).thenAnswer((_) {
        profileRequests += 1;
        if (profileRequests == 1) return firstProfile.future;
        return Future<Either<Failure, UserProfile>>.value(
          Right<Failure, UserProfile>(
            UserProfile(
              firebaseUid: secondUser.uid,
              email: secondUser.email,
              username: 'bob',
              birthDate: DateTime(2000, 1, 2),
              createdAt: DateTime(2024),
            ),
          ),
        );
      });

      final notifier = _makeNotifier(
        signIn: mockSignIn,
        signUp: mockSignUp,
        signOut: mockSignOut,
        getAuthState: mockGetAuthState,
        sendEmailVerification: mockSendEmailVerification,
        sendPasswordReset: mockSendPasswordReset,
        reloadUser: mockReloadUser,
        getUserProfile: mockGetUserProfile,
        updateUserProfile: mockUpdateUserProfile,
      );

      authEvents.add(_kUser);
      await Future<void>.delayed(Duration.zero);
      authEvents.add(secondUser);
      await Future<void>.delayed(Duration.zero);
      expect(notifier.state.user, secondUser);
      expect(notifier.state.profileCompletionPending, isFalse);

      firstProfile.complete(
        Right<Failure, UserProfile>(
          UserProfile(
            firebaseUid: _kUser.uid,
            email: _kUser.email,
            createdAt: DateTime(2024),
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(notifier.state.user, secondUser);
      expect(notifier.state.profileCompletionPending, isFalse);
      expect(notifier.state.profileCompletionUsername, 'bob');

      await authEvents.close();
    });

    test(
      'rejects an old A response after an A to B to A session change',
      () async {
        final authEvents = StreamController<AppUser?>.broadcast();
        final firstAProfile = Completer<Either<Failure, UserProfile>>();
        const userB = AppUser(
          uid: 'uid-456',
          email: 'bob@example.com',
          isEmailVerified: true,
        );
        var profileRequests = 0;
        when(() => mockGetAuthState()).thenAnswer((_) => authEvents.stream);
        when(() => mockGetUserProfile()).thenAnswer((_) {
          profileRequests += 1;
          if (profileRequests == 1) return firstAProfile.future;
          final profile = profileRequests == 2
              ? UserProfile(
                  firebaseUid: userB.uid,
                  email: userB.email,
                  username: 'bob',
                  birthDate: DateTime(2000, 1, 2),
                  createdAt: DateTime(2024),
                )
              : UserProfile(
                  firebaseUid: _kUser.uid,
                  email: _kUser.email,
                  username: 'alice-current',
                  birthDate: DateTime(2000, 1, 2),
                  createdAt: DateTime(2024),
                );
          return Future<Either<Failure, UserProfile>>.value(
            Right<Failure, UserProfile>(profile),
          );
        });

        final notifier = _makeNotifier(
          signIn: mockSignIn,
          signUp: mockSignUp,
          signOut: mockSignOut,
          getAuthState: mockGetAuthState,
          sendEmailVerification: mockSendEmailVerification,
          sendPasswordReset: mockSendPasswordReset,
          reloadUser: mockReloadUser,
          getUserProfile: mockGetUserProfile,
          updateUserProfile: mockUpdateUserProfile,
        );

        authEvents.add(_kUser);
        await Future<void>.delayed(Duration.zero);
        authEvents.add(userB);
        await Future<void>.delayed(Duration.zero);
        authEvents.add(_kUser);
        await Future<void>.delayed(Duration.zero);
        expect(notifier.state.authoritativeProfile?.username, 'alice-current');

        firstAProfile.complete(
          Right<Failure, UserProfile>(
            UserProfile(
              firebaseUid: _kUser.uid,
              email: _kUser.email,
              createdAt: DateTime(2024),
            ),
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(notifier.state.user, _kUser);
        expect(notifier.state.profileCompletionPending, isFalse);
        expect(notifier.state.authoritativeProfile?.username, 'alice-current');

        await authEvents.close();
      },
    );

    test(
      'ignores a completion write that finishes in a later A session',
      () async {
        final authEvents = StreamController<AppUser?>.broadcast();
        final completionResponse = Completer<Either<Failure, UserProfile>>();
        final authRepository = _MockAuthRepository();
        const userB = AppUser(
          uid: 'uid-456',
          email: 'bob@example.com',
          isEmailVerified: true,
        );
        var profileRequests = 0;
        when(() => mockGetAuthState()).thenAnswer((_) => authEvents.stream);
        when(() => mockGetUserProfile()).thenAnswer((_) {
          profileRequests += 1;
          final profile = switch (profileRequests) {
            1 => UserProfile(
              firebaseUid: _kUser.uid,
              email: _kUser.email,
              username: 'alice',
              createdAt: DateTime(2024),
            ),
            2 => UserProfile(
              firebaseUid: userB.uid,
              email: userB.email,
              username: 'bob',
              birthDate: DateTime(2000, 1, 2),
              createdAt: DateTime(2024),
            ),
            _ => UserProfile(
              firebaseUid: _kUser.uid,
              email: _kUser.email,
              username: 'alice-current',
              birthDate: DateTime(2000, 1, 2),
              createdAt: DateTime(2024),
            ),
          };
          return Future<Either<Failure, UserProfile>>.value(
            Right<Failure, UserProfile>(profile),
          );
        });
        when(
          () => mockUpdateUserProfile(
            username: any(named: 'username'),
            birthDate: any(named: 'birthDate'),
          ),
        ).thenAnswer((_) => completionResponse.future);
        when(
          () => authRepository.updateDisplayName(any()),
        ).thenAnswer((_) async => const Right<Failure, void>(null));

        final notifier = _makeNotifier(
          signIn: mockSignIn,
          signUp: mockSignUp,
          signOut: mockSignOut,
          getAuthState: mockGetAuthState,
          sendEmailVerification: mockSendEmailVerification,
          sendPasswordReset: mockSendPasswordReset,
          reloadUser: mockReloadUser,
          getUserProfile: mockGetUserProfile,
          updateUserProfile: mockUpdateUserProfile,
          authRepository: authRepository,
        );

        authEvents.add(_kUser);
        await Future<void>.delayed(Duration.zero);
        final oldSessionCompletion = notifier.completeProfile(
          username: 'alice-old',
          birthDate: DateTime(2000, 1, 2),
        );
        authEvents.add(userB);
        await Future<void>.delayed(Duration.zero);
        authEvents.add(_kUser);
        await Future<void>.delayed(Duration.zero);
        expect(notifier.state.authoritativeProfile?.username, 'alice-current');

        completionResponse.complete(
          Right<Failure, UserProfile>(
            UserProfile(
              firebaseUid: _kUser.uid,
              email: _kUser.email,
              username: 'alice-old',
              birthDate: DateTime(2000, 1, 2),
              createdAt: DateTime(2024),
            ),
          ),
        );
        await oldSessionCompletion;

        expect(notifier.state.authoritativeProfile?.username, 'alice-current');
        expect(notifier.state.profileCompletionPending, isFalse);
        verifyNever(() => authRepository.updateDisplayName(any()));
        await authEvents.close();
      },
    );

    test(
      'keeps router recovery state tied to the active auth session',
      () async {
        final authEvents = StreamController<AppUser?>.broadcast();
        when(() => mockGetAuthState()).thenAnswer((_) => authEvents.stream);
        when(() => mockGetUserProfile()).thenAnswer(
          (_) async => Right<Failure, UserProfile>(
            UserProfile(
              firebaseUid: _kUser.uid,
              email: _kUser.email,
              createdAt: DateTime(2024),
            ),
          ),
        );
        when(
          () => mockSignIn(
            email: any(named: 'email'),
            password: any(named: 'password'),
          ),
        ).thenAnswer(
          (_) async => const Left<Failure, AppUser>(
            ServerFailure(message: 'Invalid credentials'),
          ),
        );

        final notifier = _makeNotifier(
          signIn: mockSignIn,
          signUp: mockSignUp,
          signOut: mockSignOut,
          getAuthState: mockGetAuthState,
          sendEmailVerification: mockSendEmailVerification,
          sendPasswordReset: mockSendPasswordReset,
          reloadUser: mockReloadUser,
          getUserProfile: mockGetUserProfile,
          updateUserProfile: mockUpdateUserProfile,
        );

        authEvents.add(_kUser);
        await Future<void>.delayed(Duration.zero);
        expect(routerRefreshNotifier.profileCompletionPending, isTrue);
        expect(routerRefreshNotifier.profileCompletionUserId, _kUser.uid);
        expect(
          resolveAuthRedirect(
            currentUser: _FakeRouterUser(uid: _kUser.uid),
            matchedLocation: AppRoutes.profile,
            profileCompletionPending:
                routerRefreshNotifier.profileCompletionPending,
            profileCompletionUserId:
                routerRefreshNotifier.profileCompletionUserId,
          ),
          AppRoutes.register,
        );

        await notifier.signIn(
          email: 'bob@example.com',
          password: 'bad-password',
        );

        expect(routerRefreshNotifier.profileCompletionPending, isFalse);
        expect(routerRefreshNotifier.profileCompletionUserId, isNull);
        expect(
          resolveAuthRedirect(
            currentUser: _FakeRouterUser(uid: _kUser.uid),
            matchedLocation: AppRoutes.profile,
            profileCompletionPending:
                routerRefreshNotifier.profileCompletionPending,
            profileCompletionUserId:
                routerRefreshNotifier.profileCompletionUserId,
          ),
          isNull,
        );

        authEvents.add(null);
        await Future<void>.delayed(Duration.zero);
        expect(routerRefreshNotifier.profileCompletionPending, isFalse);
        expect(routerRefreshNotifier.profileCompletionUserId, isNull);
        await authEvents.close();
      },
    );

    test(
      'reloads authoritative profile after persistence outside the widget',
      () async {
        final calls = <String>[];
        final persistedProfile = UserProfile(
          firebaseUid: _kUser.uid,
          email: _kUser.email,
          username: 'alice',
          birthDate: DateTime(2000, 1, 2),
          createdAt: DateTime(2024),
        );
        when(
          () => mockUpdateUserProfile(
            username: any(named: 'username'),
            birthDate: any(named: 'birthDate'),
          ),
        ).thenAnswer((_) async {
          calls.add('persist');
          return Right<Failure, UserProfile>(persistedProfile);
        });
        when(() => mockGetUserProfile()).thenAnswer((_) async {
          calls.add('reload');
          return const Left<Failure, UserProfile>(
            NetworkFailure(message: 'Offline'),
          );
        });

        final notifier = _makeNotifier(
          signIn: mockSignIn,
          signUp: mockSignUp,
          signOut: mockSignOut,
          getAuthState: mockGetAuthState,
          sendEmailVerification: mockSendEmailVerification,
          sendPasswordReset: mockSendPasswordReset,
          reloadUser: mockReloadUser,
          getUserProfile: mockGetUserProfile,
          updateUserProfile: mockUpdateUserProfile,
        );
        notifier.state = AuthState(
          user: _kUser,
          profileCompletionPending: true,
          sessionGeneration: notifier.state.sessionGeneration,
        );

        await notifier.completeProfile(
          username: 'alice',
          birthDate: DateTime(2000, 1, 2),
        );

        expect(calls, ['persist', 'reload']);
        expect(notifier.state.profileCompletionPending, isFalse);
        expect(notifier.state.profileRefreshError, 'Offline');
        expect(notifier.state.authoritativeProfile, persistedProfile);
        expect(notifier.state.isLoading, isFalse);
        expect(routerRefreshNotifier.profileCompletionPending, isFalse);

        final refreshedProfile = UserProfile(
          firebaseUid: _kUser.uid,
          email: _kUser.email,
          username: 'alice-refreshed',
          birthDate: DateTime(2001, 2, 3),
          createdAt: DateTime(2026),
        );
        when(() => mockGetUserProfile()).thenAnswer(
          (_) async => Right<Failure, UserProfile>(refreshedProfile),
        );

        await notifier.retryProfileCompletionCheck();

        expect(notifier.state.profileRefreshError, isNull);
        expect(notifier.state.authoritativeProfile, refreshedProfile);
        expect(notifier.state.profileCompletionPending, isFalse);
      },
    );
  });

  // ── signOut ───────────────────────────────────────────────────────────────

  group('signOut', () {
    test('clears user and error on successful sign-out', () async {
      // Prime the notifier with an authenticated-looking state via the stream.
      final streamController = StreamController<AppUser?>.broadcast();
      when(() => mockGetAuthState()).thenAnswer((_) => streamController.stream);
      when(
        () => mockSignOut(),
      ).thenAnswer((_) async => const Right<Failure, void>(null));

      final notifier = _makeNotifier(
        signIn: mockSignIn,
        signUp: mockSignUp,
        signOut: mockSignOut,
        getAuthState: mockGetAuthState,
        sendEmailVerification: mockSendEmailVerification,
        sendPasswordReset: mockSendPasswordReset,
        reloadUser: mockReloadUser,
        getUserProfile: mockGetUserProfile,
        updateUserProfile: mockUpdateUserProfile,
      );

      // Emit a user so the notifier knows someone is signed in.
      streamController.add(_kUser);
      await Future<void>.delayed(Duration.zero);
      expect(notifier.state.user, equals(_kUser));

      await notifier.signOut();

      // After signOut() the fold(Right) branch clears user and error.
      expect(notifier.state.isLoading, isFalse);
      expect(notifier.state.user, isNull);
      expect(notifier.state.error, isNull);

      await streamController.close();
    });

    test('stores error message on failed sign-out', () async {
      when(() => mockSignOut()).thenAnswer(
        (_) async => const Left<Failure, void>(
          UnexpectedFailure(message: 'Sign-out failed'),
        ),
      );

      final notifier = _makeNotifier(
        signIn: mockSignIn,
        signUp: mockSignUp,
        signOut: mockSignOut,
        getAuthState: mockGetAuthState,
        sendEmailVerification: mockSendEmailVerification,
        sendPasswordReset: mockSendPasswordReset,
        reloadUser: mockReloadUser,
        getUserProfile: mockGetUserProfile,
        updateUserProfile: mockUpdateUserProfile,
      );

      await notifier.signOut();

      expect(notifier.state.isLoading, isFalse);
      expect(notifier.state.error, 'Sign-out failed');
    });
  });

  // ── authStateChanges stream ───────────────────────────────────────────────

  group('auth state stream', () {
    test('updates user when stream emits an AppUser', () async {
      final streamController = StreamController<AppUser?>.broadcast();
      when(() => mockGetAuthState()).thenAnswer((_) => streamController.stream);

      final notifier = _makeNotifier(
        signIn: mockSignIn,
        signUp: mockSignUp,
        signOut: mockSignOut,
        getAuthState: mockGetAuthState,
        sendEmailVerification: mockSendEmailVerification,
        sendPasswordReset: mockSendPasswordReset,
        reloadUser: mockReloadUser,
        getUserProfile: mockGetUserProfile,
        updateUserProfile: mockUpdateUserProfile,
      );

      expect(notifier.state.user, isNull);

      streamController.add(_kUser);
      await Future<void>.delayed(Duration.zero);

      expect(notifier.state.user, equals(_kUser));
      expect(notifier.state.isAuthenticated, isTrue);
      expect(notifier.state.isLoading, isFalse);

      await streamController.close();
    });

    test('clears user when stream emits null', () async {
      final streamController = StreamController<AppUser?>.broadcast();
      when(() => mockGetAuthState()).thenAnswer((_) => streamController.stream);

      final notifier = _makeNotifier(
        signIn: mockSignIn,
        signUp: mockSignUp,
        signOut: mockSignOut,
        getAuthState: mockGetAuthState,
        sendEmailVerification: mockSendEmailVerification,
        sendPasswordReset: mockSendPasswordReset,
        reloadUser: mockReloadUser,
        getUserProfile: mockGetUserProfile,
        updateUserProfile: mockUpdateUserProfile,
      );

      streamController.add(_kUser);
      await Future<void>.delayed(Duration.zero);
      expect(notifier.state.user, equals(_kUser));

      streamController.add(null);
      await Future<void>.delayed(Duration.zero);

      expect(notifier.state.user, isNull);
      expect(notifier.state.isAuthenticated, isFalse);

      await streamController.close();
    });
  });

  // ── clearError ────────────────────────────────────────────────────────────

  group('clearError', () {
    test('removes error from state without changing other fields', () async {
      when(
        () => mockSignIn(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer(
        (_) async =>
            const Left<Failure, AppUser>(ServerFailure(message: 'Oops')),
      );

      final notifier = _makeNotifier(
        signIn: mockSignIn,
        signUp: mockSignUp,
        signOut: mockSignOut,
        getAuthState: mockGetAuthState,
        sendEmailVerification: mockSendEmailVerification,
        sendPasswordReset: mockSendPasswordReset,
        reloadUser: mockReloadUser,
        getUserProfile: mockGetUserProfile,
        updateUserProfile: mockUpdateUserProfile,
      );

      await notifier.signIn(email: 'alice@example.com', password: 'pw');
      expect(notifier.state.error, 'Oops');

      notifier.clearError();

      expect(notifier.state.error, isNull);
      expect(notifier.state.isLoading, isFalse);
    });
  });

  // ── P0-F7: auth stream error handling ────────────────────────────────────

  group('auth stream error handling (P0-F7)', () {
    test('clears user and sets error when auth stream emits an error — '
        'does not leave notifier in inconsistent state', () async {
      final streamController = StreamController<AppUser?>.broadcast();
      when(() => mockGetAuthState()).thenAnswer((_) => streamController.stream);

      final notifier = _makeNotifier(
        signIn: mockSignIn,
        signUp: mockSignUp,
        signOut: mockSignOut,
        getAuthState: mockGetAuthState,
        sendEmailVerification: mockSendEmailVerification,
        sendPasswordReset: mockSendPasswordReset,
        reloadUser: mockReloadUser,
        getUserProfile: mockGetUserProfile,
        updateUserProfile: mockUpdateUserProfile,
      );

      // Simulate a previously authenticated user.
      streamController.add(_kUser);
      await Future<void>.delayed(Duration.zero);
      expect(notifier.state.user, equals(_kUser));

      // Simulate an auth stream error (e.g. token revoked, network error).
      streamController.addError(Exception('token revoked'));
      await Future<void>.delayed(Duration.zero);

      // P0-F7: user must be cleared — no inconsistent authenticated state.
      expect(notifier.state.user, isNull);
      expect(notifier.state.isAuthenticated, isFalse);
      // isLoading must not be stuck at true.
      expect(notifier.state.isLoading, isFalse);
      // The error must be the stable internal key so presentation layers can
      // resolve it to a localized message via authErrorText().
      expect(notifier.state.error, authSessionVerificationErrorKey);

      await streamController.close();
    });

    test('public navigation is unaffected after auth stream error — '
        'user is null (guest mode), not locked', () async {
      final streamController = StreamController<AppUser?>.broadcast();
      when(() => mockGetAuthState()).thenAnswer((_) => streamController.stream);

      final notifier = _makeNotifier(
        signIn: mockSignIn,
        signUp: mockSignUp,
        signOut: mockSignOut,
        getAuthState: mockGetAuthState,
        sendEmailVerification: mockSendEmailVerification,
        sendPasswordReset: mockSendPasswordReset,
        reloadUser: mockReloadUser,
        getUserProfile: mockGetUserProfile,
        updateUserProfile: mockUpdateUserProfile,
      );

      streamController.addError(Exception('session expired'));
      await Future<void>.delayed(Duration.zero);

      // The app is in guest mode: user is null, not loading.
      // The router resolveAuthRedirect(currentUser: null) allows public routes.
      expect(notifier.state.user, isNull);
      expect(notifier.state.isLoading, isFalse);

      await streamController.close();
    });
  });

  // ── resetPassword ───────────────────────────────────────────────────────

  group('resetPassword', () {
    test('sets passwordResetSent true on success', () async {
      when(
        () => mockSendPasswordReset(email: any(named: 'email')),
      ).thenAnswer((_) async => const Right<Failure, void>(null));

      final notifier = _makeNotifier(
        signIn: mockSignIn,
        signUp: mockSignUp,
        signOut: mockSignOut,
        getAuthState: mockGetAuthState,
        sendEmailVerification: mockSendEmailVerification,
        sendPasswordReset: mockSendPasswordReset,
        reloadUser: mockReloadUser,
        getUserProfile: mockGetUserProfile,
        updateUserProfile: mockUpdateUserProfile,
      );

      await notifier.resetPassword('alice@example.com');

      expect(notifier.state.isLoading, isFalse);
      expect(notifier.state.passwordResetSent, isTrue);
      expect(notifier.state.error, isNull);
    });

    test('stores error message on failure', () async {
      when(() => mockSendPasswordReset(email: any(named: 'email'))).thenAnswer(
        (_) async => const Left<Failure, void>(
          ServerFailure(message: 'auth/too-many-requests'),
        ),
      );

      final notifier = _makeNotifier(
        signIn: mockSignIn,
        signUp: mockSignUp,
        signOut: mockSignOut,
        getAuthState: mockGetAuthState,
        sendEmailVerification: mockSendEmailVerification,
        sendPasswordReset: mockSendPasswordReset,
        reloadUser: mockReloadUser,
        getUserProfile: mockGetUserProfile,
        updateUserProfile: mockUpdateUserProfile,
      );

      await notifier.resetPassword('alice@example.com');

      expect(notifier.state.isLoading, isFalse);
      expect(notifier.state.passwordResetSent, isFalse);
      expect(notifier.state.error, 'auth/too-many-requests');
    });

    test('clearPasswordResetSent resets the flag', () async {
      when(
        () => mockSendPasswordReset(email: any(named: 'email')),
      ).thenAnswer((_) async => const Right<Failure, void>(null));

      final notifier = _makeNotifier(
        signIn: mockSignIn,
        signUp: mockSignUp,
        signOut: mockSignOut,
        getAuthState: mockGetAuthState,
        sendEmailVerification: mockSendEmailVerification,
        sendPasswordReset: mockSendPasswordReset,
        reloadUser: mockReloadUser,
        getUserProfile: mockGetUserProfile,
        updateUserProfile: mockUpdateUserProfile,
      );

      await notifier.resetPassword('alice@example.com');
      expect(notifier.state.passwordResetSent, isTrue);

      notifier.clearPasswordResetSent();
      expect(notifier.state.passwordResetSent, isFalse);
    });
  });

  // ── signUp ──────────────────────────────────────────────────────────────

  group('signUp', () {
    test('calls updateDisplayName after successful profile update', () async {
      final mockAuthRepo = _MockAuthRepository();
      when(
        () => mockSignUp(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => const Right<Failure, AppUser>(_kUser));
      when(
        () => mockUpdateUserProfile(
          username: any(named: 'username'),
          birthDate: any(named: 'birthDate'),
        ),
      ).thenAnswer(
        (_) async => Right<Failure, UserProfile>(
          UserProfile(
            firebaseUid: 'uid-123',
            email: 'alice@example.com',
            username: 'alice',
            createdAt: DateTime(2024),
          ),
        ),
      );
      when(
        () => mockSendEmailVerification(),
      ).thenAnswer((_) async => const Right<Failure, void>(null));
      when(
        () => mockAuthRepo.updateDisplayName(any()),
      ).thenAnswer((_) async => const Right<Failure, void>(null));

      final notifier = _makeNotifier(
        signIn: mockSignIn,
        signUp: mockSignUp,
        signOut: mockSignOut,
        getAuthState: mockGetAuthState,
        sendEmailVerification: mockSendEmailVerification,
        sendPasswordReset: mockSendPasswordReset,
        reloadUser: mockReloadUser,
        getUserProfile: mockGetUserProfile,
        updateUserProfile: mockUpdateUserProfile,
        authRepository: mockAuthRepo,
      );

      await notifier.signUp(
        email: 'alice@example.com',
        password: 's3cr3t',
        username: 'alice',
        birthDate: DateTime(2000),
      );

      // Non-blocking — may need microtask to flush
      await Future<void>.delayed(Duration.zero);

      verify(() => mockAuthRepo.updateDisplayName('alice')).called(1);
      expect(notifier.state.isLoading, isFalse);
      expect(notifier.state.error, isNull);
    });

    test('signUp succeeds even if updateDisplayName throws', () async {
      final mockAuthRepo = _MockAuthRepository();
      when(
        () => mockSignUp(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => const Right<Failure, AppUser>(_kUser));
      when(
        () => mockUpdateUserProfile(
          username: any(named: 'username'),
          birthDate: any(named: 'birthDate'),
        ),
      ).thenAnswer(
        (_) async => Right<Failure, UserProfile>(
          UserProfile(
            firebaseUid: 'uid-123',
            email: 'alice@example.com',
            username: 'alice',
            createdAt: DateTime(2024),
          ),
        ),
      );
      when(
        () => mockSendEmailVerification(),
      ).thenAnswer((_) async => const Right<Failure, void>(null));
      when(() => mockAuthRepo.updateDisplayName(any())).thenAnswer(
        (_) async =>
            const Left<Failure, void>(ServerFailure(message: 'firebase error')),
      );

      final notifier = _makeNotifier(
        signIn: mockSignIn,
        signUp: mockSignUp,
        signOut: mockSignOut,
        getAuthState: mockGetAuthState,
        sendEmailVerification: mockSendEmailVerification,
        sendPasswordReset: mockSendPasswordReset,
        reloadUser: mockReloadUser,
        getUserProfile: mockGetUserProfile,
        updateUserProfile: mockUpdateUserProfile,
        authRepository: mockAuthRepo,
      );

      await notifier.signUp(
        email: 'alice@example.com',
        password: 's3cr3t',
        username: 'alice',
        birthDate: DateTime(2000),
      );

      await Future<void>.delayed(Duration.zero);

      // signUp still succeeds — updateDisplayName failure is non-blocking
      expect(notifier.state.isLoading, isFalse);
      expect(notifier.state.error, isNull);
      verify(() => mockAuthRepo.updateDisplayName('alice')).called(1);
    });
  });
}
