"""12 个核心场景，每个场景 3 种问法，都要路由到对应技能。"""
from app.scene_matrix import SCENE_MATRIX, classify_intent

EXPECTED = {
    "DailyRhythmPlan",
    "SleepWindDown",
    "OfficeMicroBreak",
    "MoodFirstAid",
    "SolarTermGuide",
    "BodyConstitutionLite",
    "FoodTeaRecommender",
    "AcupressureRoutineLite",
    "FollowUpGenerator",
    "FamilyCareDigest",
    "PresencePolicyDecider",
    "CareStatusUpdater",
}


def test_twelve_scenes_each_have_three_phrasings():
    assert set(SCENE_MATRIX) == EXPECTED
    assert all(len(phrases) == 3 for phrases in SCENE_MATRIX.values())


def test_each_phrasing_routes_to_its_scene():
    for skill, phrases in SCENE_MATRIX.items():
        for phrase in phrases:
            got, confidence = classify_intent(phrase)
            assert got == skill, phrase
            assert confidence > 0
