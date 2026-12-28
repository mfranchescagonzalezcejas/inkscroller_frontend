import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inkscroller_flutter/core/error/failures.dart';
import 'package:inkscroller_flutter/features/auth/domain/entities/app_user.dart';
import 'package:inkscroller_flutter/features/auth/domain/repositories/auth_repository.dart';
import 'package:inkscroller_flutter/features/auth/presentation/providers/auth_state.dart';
import 'package:inkscroller_flutter/features/profile/domain/entities/user_profile.dart';
import 'package:inkscroller_flutter/features/profile/domain/usecases/get_user_profile.dart';
import 'package:inkscroller_flutter/features/profile/domain/usecases/update_user_profile.dart';
import 'package:inkscroller_flutter/features/profile/presentation/providers/user_profile_notifier.dart';
import 'package:mocktail/mocktail.dart';

class _MockGetUserProfile extends Mock implements GetUserProfile {}

class _MockUpdateUserProfile extends Mock implements UpdateUserProfile {}

class _MockAuthRepository extends Mock implements AuthRepository {}

/// Shared test birth date used across profile-update scenarios.
final _kTestBirthDate = DateTime(2000);
const _kProfileUser = AppUser(
  uid: 'uid-123',
  email: 'test@example.com',
  isEmailVerified: true,
);

