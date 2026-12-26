/// 国内版家庭关系展示：后端存英文枚举，界面只给中文称呼。
const familyRelationLabels = <String, String>{
  'parent': '父母',
  'father': '父亲',
  'mother': '母亲',
  'spouse': '配偶',
  'husband': '丈夫',
  'wife': '妻子',
  'child': '子女',
  'son': '儿子',
  'daughter': '女儿',
  'elder': '长辈',
  'grandparent': '祖父母',
  'grandfather': '祖父',
  'grandmother': '祖母',
  'sibling': '兄弟姐妹',
  'brother': '兄弟',
  'sister': '姐妹',
  'friend': '亲友',
  'relative': '亲友',
  'other': '家人',
  'family': '家人',
};

String familyRelationLabel(Object? raw) {
  final text = (raw ?? '').toString().trim();
  if (text.isEmpty) return '家人';
  final mapped = familyRelationLabels[text.toLowerCase()];
  if (mapped != null) return mapped;
  if (RegExp(r'^[A-Za-z_]+$').hasMatch(text)) return '家人';
  return text;
}
