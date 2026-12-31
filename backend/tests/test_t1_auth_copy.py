"""国内 T1：未登录或失效令牌统一返回「请先登录」。"""


def test_rhythm_and_review_require_login_with_chinese_copy(anonymous_client):
    for path in (
        "/api/v1/solar-companion/review",
        "/api/v1/solar-companion/share-card",
        "/api/v1/solar-companion/rhythm-archive",
        "/api/v1/solar-companion/annual-review",
        "/api/v1/constitution/timeline",
    ):
        response = anonymous_client.get(path)
        assert response.status_code == 401, path
        assert response.json()["detail"] == "请先登录", path
        assert "服务暂不可用" not in response.text


def test_expired_token_returns_please_login(anonymous_client):
    response = anonymous_client.get(
        "/api/v1/solar-companion/rhythm-archive",
        headers={"Authorization": "Bearer expired.token.value"},
    )
    assert response.status_code == 401
    detail = response.json()["detail"]
    assert detail in ("请先登录", "登录已失效，请重新登录")
    assert "服务暂不可用" not in response.text
    assert "服务暂时不可用" not in response.text
