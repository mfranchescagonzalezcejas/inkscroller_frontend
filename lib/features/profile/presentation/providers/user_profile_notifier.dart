import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failures.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../auth/presentation/providers/auth_state.dart';
import '../../domain/usecases/get_user_profile.dart';
import '../../domain/usecases/update_user_profile.dart';
import 'user_profile_state.dart';

/// StateNotifier handling user profile UI flow.
class UserProfileNotifier extends StateNotifier<UserProfileState> {
  final GetUserProfile getUserProfile;
  final UpdateUserProfile updateUserProfile;
  final AuthRepository? _authRepository;
  int _sessionGeneration = -1;
  int _requestGeneration = 0;
  String? _userId;
  bool _disposed = false;

  UserProfileNotifier({
    required this.getUserProfile,
    required this.updateUserProfile,
    AuthRepository? authRepository,
  }) : _authRepository = authRepository,
       super(const UserProfileState());

  /// Synchronizes profile state with an authoritative auth/session update.
  ///
  /// A new session invalidates prior requests even when its UID matches an
  /// earlier session (for example A → B → A).
  void syncFromAuthState(AuthState authState) {
    final userId = authState.user?.uid;
    final sessionChanged =
        authState.sessionGeneration != _sessionGeneration || userId != _userId;
    final profile = authState.authoritativeProfile;
    final matchingProfile = profile?.firebaseUid == userId ? profile : null;

    if (sessionChanged) {
      _sessionGeneration = authState.sessionGeneration;
      _userId = userId;
      _requestGeneration += 1;
      state = UserProfileState(
        profile: matchingProfile,
        error: authState.profileRefreshError,
      );
      return;
    }

    if (matchingProfile != null && !identical(matchingProfile, state.profile)) {
      _requestGeneration += 1;
      state = UserProfileState(
        profile: matchingProfile,
        error: authState.profileRefreshError,
      );
      return;
    }

    if (authState.profileRefreshError != state.error) {
      state = state.copyWith(
        isLoading: false,
        error: authState.profileRefreshError,
        clearError: authState.profileRefreshError == null,
      );
    }
  }

  Future<void> loadProfile() async {
    final requestGeneration = ++_requestGeneration;
    final sessionGeneration = _sessionGeneration;
    final userId = _userId;
    if (userId == null) return;
    state = state.copyWith(isLoading: true, clearError: true);

    final result = await getUserProfile();
    if (_disposed ||
        requestGeneration != _requestGeneration ||
        sessionGeneration != _sessionGeneration ||
        userId != _userId) {
      return;
    }

    result.fold(
      (failure) => state = state.copyWith(
        isLoading: false,
        error: _mapFailureToMessage(failure),
      ),
      (profile) => state = state.copyWith(
        isLoading: false,
        profile: profile,
        clearError: true,
      ),
    );
  }

  /// Updates the user's profile with the given [username] and [birthDate].
  Future<void> updateProfile({
    required String username,
    required DateTime birthDate,
  }) async {
    final requestGeneration = ++_requestGeneration;
    final sessionGeneration = _sessionGeneration;
    final userId = _userId;
    if (userId == null) return;
    state = state.copyWith(isLoading: true, clearError: true);

    final result = await updateUserProfile(
      username: username,
      birthDate: birthDate,
    );
    if (_disposed ||
        requestGeneration != _requestGeneration ||
        sessionGeneration != _sessionGeneration ||
        userId != _userId) {
      return;
    }

    result.fold(
      (failure) => state = state.copyWith(
        isLoading: false,
        error: _mapFailureToMessage(failure),
      ),
      (profile) {
        if (profile.firebaseUid != userId) return;
        state = state.copyWith(
          isLoading: false,
          profile: profile,
          clearError: true,
        );
        // Non-blocking Firebase Auth displayName sync — best-effort,
        // failure must not block the profile update flow.
        if (sessionGeneration == _sessionGeneration && userId == _userId) {
          unawaited(
            _authRepository?.updateDisplayName(username).catchError((Object e) {
              if (kDebugMode) {
                debugPrint('[PROFILE] updateDisplayName FAILED: $e');
              }
              return const Right<Failure, void>(null);
            }),
          );
        }
      },
    );
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  String _mapFailureToMessage(Failure failure) {
    return switch (failure) {
      ServerFailure(message: final message) ||
      NetworkFailure(message: final message) ||
      CacheFailure(message: final message) ||
      UnexpectedFailure(message: final message) ||
      ExternalChapterFailure(message: final message) ||
      EmptyChapterFailure(message: final message) => message,
    };
  }
}
