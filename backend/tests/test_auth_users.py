"""Test module auth: auth + users + consents.

Mỗi endpoint: ít nhất 1 test đường hạnh phúc + 1 test lỗi (401/404/409/422).
Chạy độc lập: venv/bin/pytest tests/test_auth_users.py -q
"""
import io

import pytest

from app import auth_users_models  # noqa: F401  (đăng ký bảng consents/consent_states)
import app.trips_places_models  # noqa: F401  (đăng ký bảng trips/trip_members)
from app.config import settings
from app.economy_models import AiCreditWallet, StarWallet
from app.routers.auth_users import router
from app.trips_places_models import Trip, TripMember
from app.user_model import UserSettings
from tests.conftest import build_client


@pytest.fixture()
def client(db):
    return build_client(router, db)


def _register(client, **overrides):
    payload = {
        "email": "new@example.com",
        "username": "newuser",
        "displayName": "New User",
        "password": "secret123",
    }
    payload.update(overrides)
    return client.post("/v1/api/auth/register", json=payload)


def _data(resp):
    return resp.json()["data"]


# ---------------------------------------------------------------- register
def test_register_ok_creates_user_settings_wallets(client, db):
    resp = _register(client)
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["accessToken"] and data["refreshToken"]
    user = data["user"]
    assert user["email"] == "new@example.com"
    assert user["username"] == "newuser"
    assert user["displayName"] == "New User"
    assert len(user["referralCode"]) == 6
    assert user["referralCode"].isalnum() and user["referralCode"].isupper()
    assert db.get(UserSettings, user["id"]) is not None
    assert db.get(StarWallet, user["id"]).balance == settings.STARTER_STARS
    assert db.get(AiCreditWallet, user["id"]).balance == 0


def test_register_with_referral_code(client, auth_headers):
    _, referrer = auth_headers(username="referrer", email="ref@example.com",
                               referral_code="REF123")
    resp = _register(client, referralCode="REF123")
    assert resp.status_code == 200, resp.text
    assert _data(resp)["user"]["referredBy"] == "REF123"


def test_register_duplicate_email_409(client):
    assert _register(client).status_code == 200
    resp = _register(client, username="othername")
    assert resp.status_code == 409


def test_register_duplicate_username_409(client):
    assert _register(client).status_code == 200
    resp = _register(client, email="other@example.com")
    assert resp.status_code == 409


def test_register_bad_referral_code_400(client):
    resp = _register(client, referralCode="NOPE99")
    assert resp.status_code == 400


def test_register_short_password_422(client):
    resp = _register(client, password="123")
    assert resp.status_code == 422


def test_register_bad_email_422(client):
    resp = _register(client, email="khong-phai-email")
    assert resp.status_code == 422


# ---------------------------------------------------------------- login
def test_login_ok(client):
    assert _register(client).status_code == 200
    resp = client.post("/v1/api/auth/login",
                       json={"email": "new@example.com", "password": "secret123"})
    assert resp.status_code == 200, resp.text
    assert _data(resp)["accessToken"]
    assert _data(resp)["user"]["username"] == "newuser"


def test_login_wrong_password_401(client):
    assert _register(client).status_code == 200
    resp = client.post("/v1/api/auth/login",
                       json={"email": "new@example.com", "password": "sai-mat-khau"})
    assert resp.status_code == 401


def test_login_unknown_user_401(client):
    resp = client.post("/v1/api/auth/login",
                       json={"email": "khongco@example.com", "password": "secret123"})
    assert resp.status_code == 401


# ---------------------------------------------------------------- google (MOCK)
def test_google_auth_creates_user(client):
    resp = client.post("/v1/api/auth/google", json={
        "idToken": "tok-abc", "email": "g@example.com", "displayName": "G User",
    })
    assert resp.status_code == 200, resp.text
    user = _data(resp)["user"]
    assert user["email"] == "g@example.com"
    assert user["username"] == "g"
    assert user["displayName"] == "G User"


