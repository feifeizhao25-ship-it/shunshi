"""12 个核心场景的问法矩阵。只做关键词路由，不调用模型。"""
from __future__ import annotations

INTENT_SKILL_MAP = [
    (["今天怎么样", "今日计划", "今天怎么安排", "今日节律"], "DailyRhythmPlan", 0.7),
    (["睡不着", "失眠", "睡前", "睡觉", "入睡"], "SleepWindDown", 0.8),
    (["肩膀酸", "眼睛累", "上班累", "办公室", "久坐", "脖子僵"], "OfficeMicroBreak", 0.7),
    (["心情不好", "烦", "压力大", "焦虑", "难过", "郁闷", "累"], "MoodFirstAid", 0.7),
    (["节气", "立春", "惊蛰", "春分", "清明", "谷雨", "立夏", "小满", "芒种", "夏至", "小暑", "大暑", "立秋", "处暑", "白露", "秋分", "寒露", "霜降", "立冬", "小雪", "大雪", "冬至", "小寒", "大寒"], "SolarTermGuide", 0.9),
    (["体质", "我是什么体质", "气虚", "阳虚", "阴虚", "痰湿", "湿热", "血瘀", "气郁", "特禀"], "BodyConstitutionLite", 0.8),
    (["吃什么", "食疗", "茶饮", "喝什么", "养生茶", "药膳"], "FoodTeaRecommender", 0.7),
    (["穴位", "按揉", "按摩", "按哪里", "酸痛", "不舒服"], "AcupressureRoutineLite", 0.7),
    (["最近怎么样", "上次", "跟进", "后来", "怎么样了"], "FollowUpGenerator", 0.6),
    (["家人", "父母", "爸妈", "老公", "老婆", "孩子", "家庭"], "FamilyCareDigest", 0.7),
    (["别打扰", "不要提醒", "安静一会"], "PresencePolicyDecider", 0.8),
    (["照护状态", "更新照护", "照护记录"], "CareStatusUpdater", 0.8),
]

SCENE_MATRIX = {
    "DailyRhythmPlan": ["今天怎么样", "今日计划帮我排一下", "今天怎么安排"],
    "SleepWindDown": ["我睡不着", "最近失眠", "想早点入睡"],
    "OfficeMicroBreak": ["肩膀酸", "眼睛累", "久坐了一下午"],
    "MoodFirstAid": ["心情不好", "压力大", "感到焦虑"],
    "SolarTermGuide": ["今天什么节气", "立春到了吗", "冬至前后"],
    "BodyConstitutionLite": ["我是什么体质", "气虚怎么养", "阳虚怕冷"],
    "FoodTeaRecommender": ["晚上吃什么", "来杯茶饮", "想喝养生茶"],
    "AcupressureRoutineLite": ["按哪里", "这个穴位怎么按", "想按揉一下"],
    "FollowUpGenerator": ["最近怎么样", "上次的后来呢", "跟进一下"],
    "FamilyCareDigest": ["家人近况", "爸妈今天好吗", "孩子吃饭了吗"],
    "PresencePolicyDecider": ["先别打扰我", "不要提醒", "我想安静一会"],
    "CareStatusUpdater": ["更新照护状态", "记下照护记录", "照护状态改一下"],
}


def classify_intent(message: str) -> tuple[str, float]:
    """按关键词把一句话分到一个核心场景。对不上时回到今日节律。"""
    text = (message or "").lower()
    best_skill = "DailyRhythmPlan"
    best_confidence = 0.0
    for keywords, skill, threshold in INTENT_SKILL_MAP:
        match_count = sum(1 for keyword in keywords if keyword in text)
        if match_count <= 0:
            continue
        confidence = min(threshold + (match_count - 1) * 0.05, 1.0)
        if confidence >= threshold and confidence > best_confidence:
            best_skill = skill
            best_confidence = confidence
    return best_skill, best_confidence
