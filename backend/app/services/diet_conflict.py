"""诊断报告 N6 / P1-09d：用户保存了饮食习惯（清真、素食等）后，回答里不能出现与之冲突的食物。

现状：饮食习惯已经写进系统提示词（culture_profile.prompt_lines_zh / _en），但模型仍可能写出
「萝卜排骨汤（清真食材来源注意确认）」。这里在模型回答之后做一道确定性的服务端检查：
含冲突食物、又不是在提醒「不要吃」的那一行直接去掉，并在末尾如实说明去掉了几条。

只按用户自己在 App 里选的饮食习惯处理（culture_profile.DIETS），不从消息里推断。
gluten_free（无麸质）范围太宽（面、馒头、酱油都可能含麸质），这里不做行级删除，只靠提示词。
"""
from __future__ import annotations

import re

_PORK_ZH = r"猪|(?<![羊牛鸡鸭])排骨|五花肉|火腿|培根|腊肉|腊肠|香肠|叉烧|红烧肉|东坡肉|回锅肉|梅菜扣肉|肘子|猪蹄"
_ALCOHOL_ZH = r"料酒|黄酒|米酒|酒酿|醪糟|啤酒|白酒|红酒|葡萄酒|花雕|绍兴酒"
_MEAT_ZH = _PORK_ZH + r"|牛肉|牛腩|羊肉|羊排|鸡肉|鸡汤|鸡腿|鸡翅|鸭肉|老鸭|鹅肉|肉丝|肉片|肉末|肉丸|肉馅|瘦肉|排骨"
_FISH_ZH = r"鱼(?!腥草)|虾|蟹|扇贝|干贝|贝类|蛤|蚝|牡蛎|海参|鱿鱼|墨鱼|海鲜"
_DAIRY_ZH = r"牛奶|奶酪|芝士|酸奶|黄油|奶油|乳酪|奶粉"
_EGG_HONEY_ZH = r"鸡蛋|鸭蛋|蛋花|蒸蛋|荷包蛋|蜂蜜"

_PORK_EN = r"\bpork\b|\bbacon\b|\bham\b|\blard\b|prosciutto|pepperoni|salami|\bchorizo\b|pancetta|\bspare ?ribs?\b"
_ALCOHOL_EN = r"\bwine\b|\bbeer\b|\brum\b|\bsake\b|\bmirin\b|\bbrandy\b|\bwhisk(?:e)?y\b|\bvodka\b|\bsherry\b"
_MEAT_EN = _PORK_EN + r"|\bbeef\b|\blamb\b|\bmutton\b|\bchicken\b|\bturkey\b|\bduck\b|\bveal\b|\bsteak\b|\bmeatballs?\b|\bsausages?\b"
_FISH_EN = r"\bfish\b|\bsalmon\b|\btuna\b|\bcod\b|\bshrimps?\b|\bprawns?\b|\bcrab\b|\blobster\b|\boysters?\b|\bclams?\b|\bmussels?\b|\bscallops?\b|seafood"
_SHELLFISH_EN = r"\bshrimps?\b|\bprawns?\b|\bcrab\b|\blobster\b|\boysters?\b|\bclams?\b|\bmussels?\b|\bscallops?\b"
_DAIRY_EN = r"\bmilk\b|\bcheese\b|\byog(?:h)?urt\b|\bbutter\b|\bcream\b|\bghee\b|\bwhey\b"
_EGG_HONEY_EN = r"\beggs?\b|\bhoney\b"

CONFLICTS = {
    "halal": {"zh": _PORK_ZH + "|" + _ALCOHOL_ZH, "en": _PORK_EN + "|" + _ALCOHOL_EN},
    "kosher": {"zh": _PORK_ZH + r"|虾|蟹|扇贝|干贝|贝类|蛤|蚝|牡蛎", "en": _PORK_EN + "|" + _SHELLFISH_EN},
    "vegetarian": {"zh": _MEAT_ZH + "|" + _FISH_ZH, "en": _MEAT_EN + "|" + _FISH_EN},
    "vegan": {"zh": _MEAT_ZH + "|" + _FISH_ZH + "|" + _DAIRY_ZH + "|" + _EGG_HONEY_ZH,
              "en": _MEAT_EN + "|" + _FISH_EN + "|" + _DAIRY_EN + "|" + _EGG_HONEY_EN},
    "pescatarian": {"zh": _MEAT_ZH, "en": _MEAT_EN},
    "dairy_free": {"zh": _DAIRY_ZH, "en": _DAIRY_EN},
    "no_alcohol": {"zh": _ALCOHOL_ZH, "en": _ALCOHOL_EN},
}
# 这一行是在提醒「别吃 / 用什么代替」，保留。
_CAUTION_ZH = re.compile(r"不吃|不要|别吃|避免|忌|不含|不放|不用|去掉|代替|替代|换成|改用|不建议")
_CAUTION_EN = re.compile(r"\b(?:avoid|without|skip|instead of|replace|swap|no|not|free of|-free)\b|free\b", re.IGNORECASE)

_LABELS = {
    "halal": ("清真", "halal"), "kosher": ("犹太洁食", "kosher"), "vegetarian": ("素食（含蛋奶）", "vegetarian"),
    "vegan": ("纯素", "vegan"), "pescatarian": ("鱼素", "pescatarian"), "dairy_free": ("不含乳制品", "dairy-free"),
    "no_alcohol": ("不饮酒", "no alcohol"),
}


def _pattern(diets: list[str], lang: str) -> re.Pattern | None:
    parts = [CONFLICTS[d][lang] for d in diets if d in CONFLICTS]
    if not parts:
        return None
    return re.compile("|".join(f"(?:{p})" for p in parts), 0 if lang == "zh" else re.IGNORECASE)


def filter_answer(answer: str, diets: list[str], lang: str) -> tuple[str, int]:
    """去掉与已保存饮食习惯冲突的行。返回 (新回答, 去掉的行数)。lang 为 "zh" 或 "en"。"""
    lang = "en" if lang == "en" else "zh"
    pattern = _pattern(diets or [], lang)
    if pattern is None or not answer:
        return answer, 0
    caution = _CAUTION_EN if lang == "en" else _CAUTION_ZH
    kept, removed = [], 0
    for line in answer.split("\n"):
        if pattern.search(line) and not caution.search(line):
            removed += 1
            continue
        kept.append(line)
    if not removed:
        return answer, 0
    names = [(_LABELS[d][1] if lang == "en" else _LABELS[d][0]) for d in diets if d in _LABELS and d in CONFLICTS]
    body = re.sub(r"\n{3,}", "\n\n", "\n".join(kept)).strip()
    if lang == "en":
        note = (f"(Removed {removed} suggestion{'s' if removed > 1 else ''} that conflicted with your saved dietary "
                f"pattern: {', '.join(names)}. Ask again if you would like alternatives.)")
    else:
        note = f"（已去掉 {removed} 条与你保存的饮食习惯「{'、'.join(names)}」冲突的建议；需要替代做法可以再问我。）"
    return (body + "\n\n" + note) if body else note, removed