def test_google_auth_same_token_same_user(client):
    payload = {"idToken": "tok-same", "email": "same@example.com"}
    first = _data(client.post("/v1/api/auth/google", json=payload))["user"]
    second = _data(client.post("/v1/api/auth/google", json=payload))["user"]
    assert first["id"] == second["id"]


def test_google_auth_username_collision_suffix(client, make_user):
    make_user(username="g", email="taken@example.com")
    resp = client.post("/v1/api/auth/google", json={
        "idToken": "tok-collide", "email": "g@example.com",
    })
    assert resp.status_code == 200, resp.text
    assert _data(resp)["user"]["username"] == "g2"


def test_google_auth_missing_id_token_422(client):
    resp = client.post("/v1/api/auth/google", json={"email": "g@example.com"})
    assert resp.status_code == 422


# ---------------------------------------------------------------- logout / refresh
def test_refresh_ok_and_logout_revokes(client):
    tokens = _data(_register(client))
    resp = client.post("/v1/api/auth/refresh",
                       json={"refreshToken": tokens["refreshToken"]})
    assert resp.status_code == 200, resp.text
    assert _data(resp)["accessToken"]

    resp = client.post("/v1/api/auth/logout",
                       json={"refreshToken": tokens["refreshToken"]})
    assert resp.status_code == 200
    assert _data(resp)["ok"] is True

    resp = client.post("/v1/api/auth/refresh",
                       json={"refreshToken": tokens["refreshToken"]})
    assert resp.status_code == 401


def test_logout_without_token_ok(client):
    resp = client.post("/v1/api/auth/logout", json={})
    assert resp.status_code == 200
    assert _data(resp)["ok"] is True


def test_refresh_invalid_token_401(client):
    resp = client.post("/v1/api/auth/refresh",
                       json={"refreshToken": "khong-phai-token"})
    assert resp.status_code == 401


def test_refresh_with_access_token_401(client):
    tokens = _data(_register(client))
    resp = client.post("/v1/api/auth/refresh",
                       json={"refreshToken": tokens["accessToken"]})
    assert resp.status_code == 401


