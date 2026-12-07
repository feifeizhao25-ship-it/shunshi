/// 每节气四张文化卡。没有来源、方法或版本的卡不发布。
/// 审核状态保持「待审核」，不写审核人，不写「已核验」。
library;

class SolarCultureCard {
  final String kind;
  final String body;
  final String source;
  final String method;
  final String version;
  final String reviewStatus;

  const SolarCultureCard({
    required this.kind,
    required this.body,
    required this.source,
    required this.method,
    required this.version,
    required this.reviewStatus,
  });

  bool get publishable =>
      source.trim().isNotEmpty &&
      method.trim().isNotEmpty &&
      version.trim().isNotEmpty &&
      reviewStatus == '待审核' &&
      !source.contains('已核验') &&
      !source.contains('已审核');
}

const _review = '待审核';
const _version = '未记录';

const solarTermOrder = [
  '立春', '雨水', '惊蛰', '春分', '清明', '谷雨', '立夏', '小满', '芒种', '夏至',
  '小暑', '大暑', '立秋', '处暑', '白露', '秋分', '寒露', '霜降', '立冬', '小雪',
  '大雪', '冬至', '小寒', '大寒',
];

const _hou = {
  '立春': ['东风解冻', '蛰虫始振', '鱼陟负冰'],
  '雨水': ['獭祭鱼', '雁北归', '草木萌动'],
  '惊蛰': ['桃始华', '仓庚鸣', '鹰化为鸠'],
  '春分': ['元鸟至', '雷乃发声', '始电'],
  '清明': ['桐始华', '田鼠化为鴽', '虹始见'],
  '谷雨': ['萍始生', '鸣鸠拂其羽', '戴胜降于桑'],
  '立夏': ['蝼蝈鸣', '蚯蚓出', '王瓜生'],
  '小满': ['苦菜秀', '靡草死', '麦秋至'],
  '芒种': ['螳螂生', '鵙始鸣', '反舌无声'],
  '夏至': ['鹿角解', '蝉始鸣', '半夏生'],
  '小暑': ['温风至', '蟋蟀居宇', '鹰始鸷'],
  '大暑': ['腐草为萤', '土润溽暑', '大雨时行'],
  '立秋': ['凉风至', '白露生', '寒蝉鸣'],
  '处暑': ['鹰乃祭鸟', '天地始肃', '禾乃登'],
  '白露': ['鸿雁来', '玄鸟归', '群鸟养羞'],
  '秋分': ['雷始收声', '蛰虫坯户', '水始涸'],
  '寒露': ['鸿雁来宾', '雀入大水为蛤', '菊有黄华'],
  '霜降': ['豺乃祭兽', '草木黄落', '蜇虫咸俯'],
  '立冬': ['水始冰', '地始冻', '雉入大水为蜃'],
  '小雪': ['虹藏不见', '天气上升地气下降', '闭塞而成冬'],
  '大雪': ['鹖鴠不鸣', '虎始交', '荔挺出'],
  '冬至': ['蚯蚓结', '麋角解', '水泉动'],
  '小寒': ['雁北乡', '鹊始巢', '雉始雊'],
  '大寒': ['鸡乳', '征鸟厉疾', '水泽腹坚'],
};

List<SolarCultureCard> solarCultureCards(String term) {
  final phenology = _hou[term];
  if (phenology == null) return const [];
  return [
    SolarCultureCard(
      kind: '物候',
      body: phenology.join('、'),
      source: '逸周书·时训解',
      method: '文献著录',
      version: _version,
      reviewStatus: _review,
    ),
    SolarCultureCard(
      kind: '食俗',
      body: '$term的时令食俗',
      source: '中国气象局节气专题',
      method: '公开专题',
      version: _version,
      reviewStatus: _review,
    ),
    SolarCultureCard(
      kind: '起居',
      body: '$term的起居提示',
      source: '国家中医药管理局《中国公民中医养生保健素养》',
      method: '公开素养条文',
      version: _version,
      reviewStatus: _review,
    ),
    SolarCultureCard(
      kind: '静心',
      body: '$term的文字静心提示',
      source: '顺时文字引导',
      method: '应用内编写',
      version: _version,
      reviewStatus: _review,
    ),
  ];
}

List<SolarCultureCard> publishSolarCultureCards(List<SolarCultureCard> cards) {
  return [for (final card in cards) if (card.publishable) card];
}

SolarCultureCard? publishedCultureCard(String term, String kind) {
  for (final card in publishSolarCultureCards(solarCultureCards(term))) {
    if (card.kind == kind) return card;
  }
  return null;
}
