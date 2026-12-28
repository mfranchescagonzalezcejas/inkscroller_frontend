import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:inkscroller_flutter/core/di/injection.dart';
import 'package:inkscroller_flutter/core/error/failures.dart';
import 'package:inkscroller_flutter/core/router/app_router.dart';
import 'package:inkscroller_flutter/core/router/app_routes.dart';
import 'package:inkscroller_flutter/core/router/redirect_notifier.dart';
import 'package:inkscroller_flutter/features/auth/domain/repositories/auth_repository.dart';
import 'package:inkscroller_flutter/l10n/app_localizations.dart';
import 'package:inkscroller_flutter/features/auth/domain/entities/app_user.dart';
import 'package:inkscroller_flutter/features/auth/domain/usecases/get_auth_state.dart';
import 'package:inkscroller_flutter/features/auth/domain/usecases/reload_user.dart';
import 'package:inkscroller_flutter/features/auth/domain/usecases/send_email_verification.dart';
import 'package:inkscroller_flutter/features/auth/domain/usecases/send_password_reset.dart';
import 'package:inkscroller_flutter/features/auth/domain/usecases/sign_in.dart';
import 'package:inkscroller_flutter/features/auth/domain/usecases/sign_out.dart';
import 'package:inkscroller_flutter/features/auth/domain/usecases/sign_up.dart';
import 'package:inkscroller_flutter/features/auth/presentation/pages/register_page.dart';
import 'package:inkscroller_flutter/features/auth/presentation/providers/auth_notifier.dart';
import 'package:inkscroller_flutter/features/auth/presentation/providers/auth_provider.dart';
import 'package:inkscroller_flutter/features/auth/presentation/providers/auth_state.dart';
import 'package:inkscroller_flutter/features/profile/domain/usecases/get_user_profile.dart';
import 'package:inkscroller_flutter/features/profile/domain/entities/user_profile.dart';
import 'package:inkscroller_flutter/features/profile/domain/usecases/update_user_profile.dart';
import 'package:inkscroller_flutter/features/profile/presentation/providers/user_profile_provider.dart';
import 'package:inkscroller_flutter/features/preferences/domain/entities/content_rating.dart';
import 'package:inkscroller_flutter/features/preferences/domain/entities/user_reading_preferences.dart';
import 'package:inkscroller_flutter/features/library/domain/entities/reader_mode.dart';
import 'package:inkscroller_flutter/features/preferences/domain/usecases/get_preferences.dart';
import 'package:inkscroller_flutter/features/preferences/domain/usecases/update_preferences.dart';
import 'package:inkscroller_flutter/features/preferences/presentation/providers/content_rating_resolution_provider.dart';
import 'package:inkscroller_flutter/features/preferences/presentation/providers/preferences_notifier.dart';
import 'package:inkscroller_flutter/features/preferences/presentation/providers/preferences_provider.dart';
import 'package:inkscroller_flutter/features/preferences/presentation/providers/preferences_state.dart';
import 'package:mocktail/mocktail.dart';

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

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockGetPreferences extends Mock implements GetPreferences {}

class _MockUpdatePreferences extends Mock implements UpdatePreferences {}

class _FakeRouterUser implements User {
  _FakeRouterUser({required this.uid});

  @override
  final String uid;

  @override
  final bool emailVerified = true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  tearDown(() async {
    await sl.reset();
  });

