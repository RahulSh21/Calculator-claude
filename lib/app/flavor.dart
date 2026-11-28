import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Build environment. Each one maps to its own Supabase project.
enum Flavor { dev, staging, prod }

/// Runtime configuration for the current flavor.
///
/// Secrets are never committed. They are passed at build time with
/// `--dart-define-from-file=env/<flavor>.json` (git-ignored); see README.
class AppConfig {
  const new({
    required this.flavor,
    required this.supabaseUrl,
    required this.supabaseAnonKey,
  });

  /// Reads the compile-time defines for [flavor].
  factory fromEnvironment(Flavor flavor) => AppConfig(
    flavor: flavor,
    supabaseUrl: const String.fromEnvironment('SUPABASE_URL'),
    supabaseAnonKey: const String.fromEnvironment('SUPABASE_ANON_KEY'),
  );

  final Flavor flavor;
  final String supabaseUrl;
  final String supabaseAnonKey;

  bool get isProd => flavor == Flavor.prod;

  /// True when backend credentials were supplied for this build.
  bool get hasBackend => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}

/// Overridden in `bootstrap` with the real flavor config.
final appConfigProvider = Provider<AppConfig>(
  (ref) => throw UnimplementedError('appConfigProvider must be overridden'),
);
