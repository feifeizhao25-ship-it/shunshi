/// 节气名到本地插画资源。海报按原比例裁切展示，不拉伸。
const Map<String, String> kSolarTermAssetKeys = {
  '小寒': 'xiaohan',
  '大寒': 'dahan',
  '立春': 'lichun',
  '雨水': 'yushui',
  '惊蛰': 'jingzhe',
  '春分': 'chunfen',
  '清明': 'qingming',
  '谷雨': 'guyu',
  '立夏': 'lixia',
  '小满': 'xiaoman',
  '芒种': 'mangzhong',
  '夏至': 'xiazhi',
  '小暑': 'xiaoshu',
  '大暑': 'dashu',
  '立秋': 'liqiu',
  '处暑': 'chushu',
  '白露': 'bailu',
  '秋分': 'qiufen',
  '寒露': 'hanlu',
  '霜降': 'shuangjiang',
  '立冬': 'lidong',
  '小雪': 'xiaoxue',
  '大雪': 'daxue',
  '冬至': 'dongzhi',
};

String? solarTermIllustrationAsset(String term) {
  final key = kSolarTermAssetKeys[term.trim()];
  if (key == null) return null;
  return 'assets/images/solar/$key.webp';
}