  testWidgets('prefills existing profile values during recovery', (
    tester,
  ) async {
    final getAuthState = _MockGetAuthState();
    when(() => getAuthState()).thenAnswer((_) => const Stream.empty());
    final authNotifier =
        AuthNotifier(
            signIn: _MockSignIn(),
            signUp: _MockSignUp(),
            signOut: _MockSignOut(),
            getAuthState: getAuthState,
            sendEmailVerification: _MockSendEmailVerification(),
            sendPasswordReset: _MockSendPasswordReset(),
            reloadUser: _MockReloadUser(),
            getUserProfile: _MockGetUserProfile(),
            updateUserProfile: _MockUpdateUserProfile(),
          )
          ..state = AuthState(
            user: const AppUser(
              uid: 'uid-123',
              email: 'alice@example.com',
              isEmailVerified: true,
            ),
            profileCompletionPending: true,
            profileCompletionUsername: 'alice',
            profileCompletionBirthDate: DateTime(2000, 1, 2),
          );
    final router = GoRouter(
      initialLocation: AppRoutes.register,
      routes: <RouteBase>[
        GoRoute(
          path: AppRoutes.register,
          builder: (context, state) => const RegisterPage(),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith((ref) => authNotifier)],
        child: MaterialApp.router(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();

    final usernameField = tester.widget<TextFormField>(
      find.descendant(
        of: find.byKey(const Key('registerUsernameField')),
        matching: find.byType(TextFormField),
      ),
    );
    final birthDateField = tester.widget<TextFormField>(
      find.descendant(
        of: find.byKey(const Key('registerBirthDateField')),
        matching: find.byType(TextFormField),
      ),
    );

    expect(usernameField.controller?.text, 'alice');
    expect(birthDateField.controller?.text, '2000-01-02');

    await tester.pumpWidget(const SizedBox.shrink());
    router.dispose();
  });

  testWidgets(
    'synchronizes persisted profile before recovery navigation and after disposal',
    (tester) async {
      final getAuthState = _MockGetAuthState();
      when(() => getAuthState()).thenAnswer((_) => const Stream.empty());
      final getProfile = _MockGetUserProfile();
      final updateProfile = _MockUpdateUserProfile();
      final authRepository = _MockAuthRepository();
      final reloadResponse = Completer<Either<Failure, UserProfile>>();
      final persistedProfile = UserProfile(
        firebaseUid: 'uid-123',
        email: 'alice@example.com',
        username: 'alice',
        birthDate: DateTime(2000, 1, 2),
        createdAt: DateTime(2026),
      );
      final refreshedProfile = UserProfile(
        firebaseUid: 'uid-123',
        email: 'alice@example.com',
        username: 'alice',
        birthDate: DateTime(2001, 2, 3),
        createdAt: DateTime(2026),
      );
      var updateCount = 0;
      when(
        () => updateProfile(
          username: any(named: 'username'),
          birthDate: any(named: 'birthDate'),
        ),
      ).thenAnswer((_) async {
        updateCount += 1;
        if (updateCount == 1) {
          return const Left<Failure, UserProfile>(
            NetworkFailure(message: 'Offline'),
          );
        }
        return Right<Failure, UserProfile>(persistedProfile);
      });
      when(() => getProfile()).thenAnswer((_) => reloadResponse.future);
      when(
        () => authRepository.updateDisplayName(any()),
      ).thenAnswer((_) async => const Right<Failure, void>(null));

      sl.registerSingleton<GetUserProfile>(getProfile);
      sl.registerSingleton<UpdateUserProfile>(updateProfile);
      sl.registerSingleton<AuthRepository>(authRepository);

      final authNotifier =
          AuthNotifier(
              signIn: _MockSignIn(),
              signUp: _MockSignUp(),
              signOut: _MockSignOut(),
              getAuthState: getAuthState,
              sendEmailVerification: _MockSendEmailVerification(),
              sendPasswordReset: _MockSendPasswordReset(),
              reloadUser: _MockReloadUser(),
              getUserProfile: getProfile,
              updateUserProfile: updateProfile,
              authRepository: authRepository,
            )
            ..state = AuthState(
              user: const AppUser(
                uid: 'uid-123',
                email: 'alice@example.com',
                isEmailVerified: true,
              ),
              profileCompletionPending: true,
              profileCompletionUsername: 'alice',
              profileCompletionBirthDate: DateTime(2000, 1, 2),
              authoritativeProfile: UserProfile(
                firebaseUid: 'uid-123',
                email: 'alice@example.com',
                username: 'alice',
                createdAt: DateTime(2024),
              ),
              sessionGeneration: 100,
            );
      triggerRouterRefresh(
        profileCompletionPending: true,
        profileCompletionUserId: 'uid-123',
        sessionGeneration: 100,
      );

      final savedPreferences = UserReadingPreferences(
        defaultReaderMode: ReaderMode.vertical,
        defaultLanguage: 'en',
        contentRatingFilter: ContentRating.safe,
        updatedAt: DateTime(2026),
      );
      final getPreferences = _MockGetPreferences();
      final updatePreferences = _MockUpdatePreferences();
      final preferencesNotifier = PreferencesNotifier(
        getPreferences: getPreferences,
        updatePreferences: updatePreferences,
      )..state = PreferencesState(preferences: savedPreferences);
      final container = ProviderContainer(
        overrides: [
          authProvider.overrideWith((ref) => authNotifier),
          preferencesProvider.overrideWith((ref) => preferencesNotifier),
        ],
      );
      container.read(userProfileProvider);

      final router = GoRouter(
        initialLocation: AppRoutes.register,
        refreshListenable: routerRefreshNotifier,
        redirect: (context, state) => resolveAuthRedirect(
          currentUser: _FakeRouterUser(uid: 'uid-123'),
          matchedLocation: state.matchedLocation,
          profileCompletionPending:
              routerRefreshNotifier.profileCompletionPending,
          profileCompletionUserId:
              routerRefreshNotifier.profileCompletionUserId,
        ),
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.register,
            builder: (context, state) => const RegisterPage(),
          ),
          GoRoute(
            path: AppRoutes.home,
            builder: (context, state) => const Scaffold(body: Text('Home')),
          ),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await tester.pump();

      final usernameFieldFinder = find.descendant(
        of: find.byKey(const Key('registerUsernameField')),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(usernameFieldFinder, 'invalid name');
      await tester.tap(find.byKey(const Key('createAccountButton')));
      await tester.pump();
      expect(updateCount, 0);

      await tester.enterText(usernameFieldFinder, 'alice');
      await tester.tap(find.byKey(const Key('createAccountButton')));
      await tester.pump();
      await tester.pump();
      expect(updateCount, 1);
      expect(find.byKey(const Key('registerUsernameField')), findsOneWidget);

      await tester.tap(find.byKey(const Key('createAccountButton')));
      await tester.pump();
      await tester.pump();
      expect(updateCount, 2);
      verify(() => getProfile()).called(1);
      expect(find.byKey(const Key('registerUsernameField')), findsOneWidget);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Text('Away')),
        ),
      );
      router.dispose();
      reloadResponse.complete(Right<Failure, UserProfile>(refreshedProfile));
      await tester.pump();
      await tester.pump();

      expect(container.read(userProfileProvider).profile, refreshedProfile);
      expect(
        identical(
          container.read(preferencesProvider).preferences,
          savedPreferences,
        ),
        isTrue,
      );
      expect(
        container.read(contentRatingResolutionProvider).effectiveRating,
        ContentRating.safe,
      );
      verifyNever(() => getPreferences());
      verifyNever(
        () => updatePreferences(
          defaultReaderMode: any(named: 'defaultReaderMode'),
          defaultLanguage: any(named: 'defaultLanguage'),
          contentRatingFilter: any(named: 'contentRatingFilter'),
          demographicFilter: any(named: 'demographicFilter'),
        ),
      );
      expect(routerRefreshNotifier.profileCompletionPending, isFalse);

      container.dispose();
    },
  );
}
