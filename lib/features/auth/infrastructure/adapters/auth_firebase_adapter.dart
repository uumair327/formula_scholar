import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart' as gsi;
import 'package:injectable/injectable.dart';
import '../../domain/domain.dart';
import '../../../../core/core.dart';

/// Firebase Authentication implementation of [AuthDataSourcePort].
///
/// Satisfies Golden Rule 4: API Layer Must Be Replaceable.
/// This is a **driven adapter** in hexagonal terminology.
///
/// To swap to Supabase or another provider, create a new adapter
/// implementing [AuthDataSourcePort] and update the DI registration
/// — **zero changes** to domain, use cases, or presentation.
@LazySingleton(as: AuthDataSourcePort)
class AuthFirebaseAdapter implements AuthDataSourcePort {
  AuthFirebaseAdapter(this._firebaseAuth, this._googleSignIn);
  final fb.FirebaseAuth _firebaseAuth;
  final gsi.GoogleSignIn _googleSignIn;

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      AppLogger.trace(
        'Firebase signIn attempt for: $email',
        tag: AppLogTags.authDataSource,
      );

      final credential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = credential.user;
      if (user == null) {
        throw const ServerException(message: 'Sign-in returned null user.');
      }

      AppLogger.info(
        'Firebase signIn succeeded: ${user.uid}',
        tag: AppLogTags.authDataSource,
      );

