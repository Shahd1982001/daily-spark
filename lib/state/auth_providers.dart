import 'package:firebase_auth/firebase_auth.dart';
import 'package:daily_spark/data/cloud/firebase_account_service.dart';
import 'package:daily_spark/l10n/strings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'settings_providers.dart';

/// LOGIC layer — local-first accounts (no backend yet).
///
/// One account per device, stored in SharedPreferences exactly like the habit
/// store; swap this for the cloud backend later and nothing above changes.
/// The display name lives in `profileInfoProvider` so every screen keeps
/// reading one identity source.

final firebaseAccountsEnabledProvider = Provider<bool>((ref) => false);
final firebaseAccountServiceProvider = Provider<FirebaseAccountService>(
  (ref) => FirebaseAccountService(),
);

enum AuthMode { none, guest, account }

class AuthState {
  const AuthState({this.mode = AuthMode.none, this.name, this.email, this.uid});

  final AuthMode mode;
  final String? name;
  final String? email;
  final String? uid;

  bool get signedIn => mode != AuthMode.none;
}

// ── validation ─────────────────────────────────────────────────────────────

final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String? validateName(String value) {
  final v = value.trim();
  if (v.isEmpty) return tr('Please enter your name');
  if (v.length < 2) return tr('Name is too short');
  return null;
}

String? validateEmail(String value) {
  final v = value.trim();
  if (v.isEmpty) return tr('Please enter your email');
  if (!_emailRe.hasMatch(v)) return tr('That email does not look right');
  return null;
}

String? validatePassword(String value) {
  if (value.isEmpty) return tr('Please enter your password');
  if (value.length < 6) return tr('Use at least 6 characters');
  return null;
}

// ── controller ─────────────────────────────────────────────────────────────

class AuthController extends Notifier<AuthState> {
  static const _kMode = 'ds_auth_mode';
  static const _kName = 'ds_auth_name';
  static const _kEmail = 'ds_auth_email';
  static const _kPass = 'ds_auth_pass';

  @override
  AuthState build() {
    if (ref.watch(firebaseAccountsEnabledProvider)) {
      final user = ref.read(firebaseAccountServiceProvider).currentUser;
      if (user != null && !user.isAnonymous)
        return AuthState(
          mode: AuthMode.account,
          uid: user.uid,
          name: user.displayName,
          email: user.email,
        );
      Future.microtask(_loadFirebaseGuest);
      return const AuthState();
    }
    Future.microtask(_load);
    return const AuthState();
  }

  Future<void> _loadFirebaseGuest() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kPass);
    if (state.mode == AuthMode.none && prefs.getString(_kMode) == 'guest')
      state = const AuthState(mode: AuthMode.guest);
  }

  String _firebaseError(FirebaseAuthException e) => switch (e.code) {
    'email-already-in-use' => tr('This email is already in use.'),
    'invalid-email' => tr('That email does not look right'),
    'weak-password' => tr('Use at least 6 characters'),
    'network-request-failed' => tr('Please check your internet connection.'),
    _ => tr('Could not sign in. Please check your details and try again.'),
  };
  Future<void> _acceptFirebaseUser(User? user, {String? name}) async {
    if (user == null) throw StateError('Firebase did not return a user');
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kPass);
    await prefs.setString(_kMode, 'firebase');
    state = AuthState(
      mode: AuthMode.account,
      uid: user.uid,
      name: name ?? user.displayName,
      email: user.email,
    );
    await ref
        .read(profileInfoProvider.notifier)
        .set(name: name ?? user.displayName);
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = switch (prefs.getString(_kMode)) {
      'guest' => const AuthState(mode: AuthMode.guest),
      'account' => AuthState(
        mode: AuthMode.account,
        name: prefs.getString(_kName),
        email: prefs.getString(_kEmail),
      ),
      _ => const AuthState(),
    };
  }

  /// Creates the local account. Returns an error message, or null on success.
  Future<String?> signUp({
    required String name,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final nameError = validateName(name);
    if (nameError != null) return nameError;
    final emailError = validateEmail(email);
    if (emailError != null) return emailError;
    final passError = validatePassword(password);
    if (passError != null) return passError;
    if (password != confirmPassword) return tr('The passwords do not match');

    if (ref.read(firebaseAccountsEnabledProvider)) {
      try {
        final service = ref.read(firebaseAccountServiceProvider);
        final credential = await service.signUp(
          email: email,
          password: password,
        );
        await _acceptFirebaseUser(credential.user, name: name.trim());
        try {
          await service.updateDisplayName(name.trim());
        } catch (_) {}
        return null;
      } on FirebaseAuthException catch (e) {
        return _firebaseError(e);
      } catch (_) {
        return tr('Could not create your account. Please try again.');
      }
    }

    final prefs = await SharedPreferences.getInstance();
    final cleanEmail = email.trim().toLowerCase();
    await prefs.setString(_kName, name.trim());
    await prefs.setString(_kEmail, cleanEmail);
    await prefs.setString(_kPass, password);
    await prefs.setString(_kMode, 'account');
    state = AuthState(
      mode: AuthMode.account,
      name: name.trim(),
      email: cleanEmail,
    );
    // The account name becomes the identity shown across the app.
    await ref.read(profileInfoProvider.notifier).set(name: name.trim());
    return null;
  }

  /// Signs in to the account stored on this device.
  /// Returns an error message, or null on success.
  Future<String?> signIn({
    required String email,
    required String password,
  }) async {
    if (ref.read(firebaseAccountsEnabledProvider)) {
      try {
        final credential = await ref
            .read(firebaseAccountServiceProvider)
            .signIn(email: email, password: password);
        await _acceptFirebaseUser(credential.user);
        return null;
      } on FirebaseAuthException catch (e) {
        return _firebaseError(e);
      } catch (_) {
        return tr('Could not sign in. Please try again.');
      }
    }
    final prefs = await SharedPreferences.getInstance();
    final cleanEmail = email.trim().toLowerCase();
    final storedEmail = prefs.getString(_kEmail);
    if (storedEmail == null)
      return tr('No account on this device yet — create one first');
    if (storedEmail != cleanEmail)
      return tr('That account is not on this device');
    if (prefs.getString(_kPass) != password) return tr('Incorrect password');

    final name = prefs.getString(_kName);
    await prefs.setString(_kMode, 'account');
    state = AuthState(mode: AuthMode.account, name: name, email: cleanEmail);
    final info = ref.read(profileInfoProvider);
    if (info.name == null || info.name!.isEmpty) {
      await ref
          .read(profileInfoProvider.notifier)
          .set(name: name, motto: info.motto);
    }
    return null;
  }

  Future<void> signInAsGuest() async {
    if (ref.read(firebaseAccountsEnabledProvider))
      await ref.read(firebaseAccountServiceProvider).signOut();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kMode, 'guest');
    state = const AuthState(mode: AuthMode.guest);
  }

  Future<void> signOut() async {
    if (ref.read(firebaseAccountsEnabledProvider))
      await ref.read(firebaseAccountServiceProvider).signOut();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kMode, 'none');
    state = const AuthState();
    // The name belongs to the account; a signed-out user has none.
    final info = ref.read(profileInfoProvider);
    if (info.name != null) {
      await ref.read(profileInfoProvider.notifier).set(motto: info.motto);
    }
  }
}

final authProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
