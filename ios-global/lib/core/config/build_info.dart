// Build info injected by scripts/release_build.sh via --dart-define
// (APP_VERSION / APP_COMMIT). Local `flutter run` shows "not set".
class BuildInfo {
  static const version = String.fromEnvironment('APP_VERSION');
  static const commit = String.fromEnvironment('APP_COMMIT');

  static String get label =>
      'Version ${version.isEmpty ? 'not set' : version} (commit ${commit.isEmpty ? 'not set' : commit})';
}
