import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/network/api_client.dart';

/// 服务端有没有把四步资料记全。
enum ProfileResume { complete, missing, unavailable }

bool profileSetupIsComplete(Object? body) {
  if (body is! Map) return false;
  final raw = body['profile'] is Map ? body['profile'] as Map : body;
  final nickname = '${raw['nickname'] ?? ''}'.trim();
  final gender = '${raw['gender'] ?? ''}'.trim();
  final constitution = '${raw['constitution_type'] ?? ''}'.trim();
  final year = raw['birth_year'];
  final yearOk = year is int || (year is num && year == year.roundToDouble());
  return nickname.isNotEmpty && gender.isNotEmpty && yearOk && constitution.isNotEmpty;
}

/// 服务端明确说没填完时，不再信本机旧标记。只有接口失败才退回本机。
bool shouldOpenProfileSetup(ProfileResume resume, {required bool localComplete}) {
  switch (resume) {
    case ProfileResume.complete:
      return false;
    case ProfileResume.missing:
      return true;
    case ProfileResume.unavailable:
      return !localComplete;
  }
}

Future<ProfileResume> resumeProfileAfterLogin(ApiClient client) async {
  try {
    final response = await client.get('/api/v1/user/profile');
    final body = response.data;
    if (!profileSetupIsComplete(body)) return ProfileResume.missing;
    final raw = (body as Map)['profile'] as Map;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_name', '${raw['nickname']}'.trim());
    await prefs.setString('user_gender', '${raw['gender']}'.trim());
    final year = raw['birth_year'];
    if (year is num) await prefs.setInt('user_birth_year', year.toInt());
    await prefs.setString('user_constitution', '${raw['constitution_type']}'.trim());
    final concerns = raw['health_concerns'];
    if (concerns is List) {
      await prefs.setStringList(
        'user_health_concerns',
        [for (final item in concerns) '$item'],
      );
    }
    await prefs.setBool('profile_completed', true);
    return ProfileResume.complete;
  } catch (_) {
    return ProfileResume.unavailable;
  }
}
