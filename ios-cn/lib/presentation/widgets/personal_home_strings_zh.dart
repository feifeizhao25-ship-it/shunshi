// 个性化区块的中文文字（国内版专用）。国际版不包含这个文件，避免中文进入国际版界面。
import 'personal_home_section.dart';

String _minutes(int n) => '$n 分钟';
String _days(int n) => '已经连续 $n 天做小行动，保持这个节奏就好';
String _weekDone(String d) => '$d 做了小行动';
String _weekNone(String d) => '$d 没有记录';

const PersonalHomeStrings kPersonalHomeStringsZh = PersonalHomeStrings(
  heading: '今天为你准备的',
  why: '为什么推荐给你',
  notRecommend: '不再推荐',
  turnOff: '关闭个性化',
  turnOn: '重新打开',
  offTitle: '个性化已关闭',
  offBody: '现在显示的是通用内容，你的记录没有被删除。',
  offSame: '个性化推荐已关闭。下面的卡片和大家看到的一样。',
  confirmTitle: '关闭个性化推荐？',
  confirmBody: '关闭后首页只显示通用内容，之前的记录不会被删除，随时可以重新打开。',
  cancel: '取消',
  confirm: '关闭',
  errorTitle: '暂时没能加载',
  errorBody: '请检查网络后再试一次。',
  retry: '重试',
  loginTitle: '请先登录',
  loginBody: '登录后就能看到为你准备的内容。',
  loginAction: '去登录',
  emptyTitle: '今天暂时没有新的建议',
  emptyBody: '晚点再来看看。',
  saveFailed: '没能保存设置，请稍后再试',
  loading: '加载中',
  letterSpacing: 1,
  minutes: _minutes,
  days: _days,
  weekHeading: '本周',
  weekdays: '一二三四五六日',
  weekDone: _weekDone,
  weekNone: _weekNone,
  whatLabel: '做什么',
  howLabel: '怎么做',
  speakLabel: '朗读',
  speakJoiner: '。',
  recallDismiss: '知道了',
  recallLabel: '欢迎回来',
  markDone: '做完了',
  markedDone: '记下了，今天算打卡',
);

/// 首页个性化区块里写死的句子，含带数字的那几条模板。
List<String> visiblePersonalHomeStaticCopy() {
  const s = kPersonalHomeStringsZh;
  return [
    s.heading,
    s.why,
    s.notRecommend,
    s.turnOff,
    s.turnOn,
    s.offTitle,
    s.offBody,
    s.offSame,
    s.confirmTitle,
    s.confirmBody,
    s.cancel,
    s.confirm,
    s.errorTitle,
    s.errorBody,
    s.retry,
    s.loginTitle,
    s.loginBody,
    s.loginAction,
    s.emptyTitle,
    s.emptyBody,
    s.saveFailed,
    s.loading,
    s.weekHeading,
    s.weekdays,
    s.recallDismiss,
    s.recallLabel,
    s.markDone,
    s.markedDone,
    s.whatLabel,
    s.howLabel,
    s.speakLabel,
    s.minutes(10),
    s.days(3),
    s.weekDone('03-01'),
    s.weekNone('03-02'),
  ];
}
