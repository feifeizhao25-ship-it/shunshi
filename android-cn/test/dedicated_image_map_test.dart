import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/core/solar_term/solar_cover.dart';
import 'package:shunshi/data/content/dedicated_image_map.dart';
import 'package:shunshi/presentation/pages/wellness/wellness_content.dart';
import 'package:shunshi/presentation/widgets/illustrated_widgets.dart';

void main() {
  test('all 329 dedicated assets are registered on disk', () {
    expect(kDedicatedAssets, hasLength(329));
    expect(kPhase1DedicatedAssets, hasLength(329));
    for (final asset in kDedicatedAssets) {
      expect(File(asset).existsSync(), isTrue, reason: asset);
    }
  });

  test('diet items resolve by id then title instead of a shared cover', () {
    expect(
      dedicatedImageFor(id: 'food-002', title: '红枣桂圆粥'),
      'assets/images/dedicated/food_jujube_longan_porridge.jpg',
    );
    expect(
      dedicatedImageFor(title: '菊花茶'),
      'assets/images/dedicated/tea_001.jpg',
    );
    expect(
      dedicatedImageFor(title: '薏米红豆茶'),
      'assets/images/dedicated/tea_022.jpg',
    );
    expect(
      dedicatedImageFor(title: '生姜红糖水'),
      'assets/images/dedicated/food_001.jpg',
    );
    expect(
      dedicatedImageFor(id: 'food-002'),
      isNot(equals(dedicatedImageFor(id: 'food-003'))),
    );
    expect(
      dedicatedImageFor(id: 'food-005'),
      isNot(equals(dedicatedImageFor(title: '菊花茶'))),
    );
  });

  test(
    'library, audio, exercise, sleep and solar customs use dedicated images',
    () {
      expect(
        dedicatedImageFor(id: 'ss-lib-001', title: '什么是“药食同源”'),
        'assets/images/dedicated/library_001.jpg',
      );
      expect(
        dedicatedImageFor(id: 'med_cn_breath_01', title: '三分钟腹式呼吸'),
        'assets/images/dedicated/audio_breath_01.jpg',
      );
      expect(
        dedicatedImageFor(title: '散步'),
        'assets/images/dedicated/exercise_001.jpg',
      );
      expect(
        dedicatedImageFor(title: '睡前泡脚'),
        'assets/images/dedicated/sleep_001.jpg',
      );
      expect(
        dedicatedImageFor(title: '腹式呼吸法'),
        'assets/images/dedicated/emotion_001.jpg',
      );
      expect(
        dedicatedImageFor(title: '春饼'),
        'assets/images/dedicated/solar_food_001.jpg',
      );
      expect(
        dedicatedImageFor(title: '八段锦·双手托天理三焦'),
        'assets/images/dedicated/exercise_027.jpg',
      );
    },
  );

  test('hegu uses the corrected hand photo', () {
    expect(
      dedicatedImageFor(title: '合谷穴'),
      'assets/images/dedicated/acu_003.jpg',
    );
    expect(wellnessImageForName('合谷穴'), 'assets/images/dedicated/acu_003.jpg');
    final hegu = kWellnessEntries['acupressure']!.firstWhere(
      (e) => e.name == '合谷穴',
    );
    expect(hegu.image, 'assets/images/dedicated/acu_003.jpg');
  });

  test('category covers are unique dedicated images', () {
    expect(
      wellnessCoverAsset('food_therapy'),
      'assets/images/dedicated/category_seasonal_recipes.jpg',
    );
    expect(
      wellnessCoverAsset('tea'),
      'assets/images/dedicated/category_tea.jpg',
    );
    expect(
      libraryCategoryCover('nutrition'),
      'assets/images/dedicated/category_daily_diet.jpg',
    );
    expect(
      libraryCategoryCover('seasonal'),
      'assets/images/dedicated/category_solar_terms.jpg',
    );
    expect(ShunshiArt.teaCard, isNot(equals(ShunshiArt.seasonalRecipes)));
  });

  test('each solar term detail cover binds its own illustration', () {
    const terms = [
      '立春',
      '雨水',
      '惊蛰',
      '春分',
      '清明',
      '谷雨',
      '立夏',
      '小满',
      '芒种',
      '夏至',
      '小暑',
      '大暑',
      '立秋',
      '处暑',
      '白露',
      '秋分',
      '寒露',
      '霜降',
      '立冬',
      '小雪',
      '大雪',
      '冬至',
      '小寒',
      '大寒',
    ];
    final covers = terms.map(solarCoverAsset).toSet();
    expect(covers, hasLength(24));
    expect(covers.contains('assets/images/ref_10.jpg'), isFalse);
    for (final cover in covers) {
      expect(File(cover).existsSync(), isTrue, reason: cover);
    }
  });
}