      return _mapFirebaseUser(user);
    } on fb.FirebaseAuthException catch (e) {
      AppLogger.error(
        'Firebase signIn error: ${e.code}',
        tag: AppLogTags.authDataSource,
        error: e,
      );
      throw ServerException(message: _mapFirebaseError(e.code));
    }
  }

  @override
  Future<AuthUser> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      AppLogger.trace(
        'Firebase signUp attempt for: $email',
        tag: AppLogTags.authDataSource,
      );

      final credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = credential.user;
      if (user == null) {
        throw const ServerException(message: 'Sign-up returned null user.');
      }

      // Update display name after account creation.
      await user.updateDisplayName(name);
      // Reload to pick up the display name change.
      await user.reload();

      final updatedUser = _firebaseAuth.currentUser!;

      AppLogger.info(
        'Firebase signUp succeeded: ${updatedUser.uid}',
        tag: AppLogTags.authDataSource,
      );

      return _mapFirebaseUser(updatedUser);
    } on fb.FirebaseAuthException catch (e) {
      AppLogger.error(
        'Firebase signUp error: ${e.code}',
        tag: AppLogTags.authDataSource,
        error: e,
      );
      throw ServerException(message: _mapFirebaseError(e.code));
    }
  }

  @override
  Future<AuthUser> signInWithGoogle() async {
    try {
      AppLogger.trace(
        'Google sign-in flow started',
        tag: AppLogTags.authDataSource,
      );

      fb.User? user;

      if (kIsWeb) {
        // On Web, use Firebase's native popup to bypass the strict GIS
        // requirement that forces renderButton usage in google_sign_in v7+.
        final provider = fb.GoogleAuthProvider();
        final userCredential = await _firebaseAuth.signInWithPopup(provider);
        user = userCredential.user;
      } else {
        if (!_googleSignIn.supportsAuthenticate()) {
          throw const ServerException(
            message: 'Google sign-in is unavailable on this device.',
          );
        }

        try {
          // Trigger the interactive native Google Sign-In flow.
          final googleAccount = await _googleSignIn.authenticate();

          // Obtain the auth details from the authenticated Google account.
          final googleAuth = googleAccount.authentication;

          // Create a Firebase credential from the Google ID token.
          final credential = fb.GoogleAuthProvider.credential(
            idToken: googleAuth.idToken,
          );

          // Sign in to Firebase with the Google credential.
          final userCredential = await _firebaseAuth.signInWithCredential(
            credential,
          );
          user = userCredential.user;
        } on gsi.GoogleSignInException catch (e) {
          final shouldUseFirebaseFallback =
              e.code ==
                  gsi.GoogleSignInExceptionCode.clientConfigurationError ||
              e.code == gsi.GoogleSignInExceptionCode.canceled;

          AppLogger.warning(
            'Native Google sign-in failed: code=${e.code}, fallback=$shouldUseFirebaseFallback',
            tag: AppLogTags.authDataSource,
          );

          if (!shouldUseFirebaseFallback) {
            rethrow;
          }

          // Play Store app-signing certificates can differ from upload/debug
          // certificates. Firebase's provider flow avoids Credential Manager
          // package/signing-key validation and keeps sign-in working in that
          // environment.
          final provider = fb.GoogleAuthProvider();
          provider.addScope('email');
          provider.addScope('profile');
          final userCredential = await _firebaseAuth.signInWithProvider(
            provider,
          );
          user = userCredential.user;
        }
      }

      if (user == null) {
        throw const ServerException(
          message: 'Google sign-in returned null user.',
        );
      }

      AppLogger.info(
        'Google sign-in succeeded: ${user.uid}',
        tag: AppLogTags.authDataSource,
      );

      return _mapFirebaseUser(user);
    } on ServerException {
      rethrow;
    } on fb.FirebaseAuthException catch (e) {
      AppLogger.error(
        'Firebase Google sign-in error: ${e.code}',
        tag: AppLogTags.authDataSource,
        error: e,
      );
      throw ServerException(message: _mapFirebaseError(e.code));
    } on gsi.GoogleSignInException catch (e) {
      if (e.code == gsi.GoogleSignInExceptionCode.canceled) {
        throw const ServerException(message: 'Google sign-in was cancelled.');
      }
      if (e.code == gsi.GoogleSignInExceptionCode.clientConfigurationError) {
        throw const ServerException(
          message:
              'Google sign-in configuration is incomplete. Please try again later.',
        );
      }
      AppLogger.error(
        'Google sign-in exception: ${e.code}',
        tag: AppLogTags.authDataSource,
        error: e,
      );
      throw const ServerException(
        message: 'Google sign-in failed. Please try again.',
      );
    } on Exception catch (e) {
      AppLogger.error(
        'Google sign-in unexpected error',
        tag: AppLogTags.authDataSource,
        error: e,
      );
      throw const ServerException(
        message: 'Google sign-in failed. Please try again.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    AppLogger.info('Firebase signOut', tag: AppLogTags.authDataSource);
    // Sign out from Google to allow account selection on next login.
    try {
      if (!kIsWeb) {
        await _googleSignIn.signOut();
      }
    } catch (_) {
      // Ignore Google sign-out failures
    }
    await _firebaseAuth.signOut();
  }

  @override
  Future<void> deleteAccount() async {
    AppLogger.info('Firebase deleteAccount', tag: AppLogTags.authDataSource);
    final user = _firebaseAuth.currentUser;
    if (user == null) {
      throw const ServerException(message: 'No authenticated user to delete.');
    }

    try {
      await user.delete();
      // GoogleSignIn sign out to clear native session context.
      if (!kIsWeb) {
        await _googleSignIn.disconnect();
      }
    } on fb.FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        throw const ServerException(
          message: 'Please re-authenticate to delete your account.',
        );
      }
      throw ServerException(message: _mapFirebaseError(e.code));
    } catch (e) {
      throw const ServerException(message: 'Failed to delete account.');
    }
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    try {
      AppLogger.trace(
        'Sending password reset email to: $email',
        tag: AppLogTags.authDataSource,
      );
      await _firebaseAuth.sendPasswordResetEmail(email: email);
      AppLogger.info(
        'Password reset email sent to: $email',
        tag: AppLogTags.authDataSource,
      );
    } on fb.FirebaseAuthException catch (e) {
      AppLogger.error(
        'Password reset error: ${e.code}',
        tag: AppLogTags.authDataSource,
        error: e,
      );
      throw ServerException(message: _mapFirebaseError(e.code));
    }
  }

  @override
  AuthUser? get currentUser {
    final user = _firebaseAuth.currentUser;
    return user != null ? _mapFirebaseUser(user) : null;
  }

  @override
  Stream<AuthUser?> authStateChanges() {
    return _firebaseAuth.authStateChanges().map(
      (user) => user != null ? _mapFirebaseUser(user) : null,
    );
  }

  // ── Private helpers ──────────────────────────────────────────────

  /// Maps a Firebase [User] to our domain [AuthUser] entity.
  AuthUser _mapFirebaseUser(fb.User user) {
    return AuthUser(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
      photoUrl: _upgradeGooglePhotoUrl(user.photoURL),
      emailVerified: user.emailVerified,
    );
  }

  /// Upgrades Google profile photo URLs from the default 96px thumbnail
  /// to a 400px version for crisp rendering on high-density displays.
  String? _upgradeGooglePhotoUrl(String? url) {
    if (url == null || url.isEmpty) return url;
    // Google user photos: replace =s96-c (or similar) with =s400-c
    final upgraded = url.replaceAll(RegExp(r'=s\d+-c'), '=s400-c');
    // If no size param was present, append one
    if (upgraded == url && url.contains('googleusercontent.com')) {
      return '$url=s400-c';
    }
    return upgraded;
  }

  /// Maps Firebase error codes to human-readable messages.
  String _mapFirebaseError(String code) {
    switch (code) {
      case 'user-not-found':
        return 'No account found with this email.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'invalid-credential':
        return 'Invalid credentials. Please try again.';
      case 'email-already-in-use':
        return 'An account with this email already exists.';
      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return 'Network error. Check your connection.';
      case 'cancelled':
      case 'canceled':
      case 'web-context-cancelled':
      case 'provider-canceled':
        return 'Google sign-in was cancelled.';
      default:
        return 'Authentication failed. Please try again.';
    }
  }
}
