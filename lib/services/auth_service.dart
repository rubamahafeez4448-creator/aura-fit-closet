import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/login_history_entry.dart';
import '../models/user_account.dart';
import '../utils/input_validators.dart';
import 'database_helper.dart';
import 'local_storage_service.dart';
import 'supabase_service.dart';
import 'supabase_storage_service.dart';
import 'sync_service.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();

  factory AuthService() => _instance;

  AuthService._internal();

  @visibleForTesting
  static bool localAuthenticationEnabledForTests = false;

  static const _sessionUserIdKey = 'session_user_id';
  static const _loggedInKey = 'isLoggedIn';
  static const _legacyNameKey = 'userName';
  static const _legacyEmailKey = 'userEmail';

  final DatabaseHelper _db = DatabaseHelper();

  String _salt() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes);
  }

  String _hash(String password, String salt) {
    return sha256.convert(utf8.encode('$salt::$password')).toString();
  }

  // CURRENT USER
  Future<UserAccount?> currentUser() async {
    await SupabaseService.initialize();

    final client = SupabaseService.client;

    if (client != null) {
      final user = client.auth.currentUser;
      return user == null ? null : _accountFromSupabase(user);
    }

    if (!localAuthenticationEnabledForTests) return null;

    final prefs = await SharedPreferences.getInstance();

    if (!(prefs.getBool(_loggedInKey) ?? false)) return null;

    final id = prefs.getString(_sessionUserIdKey);

    if (id == null || id.isEmpty) return null;

    final account = await _db.getUserById(id);

    if (account == null ||
        account.passwordHash.isEmpty ||
        account.salt.isEmpty) {
      await prefs.setBool(_loggedInKey, false);
      await prefs.remove(_sessionUserIdKey);
      return null;
    }

    return account;
  }

  Future<String?> currentUserId() async {
    final user = await currentUser();
    return user?.id;
  }

  // SIGN UP
  Future<AuthResult> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final name = fullName.trim();
    final mail = email.trim().toLowerCase();

    final nameError = InputValidators.name(name);
    if (nameError != null) return AuthResult.fail(nameError);

    final emailError = InputValidators.email(mail);
    if (emailError != null) return AuthResult.fail(emailError);

    final passwordError = InputValidators.password(password);
    if (passwordError != null) return AuthResult.fail(passwordError);

    await SupabaseService.initialize();

    final client = SupabaseService.client;

    if (client != null) {
      try {
        final response = await client.auth.signUp(
          email: mail,
          password: password,
          data: {'full_name': name},
        );

        final user = response.user;

        if (user == null) {
          return AuthResult.fail(
            'Supabase did not return the new account.',
          );
        }

        if (user.identities != null && user.identities!.isEmpty) {
          return AuthResult.fail(
            'This email is already registered. Please log in.',
          );
        }

        if (response.session == null) {
          final loginResponse = await client.auth.signInWithPassword(
            email: mail,
            password: password,
          );

          if (loginResponse.session == null || loginResponse.user == null) {
            return AuthResult.fail(
              'Account created, but email confirmation is still required. '
              'A Supabase administrator must disable Confirm email in '
              'Authentication > Providers > Email, then confirm existing '
              'users or ask them to sign in again.',
            );
          }
        }

        final account = _accountFromSupabase(user);
        final warning = await _completeAuthenticatedSession(account);

        return AuthResult.ok(
          account,
          'Account created successfully.',
          warning: warning,
        );
      } catch (e) {
        return AuthResult.fail(
          'Could not create account: ${_authErrorMessage(e)}',
        );
      }
    }

    if (!localAuthenticationEnabledForTests) {
      return AuthResult.fail(SupabaseService.configurationMessage);
    }

    try {
      final existing = await _db.getUserByEmail(mail);

      if (existing != null &&
          existing.passwordHash.isNotEmpty &&
          existing.salt.isNotEmpty) {
        return AuthResult.fail(
          'This email is already registered. Please log in.',
        );
      }

      final salt = _salt();

      final account = UserAccount(
        id: existing?.id ?? const Uuid().v4(),
        fullName: name,
        email: mail,
        passwordHash: _hash(password, salt),
        salt: salt,
        createdAt: existing?.createdAt,
      );

      if (existing == null) {
        await _db.insertUser(account);
      } else {
        await _db.updateUser(account);
      }

      await _startSession(account);
      await LocalStorageService().ensureUserDefaults(account);

      return AuthResult.ok(account, 'Account created successfully.');
    } catch (e) {
      return AuthResult.fail('Could not create account: $e');
    }
  }

  // LOGIN
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final mail = email.trim().toLowerCase();

    final emailError = InputValidators.email(mail);
    if (emailError != null) return AuthResult.fail(emailError);

    if (password.isEmpty) {
      return AuthResult.fail('Please enter your password.');
    }

    await SupabaseService.initialize();

    final client = SupabaseService.client;

    if (client != null) {
      try {
        final response = await client.auth.signInWithPassword(
          email: mail,
          password: password,
        );

        final user = response.user;

        if (user == null) {
          return AuthResult.fail(
            'Supabase did not return the signed-in user.',
          );
        }

        final account = _accountFromSupabase(user);
        final setupWarning = await _completeAuthenticatedSession(account);
        final historyWarning = await _recordLoginSafely(account.id);

        return AuthResult.ok(
          account,
          'Welcome back.',
          warning: _combineWarnings([setupWarning, historyWarning]),
        );
      } catch (e) {
        return AuthResult.fail(
          'Could not log in: ${_authErrorMessage(e)}',
        );
      }
    }

    if (!localAuthenticationEnabledForTests) {
      return AuthResult.fail(SupabaseService.configurationMessage);
    }

    try {
      final match = await _db.getUserByEmail(mail);

      if (match == null) {
        return AuthResult.fail(
          'Incorrect email or password. Please try again.',
        );
      }

      final hashed = _hash(password, match.salt);

      if (hashed != match.passwordHash) {
        return AuthResult.fail(
          'Incorrect email or password. Please try again.',
        );
      }

      await _startSession(match);
      await LocalStorageService().ensureUserDefaults(match);

      final warning = await _recordLoginSafely(match.id);

      return AuthResult.ok(
        match,
        'Welcome back.',
        warning: warning,
      );
    } catch (e) {
      return AuthResult.fail('Could not log in: $e');
    }
  }

  // UPDATE PASSWORD
  Future<AuthResult> updatePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    if (oldPassword.isEmpty) {
      return AuthResult.fail('Enter your current password.');
    }

    final passwordError = InputValidators.password(newPassword);
    if (passwordError != null) return AuthResult.fail(passwordError);

    if (oldPassword == newPassword) {
      return AuthResult.fail(
        'Choose a new password different from the current one.',
      );
    }

    await SupabaseService.initialize();

    final client = SupabaseService.client;

    if (client != null) {
      final remoteUser = client.auth.currentUser;
      final email = remoteUser?.email;

      if (remoteUser == null || email == null || email.isEmpty) {
        return AuthResult.fail(
          'Log in again before changing your password.',
        );
      }

      try {
        await client.auth.signInWithPassword(
          email: email,
          password: oldPassword,
        );

        await client.auth.updateUser(
          UserAttributes(password: newPassword),
        );

        final updatedUser = client.auth.currentUser;

        if (updatedUser == null) {
          return AuthResult.fail(
            'Password changed, but the account session could not be refreshed. Log in again.',
          );
        }

        return AuthResult.ok(
          _accountFromSupabase(updatedUser),
          'Password updated successfully.',
        );
      } catch (error) {
        if (_isInvalidCredentials(error)) {
          return AuthResult.fail(
            'Your current password is incorrect.',
          );
        }

        return AuthResult.fail(
          'Could not update password: ${_authErrorMessage(error)}',
        );
      }
    }

    if (!localAuthenticationEnabledForTests) {
      return AuthResult.fail(SupabaseService.configurationMessage);
    }

    try {
      final current = await currentUser();

      if (current == null) {
        return AuthResult.fail(
          'Log in again before changing your password.',
        );
      }

      final stored = await _db.getUserById(current.id);

      if (stored == null ||
          _hash(oldPassword, stored.salt) != stored.passwordHash) {
        return AuthResult.fail('Your current password is incorrect.');
      }

      final salt = _salt();

      await _db.updateUser(
        UserAccount(
          id: stored.id,
          fullName: stored.fullName,
          email: stored.email,
          passwordHash: _hash(newPassword, salt),
          salt: salt,
          createdAt: stored.createdAt,
        ),
      );

      return AuthResult.ok(
        stored,
        'Password updated successfully.',
      );
    } catch (error) {
      return AuthResult.fail('Could not update password: $error');
    }
  }

  // PASSWORD RESET
  Future<AuthResult> sendPasswordResetEmail(String email) async {
    final mail = email.trim().toLowerCase();
    final emailError = InputValidators.email(mail);
    if (emailError != null) return AuthResult.fail(emailError);

    await SupabaseService.initialize();
    final client = SupabaseService.client;
    if (client == null) {
      return AuthResult.fail(SupabaseService.configurationMessage);
    }

    try {
      await client.auth.resetPasswordForEmail(mail);
      return AuthResult.ok(
        null,
        'Password reset instructions have been sent to $mail.',
      );
    } catch (error) {
      return AuthResult.fail(
        'Could not send reset email: ${_authErrorMessage(error)}',
      );
    }
  }

  // LOGIN HISTORY
  Future<List<LoginHistoryEntry>> getLoginHistory() async {
    final user = await currentUser();

    if (user == null) return [];

    final client = SupabaseService.client;

    if (client?.auth.currentUser != null) {
      try {
        final rows = await client!
            .from('login_history')
            .select('id,user_id,logged_in_at')
            .eq('user_id', user.id)
            .order('logged_in_at', ascending: false)
            .limit(100);

        return rows
            .map(
              (row) => LoginHistoryEntry(
                id: row['id'].toString(),
                userId: row['user_id'].toString(),
                loggedInAt: DateTime.parse(
                  row['logged_in_at'].toString(),
                ),
              ),
            )
            .toList();
      } catch (_) {
        // Fall back to local SQLite login history when offline or before schema setup.
      }
    }

    return _db.getLoginHistory(user.id);
  }

  // LOGOUT
  Future<void> logout() async {
    final client = SupabaseService.client;

    if (client != null) {
      await client.auth.signOut();
    }

    SupabaseStorageService().clearCache();

    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool(_loggedInKey, false);
    await prefs.remove(_sessionUserIdKey);
    await prefs.remove(_legacyNameKey);
    await prefs.remove(_legacyEmailKey);
  }

  Future<void> _startSession(UserAccount account) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool(_loggedInKey, true);
    await prefs.setString(_sessionUserIdKey, account.id);
    await prefs.setString(_legacyNameKey, account.fullName);
    await prefs.setString(_legacyEmailKey, account.email);
  }

  Future<String?> _completeAuthenticatedSession(UserAccount account) async {
    await _startSession(account);

    try {
      await _cacheRemoteAccount(account);
      await SyncService().syncAll(userId: account.id);
      await LocalStorageService().ensureUserDefaults(account);
      return null;
    } catch (error) {
      return 'Signed in, but local profile setup could not be completed: '
          '$error';
    }
  }

  String? _combineWarnings(List<String?> warnings) {
    final messages = warnings.whereType<String>().toList();
    return messages.isEmpty ? null : messages.join('\n');
  }

  UserAccount _accountFromSupabase(User user) {
    final metadata = user.userMetadata ?? const <String, dynamic>{};

    return UserAccount(
      id: user.id,
      fullName: metadata['full_name'] as String? ?? '',
      email: user.email ?? '',
      passwordHash: '',
      salt: '',
      createdAt: DateTime.tryParse(user.createdAt),
    );
  }

  Future<void> _cacheRemoteAccount(UserAccount account) async {
    await _db.cacheSupabaseUser(account);
  }

  Future<String?> _recordLoginSafely(String userId) async {
    try {
      await _db.insertLoginHistory(userId);
    } catch (_) {}
    try {
      final client = SupabaseService.client;

      if (client?.auth.currentUser != null) {
        await client!.from('login_history').insert({
          'user_id': userId,
        });
      }

      return null;
    } catch (error) {
      return null;
    }
  }

  String _authErrorMessage(Object error) {
    final message = error is AuthException ? error.message : error.toString();

    final lower = message.toLowerCase();

    if (lower.contains('404') ||
        lower.contains('not found') ||
        lower.contains('empty response')) {
      return 'Supabase returned HTTP 404. Verify your project base URL and project status in Supabase Dashboard.';
    }

    if (lower.contains('already registered') ||
        lower.contains('already exists') ||
        lower.contains('user_already_exists')) {
      return 'This email is already registered. Please log in.';
    }

    if (lower.contains('email rate limit') ||
        lower.contains('over_email_send_rate_limit')) {
      return 'Supabase is temporarily limiting email delivery. Please wait before requesting another email.';
    }

    if (lower.contains('email not confirmed') ||
        lower.contains('email_not_confirmed')) {
      return 'Email confirmation is enabled in Supabase. An administrator '
          'must disable Confirm email in Authentication > Providers > Email. '
          'Existing unconfirmed accounts must be confirmed in the '
          'Supabase Dashboard.';
    }

    if (lower.contains('invalid login credentials') ||
        lower.contains('invalid credentials')) {
      return 'Email or password is incorrect. If you have not registered yet, sign up first. Passwords are case-sensitive.';
    }

    return message;
  }

  bool _isInvalidCredentials(Object error) {
    final message = (error is AuthException ? error.message : error.toString())
        .toLowerCase();

    return message.contains('invalid login credentials') ||
        message.contains('invalid credentials') ||
        message.contains('incorrect password');
  }
}

class AuthResult {
  final bool success;
  final String message;
  final UserAccount? user;
  final String? warning;

  AuthResult.ok(
    this.user,
    this.message, {
    this.warning,
  }) : success = true;

  AuthResult.fail(this.message)
      : success = false,
        user = null,
        warning = null;
}
