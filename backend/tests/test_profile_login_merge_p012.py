"""P0-12 / R3：登录页登录后单独 POST {"phone": ...}，不能清掉已保存的四步资料。"""


def _full_profile(client, headers):
    saved = client.post(
        "/api/v1/user/profile",
        headers=headers,
        json={
            "nickname": "阿时",
            "gender": "female",
            "birth_year": 1990,
            "constitution_type": "平和质",
            "health_concerns": ["睡眠"],
        },
    )
    assert saved.status_code == 200, saved.text


def test_login_phone_post_keeps_saved_profile(client, auth_headers):
    _full_profile(client, auth_headers)
    # android-cn login_page.dart:282 / ios-cn login_page.dart:253 登录后发的就是这一条
    phone = client.post("/api/v1/user/profile", headers=auth_headers, json={"phone": "13800138000"})
    assert phone.status_code == 200, phone.text
    again = client.get("/api/v1/user/profile", headers=auth_headers)
    assert again.status_code == 200, again.text
    body = again.json()
    assert body["complete"] is True
    assert body["profile"]["gender"] == "female"
    assert body["profile"]["birth_year"] == 1990
    assert body["profile"]["constitution_type"] == "平和质"
    assert body["profile"]["health_concerns"] == ["睡眠"]


def test_explicit_fields_still_update(client, auth_headers):
    _full_profile(client, auth_headers)
    changed = client.post(
        "/api/v1/user/profile", headers=auth_headers, json={"constitution_type": "气虚质"}
    )
    assert changed.status_code == 200
    body = client.get("/api/v1/user/profile", headers=auth_headers).json()
    assert body["profile"]["constitution_type"] == "气虚质"
    assert body["profile"]["gender"] == "female"
    assert body["complete"] is True