/// Unit tests for [UserProfileNotifier].
void main() {
  late GetUserProfile getUserProfile;
  late UpdateUserProfile mockUpdateUserProfile;
  late UserProfileNotifier notifier;

  setUp(() {
    getUserProfile = _MockGetUserProfile();
    mockUpdateUserProfile = _MockUpdateUserProfile();
    notifier = UserProfileNotifier(
      getUserProfile: getUserProfile,
      updateUserProfile: mockUpdateUserProfile,
    );
    notifier.syncFromAuthState(
      const AuthState(user: _kProfileUser, sessionGeneration: 1),
    );
  });

  final sampleProfile = UserProfile(
    firebaseUid: 'uid-123',
    email: 'test@example.com',
    displayName: 'Test User',
    createdAt: DateTime(2026),
  );

  // ── loadProfile ───────────────────────────────────────────────────────────

  test(
    'loadProfile sets loading true then stores profile on success',
    () async {
      when(
        () => getUserProfile(),
      ).thenAnswer((_) async => Right<Failure, UserProfile>(sampleProfile));

      await notifier.loadProfile();

      expect(notifier.state.isLoading, isFalse);
      expect(notifier.state.profile, sampleProfile);
      expect(notifier.state.error, isNull);
    },
  );

  test('loadProfile stores error message on failure', () async {
    when(
      () => getUserProfile(),
    ).thenAnswer((_) async => const Left(NetworkFailure(message: 'offline')));

    await notifier.loadProfile();

    expect(notifier.state.isLoading, isFalse);
    expect(notifier.state.profile, isNull);
    expect(notifier.state.error, 'offline');
  });

  test('loadProfile stores server error message on server failure', () async {
    when(() => getUserProfile()).thenAnswer(
      (_) async => const Left(ServerFailure(message: 'server error')),
    );

    await notifier.loadProfile();

    expect(notifier.state.isLoading, isFalse);
    expect(notifier.state.profile, isNull);
    expect(notifier.state.error, 'server error');
  });

  test('syncFromAuthState adopts persisted profile and refresh error', () {
    final authoritativeProfile = UserProfile(
      firebaseUid: 'uid-123',
      email: 'test@example.com',
      username: 'alice',
      birthDate: DateTime(2000),
      createdAt: DateTime(2026),
    );

    notifier.syncFromAuthState(
      AuthState(
        user: _kProfileUser,
        sessionGeneration: 1,
        authoritativeProfile: authoritativeProfile,
        profileRefreshError: 'offline',
      ),
    );

    expect(notifier.state.profile, authoritativeProfile);
    expect(notifier.state.error, 'offline');
    expect(notifier.state.isLoading, isFalse);
  });

  test(
    'ignores a stale profile read after an A to B to A session change',
    () async {
      final oldAProfile = Completer<Either<Failure, UserProfile>>();
      when(() => getUserProfile()).thenAnswer((_) => oldAProfile.future);

      final pendingRead = notifier.loadProfile();
      notifier.syncFromAuthState(
        const AuthState(
          user: AppUser(
            uid: 'uid-b',
            email: 'bob@example.com',
            isEmailVerified: true,
          ),
          sessionGeneration: 2,
        ),
      );
      final currentAProfile = UserProfile(
        firebaseUid: 'uid-123',
        email: 'test@example.com',
        username: 'alice-current',
        birthDate: DateTime(2000),
        createdAt: DateTime(2026),
      );
      notifier.syncFromAuthState(
        AuthState(
          user: const AppUser(
            uid: 'uid-123',
            email: 'test@example.com',
            isEmailVerified: true,
          ),
          sessionGeneration: 3,
          authoritativeProfile: currentAProfile,
        ),
      );

      oldAProfile.complete(
        Right<Failure, UserProfile>(
          UserProfile(
            firebaseUid: 'uid-123',
            email: 'test@example.com',
            username: 'alice-old',
            createdAt: DateTime(2024),
          ),
        ),
      );
      await pendingRead;

      expect(notifier.state.profile, currentAProfile);
      expect(notifier.state.profile?.username, 'alice-current');
    },
  );

  // ── clearError ────────────────────────────────────────────────────────────

  test(
    'clearError removes error from state without changing other fields',
    () async {
      when(
        () => getUserProfile(),
      ).thenAnswer((_) async => const Left(NetworkFailure(message: 'offline')));

      await notifier.loadProfile();
      expect(notifier.state.error, 'offline');

      notifier.clearError();

      expect(notifier.state.error, isNull);
      expect(notifier.state.profile, isNull);
    },
  );

  // ── updateProfile ───────────────────────────────────────────────────────

  group('updateProfile', () {
    test(
      'does not apply an old-session update or displayName sync after A-B-A',
      () async {
        final updateResponse = Completer<Either<Failure, UserProfile>>();
        final authRepository = _MockAuthRepository();
        when(
          () => mockUpdateUserProfile(
            username: any(named: 'username'),
            birthDate: any(named: 'birthDate'),
          ),
        ).thenAnswer((_) => updateResponse.future);
        when(
          () => authRepository.updateDisplayName(any()),
        ).thenAnswer((_) async => const Right<Failure, void>(null));

        final sessionNotifier =
            UserProfileNotifier(
              getUserProfile: getUserProfile,
              updateUserProfile: mockUpdateUserProfile,
              authRepository: authRepository,
            )..syncFromAuthState(
              const AuthState(user: _kProfileUser, sessionGeneration: 10),
            );
        final pendingUpdate = sessionNotifier.updateProfile(
          username: 'alice-old',
          birthDate: DateTime(2000),
        );
        final currentAProfile = UserProfile(
          firebaseUid: 'uid-123',
          email: 'test@example.com',
          username: 'alice-current',
          birthDate: DateTime(2000),
          createdAt: DateTime(2026),
        );
        sessionNotifier.syncFromAuthState(
          const AuthState(
            user: AppUser(
              uid: 'uid-b',
              email: 'bob@example.com',
              isEmailVerified: true,
            ),
            sessionGeneration: 11,
          ),
        );
        sessionNotifier.syncFromAuthState(
          AuthState(
            user: const AppUser(
              uid: 'uid-123',
              email: 'test@example.com',
              isEmailVerified: true,
            ),
            sessionGeneration: 12,
            authoritativeProfile: currentAProfile,
          ),
        );

        updateResponse.complete(
          Right<Failure, UserProfile>(
            UserProfile(
              firebaseUid: 'uid-123',
              email: 'test@example.com',
              username: 'alice-old',
              birthDate: DateTime(2000),
              createdAt: DateTime(2024),
            ),
          ),
        );
        await pendingUpdate;

        expect(sessionNotifier.state.profile, currentAProfile);
        verifyNever(() => authRepository.updateDisplayName(any()));
      },
    );

    test('stores updated profile on success', () async {
      when(
        () => mockUpdateUserProfile(
          username: any(named: 'username'),
          birthDate: any(named: 'birthDate'),
        ),
      ).thenAnswer(
        (_) async => Right<Failure, UserProfile>(
          UserProfile(
            firebaseUid: 'uid-123',
            email: 'test@example.com',
            username: 'newname',
            createdAt: DateTime(2026),
          ),
        ),
      );

      await notifier.updateProfile(
        username: 'newname',
        birthDate: _kTestBirthDate,
      );

      expect(notifier.state.isLoading, isFalse);
      expect(notifier.state.profile?.username, 'newname');
      expect(notifier.state.error, isNull);
    });

    test('stores error message on failure', () async {
      when(
        () => mockUpdateUserProfile(
          username: any(named: 'username'),
          birthDate: any(named: 'birthDate'),
        ),
      ).thenAnswer(
        (_) async => const Left(ServerFailure(message: 'username taken')),
      );

      await notifier.updateProfile(
        username: 'taken',
        birthDate: _kTestBirthDate,
      );

      expect(notifier.state.isLoading, isFalse);
      expect(notifier.state.error, 'username taken');
    });

    test('stores network error on failure', () async {
      when(
        () => mockUpdateUserProfile(
          username: any(named: 'username'),
          birthDate: any(named: 'birthDate'),
        ),
      ).thenAnswer((_) async => const Left(NetworkFailure(message: 'offline')));

      await notifier.updateProfile(
        username: 'newname',
        birthDate: _kTestBirthDate,
      );

      expect(notifier.state.isLoading, isFalse);
      expect(notifier.state.error, 'offline');
    });

    test('calls updateDisplayName after successful backend update', () async {
      final mockAuthRepo = _MockAuthRepository();
      when(
        () => mockUpdateUserProfile(
          username: any(named: 'username'),
          birthDate: any(named: 'birthDate'),
        ),
      ).thenAnswer(
        (_) async => Right<Failure, UserProfile>(
          UserProfile(
            firebaseUid: 'uid-123',
            email: 'test@example.com',
            username: 'alice2',
            createdAt: DateTime(2026),
          ),
        ),
      );
      when(
        () => mockAuthRepo.updateDisplayName(any()),
      ).thenAnswer((_) async => const Right<Failure, void>(null));

      final notifierWithAuth =
          UserProfileNotifier(
            getUserProfile: getUserProfile,
            updateUserProfile: mockUpdateUserProfile,
            authRepository: mockAuthRepo,
          )..syncFromAuthState(
            const AuthState(user: _kProfileUser, sessionGeneration: 1),
          );

      await notifierWithAuth.updateProfile(
        username: 'alice2',
        birthDate: _kTestBirthDate,
      );

      await Future<void>.delayed(Duration.zero);

      verify(() => mockAuthRepo.updateDisplayName('alice2')).called(1);
      expect(notifierWithAuth.state.profile?.username, 'alice2');
      expect(notifierWithAuth.state.isLoading, isFalse);
    });

    test(
      'profile state updates regardless of updateDisplayName failure',
      () async {
        final mockAuthRepo = _MockAuthRepository();
        when(
          () => mockUpdateUserProfile(
            username: any(named: 'username'),
            birthDate: any(named: 'birthDate'),
          ),
        ).thenAnswer(
          (_) async => Right<Failure, UserProfile>(
            UserProfile(
              firebaseUid: 'uid-123',
              email: 'test@example.com',
              username: 'alice2',
              createdAt: DateTime(2026),
            ),
          ),
        );
        when(() => mockAuthRepo.updateDisplayName(any())).thenAnswer(
          (_) async => const Left<Failure, void>(
            ServerFailure(message: 'firebase error'),
          ),
        );

        final notifierWithAuth =
            UserProfileNotifier(
              getUserProfile: getUserProfile,
              updateUserProfile: mockUpdateUserProfile,
              authRepository: mockAuthRepo,
            )..syncFromAuthState(
              const AuthState(user: _kProfileUser, sessionGeneration: 1),
            );

        await notifierWithAuth.updateProfile(
          username: 'alice2',
          birthDate: _kTestBirthDate,
        );

        await Future<void>.delayed(Duration.zero);

        // Profile state is updated even though updateDisplayName failed
        expect(notifierWithAuth.state.profile?.username, 'alice2');
        expect(notifierWithAuth.state.isLoading, isFalse);
        expect(notifierWithAuth.state.error, isNull);
      },
    );
  });
}
