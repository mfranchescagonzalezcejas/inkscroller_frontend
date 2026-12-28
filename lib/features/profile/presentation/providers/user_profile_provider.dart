import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/injection.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/providers/auth_state.dart';
import 'user_profile_notifier.dart';
import 'user_profile_state.dart';

/// Riverpod bridge for the user profile module.
final userProfileProvider =
    StateNotifierProvider<UserProfileNotifier, UserProfileState>((ref) {
      final notifier = UserProfileNotifier(
        getUserProfile: sl(),
        updateUserProfile: sl(),
        authRepository: sl<AuthRepository>(),
      );
      notifier.syncFromAuthState(ref.read(authProvider));
      ref.listen<AuthState>(authProvider, (previous, next) {
        notifier.syncFromAuthState(next);
      });
      return notifier;
    });
