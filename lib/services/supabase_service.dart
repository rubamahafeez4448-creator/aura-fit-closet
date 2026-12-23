
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  SupabaseService._();

  static SupabaseClient? client;

  static String? initializationError;

  static Future<void>? _initialization;

  @visibleForTesting
  static bool disabledForTesting = false;

  // Supabase project URL
  static const String _defaultUrl =
      'https://qelzphggyyqeyrimtopr.supabase.co';

  // Supabase Publishable Key
  static const String _defaultPublishableKey =
      'sb_publishable_iOK_Yc9jFRv2qOE7xJviAg_TBKogP_7';

  // Read URL from environment, otherwise use default URL.
  static String get _url {
    const envUrl = String.fromEnvironment('SUPABASE_URL');

    if (envUrl.trim().isNotEmpty) {
      return envUrl.trim();
    }

    return _defaultUrl;
  }

  // Read Publishable Key from environment.
  // Support legacy ANON_KEY configuration too.
  static String get _apiKey {
    const publishableKey =
        String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

    const anonKey =
        String.fromEnvironment('SUPABASE_ANON_KEY');

    if (publishableKey.trim().isNotEmpty) {
      return publishableKey.trim();
    }

    if (anonKey.trim().isNotEmpty) {
      return anonKey.trim();
    }

    return _defaultPublishableKey;
  }

  static bool get isInitialized => client != null;

  static String get configurationMessage {
    if (initializationError != null) {
      return 'Supabase initialization failed: $initializationError';
    }

    return 'Supabase is not initialized. Check your project URL and publishable key.';
  }

  // Initialize Supabase only once.
  static Future<void> initialize() {
    if (disabledForTesting) {
      client = null;
      _initialization = null;
      initializationError = 'SUPABASE_URL is disabled for this test.';
      return Future<void>.value();
    }

    if (client != null) {
      return Future<void>.value();
    }

    if (_initialization != null) {
      return _initialization!;
    }

    final future = _initialize();

    _initialization = future;

    return future;
  }

  static Future<void> _initialize() async {
    initializationError = null;

    try {
      final projectUrl = _url.trim();
      final publishableKey = _apiKey.trim();

      // Check missing configuration.
      if (projectUrl.isEmpty) {
        throw Exception('Supabase project URL is missing.');
      }

      if (publishableKey.isEmpty) {
        throw Exception('Supabase Publishable Key is missing.');
      }

      // Validate URL.
      final uri = Uri.tryParse(projectUrl);

      if (uri == null ||
          !uri.hasAuthority ||
          uri.scheme != 'https' ||
          uri.host.isEmpty ||
          (uri.path.isNotEmpty && uri.path != '/')) {
        throw Exception(
          'Invalid Supabase URL. Use the project base URL, '
          'for example https://your-project.supabase.co',
        );
      }

      if (uri.hasQuery ||
          uri.hasFragment ||
          uri.userInfo.isNotEmpty) {
        throw Exception(
          'Supabase URL must not contain query parameters or fragments.',
        );
      }

      // Validate key format.
      if (!publishableKey.startsWith('sb_publishable_') &&
          !publishableKey.startsWith('eyJ')) {
        throw Exception(
          'Invalid Supabase key. Use the Publishable Key '
          'or legacy anon key from your Supabase dashboard.',
        );
      }

      final normalizedUrl =
          projectUrl.replaceFirst(RegExp(r'/+$'), '');

      // Initialize Supabase.
      await Supabase.initialize(
        url: normalizedUrl,
        publishableKey: publishableKey,
      );

      // Get Supabase client.
      client = Supabase.instance.client;

      initializationError = null;

      debugPrint('Supabase initialized successfully.');
      debugPrint('Supabase URL: $normalizedUrl');
    } catch (error, stackTrace) {
      client = null;

      initializationError = error.toString();

      debugPrint('SUPABASE INITIALIZATION FAILED: $error');
      debugPrintStack(stackTrace: stackTrace);

      // Allow retry after correcting configuration.
      _initialization = null;
    }
  }

  // Get initialized client safely.
  static Future<SupabaseClient?> getClient() async {
    await initialize();
    return client;
  }
}