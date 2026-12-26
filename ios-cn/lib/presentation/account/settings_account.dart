import '../../data/network/api_client.dart';
import '../../data/storage/login_session.dart';
import '../pages/chat/chat_membership.dart';
import 'account_surface.dart';

/// Reads the three settings lines from the account record, the entitlement
/// status, and the solar-term table. Tests pass [readMembership] so this
/// never calls a payment or network service.
Future<AccountSurface> loadSettingsAccount({
  Future<bool?> Function()? readMembership,
  Future<String?> Function()? readRemoteName,
  DateTime? beijingDay,
}) async {
  final session = await readLocalAccountSession();
  var nickname = accountNickname(
    userInfoJson: session.userInfoJson,
    userName: session.userName,
  );
  bool? active;
  if (session.loggedIn) {
    try {
      final remote = await (readRemoteName ?? readAccountDisplayName)();
      if (remote != null && remote.trim().isNotEmpty) {
        nickname = remote.trim();
      }
    } catch (_) {}
    try {
      active = await (readMembership ?? readMembershipStatus)();
    } catch (_) {
      active = null;
    }
  }
  return accountSurface(
    loggedIn: session.loggedIn,
    nickname: nickname,
    membershipActive: session.loggedIn ? active : null,
    beijingDay: beijingDay,
  );
}

/// 只读本机登录态，不打网络。设置页先用这一帧，避免顶部一直停在「未登录」。
Future<AccountSurface> loadLocalSettingsAccount({DateTime? beijingDay}) async {
  final session = await readLocalAccountSession();
  return accountSurface(
    loggedIn: session.loggedIn,
    nickname: accountNickname(
      userInfoJson: session.userInfoJson,
      userName: session.userName,
    ),
    membershipActive: null,
    beijingDay: beijingDay,
  );
}

Future<bool?> readMembershipStatus() async {
  final res = await ApiClient().get(kMembershipStatusPath);
  return parseChatMembership(res.data);
}

Future<String?> readAccountDisplayName() async {
  final res = await ApiClient().get('/api/v1/auth/me');
  final data = res.data is Map ? res.data['data'] : null;
  if (data is! Map) return null;
  final name = (data['nickname'] ?? data['name'])?.toString().trim();
  if (name == null || name.isEmpty) return null;
  return name;
}
