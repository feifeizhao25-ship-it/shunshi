// 构建信息：由 scripts/release_build.sh 用 --dart-define 注入（APP_VERSION / APP_COMMIT）。
// 本地 flutter run 不传时显示「未注入」，不会编造版本号。
class BuildInfo {
  static const version = String.fromEnvironment('APP_VERSION');
  static const commit = String.fromEnvironment('APP_COMMIT');

  static String get label =>
      '版本 ${version.isEmpty ? '未注入' : version}（提交 ${commit.isEmpty ? '未注入' : commit}）';
}
