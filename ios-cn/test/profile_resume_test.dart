import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/pages/profile/profile_resume.dart';

void main() {
  test('四项都在才算资料已完成', () {
    expect(
      profileSetupIsComplete({
        'complete': true,
        'profile': {
          'nickname': '阿时',
          'gender': 'female',
          'birth_year': 1990,
          'constitution_type': '平和质',
        },
      }),
      isTrue,
    );
    expect(
      profileSetupIsComplete({
        'profile': {'nickname': '阿时', 'gender': 'female', 'birth_year': 1990},
      }),
      isFalse,
    );
    expect(profileSetupIsComplete(null), isFalse);
  });

  test('服务端说没填完就进向导，接口失败才看本机', () {
    expect(shouldOpenProfileSetup(ProfileResume.complete, localComplete: false), isFalse);
    expect(shouldOpenProfileSetup(ProfileResume.missing, localComplete: true), isTrue);
    expect(shouldOpenProfileSetup(ProfileResume.unavailable, localComplete: true), isFalse);
    expect(shouldOpenProfileSetup(ProfileResume.unavailable, localComplete: false), isTrue);
  });
}
