import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// [Listenable] that triggers GoRouter redirect re-evaluation.
///
/// Notifies on:
/// - Firebase auth state changes (sign-in/sign-out) via [authStateChanges]
/// - Explicit [triggerRouterRefresh] calls from the Dio interceptor after
///   a 403/email_not_verified response, so the router immediately sends
///   unverified users to the verification page.
final routerRefreshNotifier = _AuthRedirectNotifier();

class _AuthRedirectNotifier extends ChangeNotifier {
  bool _profileCompletionPending = false;
  String? _profileCompletionUserId;
  int _sessionGeneration = 0;
  String? _firebaseUserId;
  bool _isListeningToAuthState = false;

  _AuthRedirectNotifier() {
    _listenToAuthState();
  }

  void _listenToAuthState() {
    if (_isListeningToAuthState) return;
    try {
      _firebaseUserId = FirebaseAuth.instance.currentUser?.uid;
      FirebaseAuth.instance.authStateChanges().listen((user) {
        if (_firebaseUserId != user?.uid) {
          _firebaseUserId = user?.uid;
          _profileCompletionPending = false;
          _profileCompletionUserId = null;
        }
        notifyListeners();
      });
      _isListeningToAuthState = true;
    } on Object {
      // Unit tests can construct the router bridge before Firebase initializes.
      // Retry lazily when the router or auth notifier next accesses this bridge.
    }
  }

  bool get profileCompletionPending {
    _listenToAuthState();
    return _profileCompletionPending;
  }

  String? get profileCompletionUserId => _profileCompletionUserId;

  /// Public trigger so [triggerRouterRefresh] can call notifyListeners
  /// without violating [ChangeNotifier]'s protected-member convention.
  void requestRefresh({
    bool? profileCompletionPending,
    String? profileCompletionUserId,
    int? sessionGeneration,
  }) {
    _listenToAuthState();
    if (sessionGeneration != null) {
      if (sessionGeneration < _sessionGeneration) return;
      if (sessionGeneration > _sessionGeneration) {
        _sessionGeneration = sessionGeneration;
        _profileCompletionPending = false;
        _profileCompletionUserId = null;
      }
    }
    if (profileCompletionPending != null) {
      _profileCompletionPending =
          profileCompletionPending && profileCompletionUserId != null;
      _profileCompletionUserId = _profileCompletionPending
          ? profileCompletionUserId
          : null;
    }
    notifyListeners();
  }
}

/// Called by [AuthNotifier.setEmailVerificationRequired] after the Dio
/// interceptor catches a 403/email_not_verified response.
void triggerRouterRefresh({
  bool? profileCompletionPending,
  String? profileCompletionUserId,
  int? sessionGeneration,
}) => routerRefreshNotifier.requestRefresh(
  profileCompletionPending: profileCompletionPending,
  profileCompletionUserId: profileCompletionUserId,
  sessionGeneration: sessionGeneration,
);
