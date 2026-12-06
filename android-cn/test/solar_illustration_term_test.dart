import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/core/solar_term/solar_cover.dart';

void main() {
  test('指定节气不被离线表改掉', () {
    expect(
      solarIllustrationTerm(
        pinnedTerm: '立春',
        apiName: '小雪',
        confirmed: false,
        localName: '大雪',
        failed: true,
      ),
      '立春',
    );
  });

  test('接口已确认时用接口名，空数据保持空', () {
    expect(
      solarIllustrationTerm(apiName: '大雪', confirmed: true, localName: '小雪', failed: false),
      '大雪',
    );
    expect(
      solarIllustrationTerm(apiName: '', confirmed: true, localName: '小雪', failed: false),
      '',
    );
  });

  test('请求失败或缓存节气和本地表不一致时用本地节气，不用立春占位', () {
    expect(
      solarIllustrationTerm(apiName: '立春', confirmed: false, localName: '小雪', failed: true),
      '小雪',
    );
    expect(
      solarIllustrationTerm(apiName: '', confirmed: false, localName: '小雪', failed: true),
      '小雪',
    );
    expect(
      solarIllustrationTerm(apiName: '立秋', confirmed: false, localName: '小雪', failed: false),
      '小雪',
    );
  });

  test('没有失败、缓存也没有名字时保持空，走空状态', () {
    expect(
      solarIllustrationTerm(apiName: '', confirmed: false, localName: '小雪', failed: false),
      '',
    );
  });

  test('未知节气不回落到立春文件', () {
    expect(solarCoverAssetIfKnown('不是节气'), isNull);
    expect(solarCoverAssetIfKnown('小雪'), 'assets/images/solar/xiaoxue.webp');
  });
}
