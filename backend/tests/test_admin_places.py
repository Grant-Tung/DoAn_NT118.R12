"""Test tài khoản admin demo + PATCH /places/{id} (admin-only).

Phạm vi: admin chỉ được sửa mô tả + ảnh địa điểm. Test bootstrap admin
chỉ chạy khi dev + đủ env (dùng monkeypatch, không để lại user admin
trong DB test sau khi xong — mỗi test dùng DB :memory: riêng).
Chạy độc lập: venv/bin/pytest tests/test_admin_places.py -q
"""
import json

import pytest

from app import trips_places_models  # noqa: F401  (đăng ký bảng module chuyến đi)
from app.admin_bootstrap import ensure_admin_user
from app.routers.trips_places import router_places
from app.security import verify_password
from app.trips_places_models import Place
from app.user_model import User
from tests.conftest import build_client


@pytest.fixture()
def places_client(db):
    return build_client(router_places, db)


@pytest.fixture()
def place(db):
    row = Place(
        id="place-admin-test",
        name="Hồ Hoàn Kiếm",
        city="Hà Nội",
        category="Thiên nhiên",
        description="Mô tả cũ",
        images=json.dumps(["/uploads/old.jpg"]),
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return row


def _patch(client, headers, place_id="place-admin-test", body=None):
    return client.patch(
        f"/v1/api/places/{place_id}",
        json=body
        if body is not None
        else {"description": "Mô tả mới", "images": ["/uploads/a.jpg"]},
        headers=headers,
    )


def test_admin_patch_updates_description_and_images(
    places_client, auth_headers, place, db
):
    headers, admin = auth_headers(role="admin")
    res = _patch(places_client, headers)
    assert res.status_code == 200, res.text
    data = res.json()["data"]
    assert data["description"] == "Mô tả mới"
    assert data["images"] == ["/uploads/a.jpg"]
    # Đổi thật trong DB (GET lại vẫn thấy).
    db.expire_all()
    assert db.get(Place, "place-admin-test").description == "Mô tả mới"
    got = places_client.get("/v1/api/places/place-admin-test", headers=headers)
    assert got.status_code == 200
    assert got.json()["data"]["images"] == ["/uploads/a.jpg"]


def test_admin_patch_partial_update_keeps_other_field(
    places_client, auth_headers, place
):
    headers, _ = auth_headers(role="admin")
    res = _patch(places_client, headers, body={"description": "Chỉ đổi mô tả"})
    assert res.status_code == 200, res.text
    assert res.json()["data"]["description"] == "Chỉ đổi mô tả"
    assert res.json()["data"]["images"] == ["/uploads/old.jpg"]


def test_non_admin_patch_forbidden(places_client, auth_headers, place):
    headers, _ = auth_headers()  # role mặc định "user"
    res = _patch(places_client, headers)
    assert res.status_code == 403


def test_patch_requires_login(places_client, place):
    res = _patch(places_client, headers={})
    assert res.status_code == 401


def test_admin_patch_place_not_found(places_client, auth_headers):
    headers, _ = auth_headers(role="admin")
    res = _patch(places_client, headers, place_id="khong-co-dia-diem-nay")
    assert res.status_code == 404


def test_admin_patch_description_too_long(places_client, auth_headers, place):
    headers, _ = auth_headers(role="admin")
    res = _patch(
        places_client, headers, body={"description": "x" * 5001}
    )
    assert res.status_code == 422


def test_admin_patch_too_many_images(places_client, auth_headers, place):
    headers, _ = auth_headers(role="admin")
    res = _patch(
        places_client,
        headers,
        body={"images": [f"/uploads/{i}.jpg" for i in range(21)]},
    )
    assert res.status_code == 422


# ---------------------------------------------------------------- bootstrap
def test_bootstrap_creates_admin_in_dev(monkeypatch, db):
    monkeypatch.setenv("APP_ENV", "development")
    monkeypatch.setenv("ADMIN_USERNAME", "admin_demo")
    monkeypatch.setenv("ADMIN_PASSWORD", "mat-khau-manh-123")
    user = ensure_admin_user(db)
    assert user is not None
    assert user.role == "admin"
    assert user.email == "admin_demo@admin.local"
    assert verify_password("mat-khau-manh-123", user.password_hash)
    # Gọi lại: không tạo trùng.
    assert ensure_admin_user(db) is None
    assert db.query(User).filter(User.username == "admin_demo").count() == 1


def test_bootstrap_uses_admin_email_when_set(monkeypatch, db):
    monkeypatch.setenv("APP_ENV", "development")
    monkeypatch.setenv("ADMIN_USERNAME", "admin_demo")
    monkeypatch.setenv("ADMIN_PASSWORD", "mat-khau-manh-123")
    monkeypatch.setenv("ADMIN_EMAIL", "admin@demo.local")
    user = ensure_admin_user(db)
    assert user is not None
    assert user.email == "admin@demo.local"


def test_bootstrap_skipped_in_production(monkeypatch, db):
    monkeypatch.setenv("APP_ENV", "production")
    monkeypatch.setenv("ADMIN_USERNAME", "admin_demo")
    monkeypatch.setenv("ADMIN_PASSWORD", "mat-khau-manh-123")
    assert ensure_admin_user(db) is None
    assert db.query(User).filter(User.username == "admin_demo").count() == 0


def test_bootstrap_skipped_without_env(monkeypatch, db):
    monkeypatch.delenv("ADMIN_USERNAME", raising=False)
    monkeypatch.delenv("ADMIN_PASSWORD", raising=False)
    assert ensure_admin_user(db) is None
    assert db.query(User).count() == 0


def test_bootstrap_rejects_short_password(monkeypatch, db):
    monkeypatch.setenv("APP_ENV", "development")
    monkeypatch.setenv("ADMIN_USERNAME", "admin_demo")
    monkeypatch.setenv("ADMIN_PASSWORD", "ngan7c")
    assert ensure_admin_user(db) is None
    assert db.query(User).filter(User.username == "admin_demo").count() == 0


def test_bootstrap_skips_existing_username(monkeypatch, db):
    existing = User(
        username="admin_demo",
        email="cu@demo.local",
        display_name="Người cũ",
        password_hash="hash-cu",
        role="user",
    )
    db.add(existing)
    db.commit()
    monkeypatch.setenv("APP_ENV", "development")
    monkeypatch.setenv("ADMIN_USERNAME", "admin_demo")
    monkeypatch.setenv("ADMIN_PASSWORD", "mat-khau-manh-123")
    assert ensure_admin_user(db) is None
    db.expire_all()
    kept = db.query(User).filter(User.username == "admin_demo").one()
    assert kept.role == "user"  # không tự nâng quyền / đổi mật khẩu lặng lẽ
    assert kept.password_hash == "hash-cu"
