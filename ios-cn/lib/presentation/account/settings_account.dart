import '../../data/network/api_client.dart';
import '../../data/storage/login_session.dart';
import '../pages/chat/chat_membership.dart';
import 'account_surface.dart';

/// Reads the three settings lines from the account record, the entitlement
/// status, and the solar-term table. Tests pass [readMembership] so this
/// never calls a payment or network service.
Future<AccountSurface> loadSettingsAccount({
  Future<MembershipDisplay?> Function()? readMembership,
  Future<MembershipDisplay?> Function()? readAccountMembership,
  Future<String?> Function()? readRemoteName,
  DateTime? beijingDay,
}) async {
  final session = await readLocalAccountSession();
  var nickname = accountNickname(
    userInfoJson: session.userInfoJson,
    userName: session.userName,
  );
  MembershipDisplay? membership;
  if (session.loggedIn) {
    final remoteNameFuture = () async {
      try {
        return await (readRemoteName ?? readAccountDisplayName)();
      } catch (_) {
        return null;
      }
    }();
    final membershipFuture = () async {
      try {
        return await (readMembership ?? readMembershipStatus)();
      } catch (_) {
        return null;
      }
    }();
    final remote = await remoteNameFuture;
    if (remote != null && remote.trim().isNotEmpty) {
      nickname = remote.trim();
    }
    membership = await membershipFuture;
    if (membership == null) {
      try {
        membership = await (readAccountMembership ?? readAuthMeMembership)();
      } catch (_) {
        membership = null;
      }
    }
  }
  return accountSurface(
    loggedIn: session.loggedIn,
    nickname: nickname,
    membershipActive: session.loggedIn ? membership?.active : null,
    membershipPlanName: membership?.planName,
    beijingDay: beijingDay,
  );
}

/// 只读本机登录态，不打网络。设置页先用这一帧，避免顶部一直停在「未登录」。
/// 已登录时会员行先写「正在查询」，等权益接口返回后再换成「免费版」或套餐名。
Future<AccountSurface> loadLocalSettingsAccount({
  DateTime? beijingDay,
  bool membershipPending = false,
}) async {
  final session = await readLocalAccountSession();
  return accountSurface(
    loggedIn: session.loggedIn,
    nickname: accountNickname(
      userInfoJson: session.userInfoJson,
      userName: session.userName,
    ),
    membershipPending: membershipPending && session.loggedIn,
    beijingDay: beijingDay,
  );
}

Future<Map<String, dynamic>?> _sessionAuthHeaders() async {
  final session = await readLocalAccountSession();
  if (session.token.isEmpty) return null;
  return {'Authorization': 'Bearer ${session.token}'}; // zh-gate:allow HTTP 头
}

Future<MembershipDisplay?> readMembershipStatus() async {
  final res = await ApiClient().get(
    kMembershipStatusPath,
    headers: await _sessionAuthHeaders(),
  );
  return parseMembershipDisplay(res.data);
}

Future<MembershipDisplay?> readAuthMeMembership() async {
  final res = await ApiClient().get(
    '/api/v1/auth/me',
    headers: await _sessionAuthHeaders(),
  );
  return parseAuthMeMembership(res.data);
}

Future<String?> readAccountDisplayName() async {
  final res = await ApiClient().get(
    '/api/v1/auth/me',
    headers: await _sessionAuthHeaders(),
  );
  final data = res.data is Map ? res.data['data'] : null;
  if (data is! Map) return null;
  final name = (data['nickname'] ?? data['name'])?.toString().trim();
  if (name == null || name.isEmpty) return null;
  return name;
}