# ---------------------------------------------------------------- users: list / me
def test_list_users_ok_and_search_q(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.get("/v1/api/users", headers=headers)
    assert resp.status_code == 200, resp.text
    assert resp.json()["meta"]["total"] >= 1

    resp = client.get("/v1/api/users", params={"q": "testuser"}, headers=headers)
    assert resp.status_code == 200
    assert any(u["username"] == "testuser" for u in _data(resp))

    resp = client.get("/v1/api/users", params={"q": "khong-co-ai"}, headers=headers)
    assert _data(resp) == []


def test_list_users_unauthorized_401(client):
    assert client.get("/v1/api/users").status_code == 401


def test_get_me_ok_stats_zero_without_other_tables(client, auth_headers):
    headers, user = auth_headers()
    resp = client.get("/v1/api/users/me", headers=headers)
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["id"] == user.id
    assert data["tripCount"] == 0
    assert data["checkinCount"] == 0
    assert data["reviewCount"] == 0


def test_get_me_trip_count_counts_owner_and_member(client, auth_headers, db):
    """Hồi quy báo cáo §6.2-4: tripCount phải đếm trip user THAM GIA
    (owner HOẶC member), mỗi trip đếm 1 lần. Trước đây _count_table đếm
    theo cột user_id (bảng trips chỉ có owner_id) nên luôn trả 0."""
    headers_owner, owner = auth_headers(username="owner1", email="o1@ex.com")
    headers_member, member = auth_headers(username="member1", email="m1@ex.com")
    headers_other, _ = auth_headers(username="other1", email="x1@ex.com")
    trip_a = Trip(title="Trip A", owner_id=owner.id, invite_code="TRIPA1")
    trip_b = Trip(title="Trip B", owner_id=member.id, invite_code="TRIPB1")
    db.add_all([trip_a, trip_b])
    db.flush()
    db.add(TripMember(trip_id=trip_a.id, user_id=member.id, role="member"))
    db.add(TripMember(trip_id=trip_a.id, user_id=owner.id, role="owner"))
    db.add(TripMember(trip_id=trip_b.id, user_id=member.id, role="owner"))
    db.commit()
    # member1: thành viên trip A + owner trip B = 2.
    resp = client.get("/v1/api/users/me", headers=headers_member)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["tripCount"] == 2
    # owner1: owner trip A = 1 (dù cũng là member trip A thì chỉ đếm 1).
    assert _data(client.get("/v1/api/users/me", headers=headers_owner))["tripCount"] == 1
    # other1: không tham gia trip nào = 0.
    assert _data(client.get("/v1/api/users/me", headers=headers_other))["tripCount"] == 0


def test_get_me_unauthorized_401(client):
    assert client.get("/v1/api/users/me").status_code == 401


def test_patch_me_ok(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.patch("/v1/api/users/me",
                        json={"displayName": "Tên Mới", "bio": "Đi khắp VN"},
                        headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["displayName"] == "Tên Mới"
    assert _data(resp)["bio"] == "Đi khắp VN"


def test_patch_me_unauthorized_401(client):
    assert client.patch("/v1/api/users/me",
                        json={"displayName": "X"}).status_code == 401


# ---------------------------------------------------------------- avatar
def test_upload_avatar_ok(client, auth_headers, tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "UPLOAD_DIR", str(tmp_path))
    headers, user = auth_headers()
    files = {"file": ("avatar.png", io.BytesIO(b"\x89PNG\r\n\x1a\nfake"), "image/png")}
    resp = client.post("/v1/api/users/me/avatar", files=files, headers=headers)
    assert resp.status_code == 200, resp.text
    url = _data(resp)["avatarUrl"]
    assert url.startswith("/uploads/avatars/") and url.endswith(".png")
    assert (tmp_path / "avatars" / url.rsplit("/", 1)[-1]).exists()


def test_upload_avatar_too_big_413(client, auth_headers, tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "UPLOAD_DIR", str(tmp_path))
    monkeypatch.setattr(settings, "MAX_UPLOAD_MB", 0)
    headers, _ = auth_headers()
    files = {"file": ("a.png", io.BytesIO(b"123456"), "image/png")}
    assert client.post("/v1/api/users/me/avatar", files=files,
                       headers=headers).status_code == 413


def test_upload_avatar_unauthorized_401(client):
    files = {"file": ("a.png", io.BytesIO(b"123"), "image/png")}
    assert client.post("/v1/api/users/me/avatar", files=files).status_code == 401


# ---------------------------------------------------------------- birth-year / settings
def test_patch_birth_year_ok(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.patch("/v1/api/users/me/birth-year",
                        json={"birthYear": 2005}, headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["birthYear"] == 2005


def test_patch_birth_year_invalid_422(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.patch("/v1/api/users/me/birth-year",
                        json={"birthYear": 1800}, headers=headers)
    assert resp.status_code == 422


def test_patch_birth_year_unauthorized_401(client):
    assert client.patch("/v1/api/users/me/birth-year",
                        json={"birthYear": 2000}).status_code == 401


def test_get_my_settings_defaults(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.get("/v1/api/users/me/settings", headers=headers)
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["language"] == "vi"
    assert data["currency"] == "VND"
    assert data["notificationsEnabled"] is True


def test_patch_my_settings_ok(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.patch("/v1/api/users/me/settings",
                        json={"language": "en", "currency": "USD", "theme": "dark"},
                        headers=headers)
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["language"] == "en"
    assert data["currency"] == "USD"
    assert data["theme"] == "dark"


def test_my_settings_unauthorized_401(client):
    assert client.get("/v1/api/users/me/settings").status_code == 401
    assert client.patch("/v1/api/users/me/settings",
                        json={"language": "en"}).status_code == 401


# ---------------------------------------------------------------- search / discover / top-active
def test_search_users_ok(client, auth_headers, make_user):
    headers, _ = auth_headers()
    make_user(username="hanoi_traveler", email="hn@example.com",
              display_name="Hà Nội Traveler", referral_code="HN0001")
    resp = client.get("/v1/api/users/search", params={"q": "hanoi"},
                      headers=headers)
    assert resp.status_code == 200, resp.text
    assert any(u["username"] == "hanoi_traveler" for u in _data(resp))

    resp = client.get("/v1/api/users/search", params={"q": ""}, headers=headers)
    assert resp.status_code == 200
    assert _data(resp) == []


def test_search_users_unauthorized_401(client):
    assert client.get("/v1/api/users/search",
                      params={"q": "a"}).status_code == 401


def test_discover_excludes_self(client, auth_headers, make_user):
    headers, me = auth_headers()
    make_user(username="other1", email="o1@example.com", referral_code="DC0001")
    make_user(username="other2", email="o2@example.com", referral_code="DC0002")
    resp = client.get("/v1/api/users/discover", headers=headers)
    assert resp.status_code == 200, resp.text
    ids = [u["id"] for u in _data(resp)]
    assert me.id not in ids
    assert len(ids) == 2


def test_discover_unauthorized_401(client):
    assert client.get("/v1/api/users/discover").status_code == 401


def test_top_active_empty_without_checkins_table(client, auth_headers, db):
    """Khi chạy độc lập module auth (chưa có bảng checkins): trả [] kèm note.
    Khi chạy full suite (bảng checkins đã tồn tại): kiểm tra thứ hạng thật."""
    import uuid
    from datetime import datetime, timezone

    from app.database import Base

    headers, me = auth_headers()
    table = Base.metadata.tables.get("checkins")
    if table is None:
        resp = client.get("/v1/api/users/top-active", headers=headers)
        assert resp.status_code == 200, resp.text
        assert _data(resp) == []
        assert "checkins" in resp.json()["meta"]["note"]
        return
    headers2, other = auth_headers(username="top2", email="top2@example.com")
    now = datetime.now(timezone.utc)
    db.execute(table.insert().values([
        {"id": uuid.uuid4().hex, "user_id": other.id, "place_id": "place-1",
         "caption": "", "photo_urls": "[]", "photo_source": "camera",
         "location_verified": True, "stars_awarded": 5, "visibility": "public",
         "ratings": "{}", "created_at": now},
        {"id": uuid.uuid4().hex, "user_id": other.id, "place_id": "place-2",
         "caption": "", "photo_urls": "[]", "photo_source": "camera",
         "location_verified": True, "stars_awarded": 5, "visibility": "public",
         "ratings": "{}", "created_at": now},
        {"id": uuid.uuid4().hex, "user_id": me.id, "place_id": "place-1",
         "caption": "", "photo_urls": "[]", "photo_source": "camera",
         "location_verified": True, "stars_awarded": 5, "visibility": "public",
         "ratings": "{}", "created_at": now},
    ]))
    db.commit()
    resp = client.get("/v1/api/users/top-active", headers=headers)
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert len(data) == 2
    assert data[0]["user"]["id"] == other.id
    assert data[0]["checkinCount"] == 2
    assert data[1]["checkinCount"] == 1


def test_top_active_unauthorized_401(client):
    assert client.get("/v1/api/users/top-active").status_code == 401


# ---------------------------------------------------------------- users/{id} / blocks
def test_get_user_by_id_ok(client, auth_headers, make_user):
    headers, _ = auth_headers()
    other = make_user(username="someone", email="s@example.com", referral_code="GU0001")
    resp = client.get(f"/v1/api/users/{other.id}", headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["username"] == "someone"


def test_get_user_by_id_404(client, auth_headers):
    headers, _ = auth_headers()
    assert client.get("/v1/api/users/khong-co-id",
                      headers=headers).status_code == 404


def test_block_user_ok_then_duplicate_409(client, auth_headers, make_user):
    headers, _ = auth_headers()
    other = make_user(username="blocked1", email="b1@example.com", referral_code="BL0001")
    resp = client.post("/v1/api/users/blocks", json={"userId": other.id},
                       headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["blockedId"] == other.id

    resp = client.post("/v1/api/users/blocks", json={"userId": other.id},
                       headers=headers)
    assert resp.status_code == 409


def test_block_self_400(client, auth_headers):
    headers, me = auth_headers()
    resp = client.post("/v1/api/users/blocks", json={"userId": me.id},
                       headers=headers)
    assert resp.status_code == 400


def test_block_unknown_user_404(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/users/blocks", json={"userId": "khong-co-id"},
                       headers=headers)
    assert resp.status_code == 404


def test_block_unauthorized_401(client):
    assert client.post("/v1/api/users/blocks",
                       json={"userId": "x"}).status_code == 401


def test_unblock_ok(client, auth_headers, make_user):
    headers, _ = auth_headers()
    other = make_user(username="blocked2", email="b2@example.com", referral_code="UB0001")
    block_id = _data(client.post("/v1/api/users/blocks",
                                 json={"userId": other.id},
                                 headers=headers))["id"]
    resp = client.delete(f"/v1/api/users/blocks/{block_id}", headers=headers)
    assert resp.status_code == 200
    assert _data(resp)["ok"] is True
    # Bỏ chặn lần 2 → 404
    assert client.delete(f"/v1/api/users/blocks/{block_id}",
                         headers=headers).status_code == 404


def test_unblock_by_other_user_403(client, auth_headers, make_user):
    headers_a, _ = auth_headers(username="usera", email="a@example.com", referral_code="UA0001")
    headers_b, _ = auth_headers(username="userb", email="b@example.com", referral_code="UB0002")
    other = make_user(username="blocked3", email="b3@example.com", referral_code="UB0003")
    block_id = _data(client.post("/v1/api/users/blocks",
                                 json={"userId": other.id},
                                 headers=headers_a))["id"]
    resp = client.delete(f"/v1/api/users/blocks/{block_id}", headers=headers_b)
    assert resp.status_code == 403


def test_unblock_unknown_404(client, auth_headers):
    headers, _ = auth_headers()
    assert client.delete("/v1/api/users/blocks/khong-co-id",
                         headers=headers).status_code == 404


# ---------------------------------------------------------------- consents
def test_list_consents_ok_no_auth(client):
    resp = client.get("/v1/api/consents")
    assert resp.status_code == 200, resp.text
    ids = [c["id"] for c in _data(resp)]
    assert ids == ["terms", "privacy", "location"]
    # Gọi lần 2 không tạo trùng
    resp2 = client.get("/v1/api/consents")
    assert len(_data(resp2)) == 3


def test_accept_consent_ok_and_update(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/consents",
                       json={"consentId": "terms", "accepted": True},
                       headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["accepted"] is True
    assert _data(resp)["consentId"] == "terms"

    # Gửi lại với accepted=false → cập nhật, không tạo bản ghi mới
    resp = client.post("/v1/api/consents",
                       json={"consentId": "terms", "accepted": False},
                       headers=headers)
    assert resp.status_code == 200
    assert _data(resp)["accepted"] is False


def test_accept_consent_unknown_404(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/consents",
                       json={"consentId": "khong-co", "accepted": True},
                       headers=headers)
    assert resp.status_code == 404


def test_accept_consent_unauthorized_401(client):
    assert client.post("/v1/api/consents",
                       json={"consentId": "terms",
                             "accepted": True}).status_code == 401


def test_my_consents_ok(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.get("/v1/api/consents/me", headers=headers)
    assert resp.status_code == 200
    assert _data(resp) == []

    client.post("/v1/api/consents",
                json={"consentId": "privacy", "accepted": True}, headers=headers)
    resp = client.get("/v1/api/consents/me", headers=headers)
    assert len(_data(resp)) == 1
    assert _data(resp)[0]["consentId"] == "privacy"


def test_my_consents_unauthorized_401(client):
    assert client.get("/v1/api/consents/me").status_code == 401
