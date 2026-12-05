"""Test production (Phase 3): cấu hình fail-fast, security headers, CORS,
rate limit auth, Google verify, seed idempotent + dữ liệu bền vững.

Chạy:  venv/bin/pytest tests/test_production.py -q
"""
import os
import sqlite3
import subprocess
import sys
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from app.config import Settings, validate_secret_key
from app.main import create_app
from tests.conftest import build_client

BACKEND_DIR = Path(__file__).resolve().parent.parent
PY = sys.executable
LONG_KEY = "k" * 40  # key test đủ dài (>= 32)


# ---------------------------------------------------------- SECRET_KEY
def test_validate_secret_key():
    # Production: thiếu hoặc ngắn -> raise.
    with pytest.raises(ValueError):
        validate_secret_key(None, "production")
    with pytest.raises(ValueError):
        validate_secret_key("", "production")
    with pytest.raises(ValueError):
        validate_secret_key("short", "production")
    with pytest.raises(ValueError):
        validate_secret_key("x" * 31, "production")
    # Production: đủ 32 ký tự -> OK.
    validate_secret_key("x" * 32, "production")
    validate_secret_key("x" * 64, "production")
    # Dev: key yếu chỉ cảnh báo, không raise.
    validate_secret_key(None, "development")
    validate_secret_key("short", "development")


def _run_config_subprocess(extra_env: dict) -> subprocess.CompletedProcess:
    env = dict(os.environ)
    env.pop("SECRET_KEY", None)
    env.pop("APP_ENV", None)
    env.pop("GOOGLE_CLIENT_ID", None)
    env.update(extra_env)
    return subprocess.run(
        [PY, "-c", "from app.config import settings; print(settings.APP_ENV)"],
        cwd=BACKEND_DIR,
        env=env,
        capture_output=True,
        text=True,
        timeout=60,
    )


def test_production_import_fails_fast_without_secret():
    # Thiếu SECRET_KEY ở production -> import config lỗi ngay.
    proc = _run_config_subprocess({"APP_ENV": "production"})
    assert proc.returncode != 0
    assert "SECRET_KEY" in proc.stderr


def test_production_import_fails_fast_with_short_secret():
    proc = _run_config_subprocess(
        {"APP_ENV": "production", "SECRET_KEY": "too-short"})
    assert proc.returncode != 0
    assert "SECRET_KEY" in proc.stderr


def test_production_import_ok_with_long_secret():
    proc = _run_config_subprocess(
        {"APP_ENV": "production", "SECRET_KEY": LONG_KEY})
    assert proc.returncode == 0, proc.stderr
    assert proc.stdout.strip() == "production"


def test_production_defaults_subprocess():
    # Không đặt env -> DATABASE_URL mặc định là file ./data/app.db,
    # AI_TRIP_CREDIT_COST mặc định 0 (không phải 1).
    env = dict(os.environ)
    env.pop("DATABASE_URL", None)
    env.pop("AI_TRIP_CREDIT_COST", None)
    env.pop("SECRET_KEY", None)
    env["APP_ENV"] = "development"
    proc = subprocess.run(
        [PY, "-c",
         "from app.config import settings; "
         "print(settings.DATABASE_URL); print(settings.AI_TRIP_CREDIT_COST)"],
        cwd=BACKEND_DIR, env=env, capture_output=True, text=True, timeout=60,
    )
    assert proc.returncode == 0, proc.stderr
    lines = proc.stdout.strip().splitlines()
    assert lines[0] == "sqlite:///./data/app.db"
    assert lines[1] == "0"


# ---------------------------------------------------------- security headers
def test_security_headers_on_health():
    client = TestClient(create_app())
    resp = client.get("/health")
    assert resp.status_code == 200
    assert resp.headers["x-content-type-options"] == "nosniff"
    assert resp.headers["x-frame-options"] == "DENY"
    assert resp.headers["referrer-policy"] == "strict-origin-when-cross-origin"
    assert "camera=()" in resp.headers["permissions-policy"]


def test_api_responses_are_no_store():
    client = TestClient(create_app())
    # /health không nằm dưới /v1/api nên không bắt buộc no-store;
    # endpoint API (dù 401) vẫn phải có Cache-Control: no-store.
    resp = client.get("/v1/api/users/me")
    assert resp.headers["cache-control"] == "no-store"


# ---------------------------------------------------------- CORS
def test_cors_allows_configured_origin(monkeypatch):
    from app.config import settings

    monkeypatch.setattr(settings, "CORS_ORIGINS", ["https://example.com"])
    client = TestClient(create_app())
    resp = client.options(
        "/v1/api/auth/login",
        headers={
            "Origin": "https://example.com",
            "Access-Control-Request-Method": "POST",
        },
    )
    assert resp.headers.get("access-control-allow-origin") == "https://example.com"


def test_cors_rejects_unknown_origin(monkeypatch):
    from app.config import settings

    monkeypatch.setattr(settings, "CORS_ORIGINS", ["https://example.com"])
    client = TestClient(create_app())
    resp = client.options(
        "/v1/api/auth/login",
        headers={
            "Origin": "https://evil.example",
            "Access-Control-Request-Method": "POST",
        },
    )
    assert resp.headers.get("access-control-allow-origin") is None


# ---------------------------------------------------------- rate limit
def test_auth_rate_limit(monkeypatch):
    from app.config import settings

    monkeypatch.setattr(settings, "RATE_LIMIT_ENABLED", True)
    monkeypatch.setattr(settings, "RATE_LIMIT_AUTH_PER_MINUTE", 3)
    monkeypatch.setattr(settings, "RATE_LIMIT_AUTH_WINDOW_SECONDS", 60)
    client = TestClient(create_app())
    # Body {} thiếu field -> 422 (không chạm DB), vẫn tính vào giới hạn.
    statuses = [
        client.post("/v1/api/auth/login", json={}).status_code
        for _ in range(4)
    ]
    assert statuses[:3] == [422, 422, 422]
    assert statuses[3] == 429
    resp = client.post("/v1/api/auth/login", json={})
    assert resp.status_code == 429
    assert resp.json()["ok"] is False
    assert resp.json()["error"]["code"] == 429
    assert "Retry-After" in resp.headers


def test_rate_limit_does_not_apply_to_health(monkeypatch):
    from app.config import settings

    monkeypatch.setattr(settings, "RATE_LIMIT_ENABLED", True)
    monkeypatch.setattr(settings, "RATE_LIMIT_AUTH_PER_MINUTE", 1)
    client = TestClient(create_app())
    assert [client.get("/health").status_code for _ in range(5)] == [200] * 5


# ---------------------------------------------------------- Google verify
def test_google_auth_503_in_production_without_client_id(db, monkeypatch):
    from app.config import settings
    from app.routers.auth_users import router

    monkeypatch.setattr(settings, "GOOGLE_CLIENT_ID", "")
    monkeypatch.setattr(settings, "APP_ENV", "production")
    client = build_client(router, db)
    resp = client.post("/v1/api/auth/google", json={
        "idToken": "anything", "email": "g@example.com",
    })
    assert resp.status_code == 503


def test_google_auth_uses_verified_identity(db, monkeypatch):
    from app.config import settings
    import app.routers.auth_users as auth_mod
    from app.routers.auth_users import router

    monkeypatch.setattr(
        settings, "GOOGLE_CLIENT_ID", "test-client.apps.googleusercontent.com")
    monkeypatch.setattr(settings, "APP_ENV", "production")
    monkeypatch.setattr(
        auth_mod, "_verify_google_token",
        lambda token: {"sub": "google-sub-1", "email": "real@example.com",
                       "name": "Real User", "email_verified": "true"},
    )
    client = build_client(router, db)
    # Client khai email giả — phải dùng email đã verify, không dùng email này.
    resp = client.post("/v1/api/auth/google", json={
        "idToken": "fake-token", "email": "attacker@example.com",
        "displayName": "Attacker",
    })
    assert resp.status_code == 200, resp.text
    user = resp.json()["data"]["user"]
    assert user["email"] == "real@example.com"
    # Gọi lại cùng token -> cùng 1 user (google_id = google:sub đã verify).
    resp2 = client.post("/v1/api/auth/google", json={
        "idToken": "fake-token", "email": "attacker@example.com",
    })
    assert resp2.json()["data"]["user"]["id"] == user["id"]


def test_google_auth_rejects_bad_token(db, monkeypatch):
    from app.config import settings
    import app.routers.auth_users as auth_mod
    from app.routers.auth_users import router
    from fastapi import HTTPException

    monkeypatch.setattr(
        settings, "GOOGLE_CLIENT_ID", "test-client.apps.googleusercontent.com")
    monkeypatch.setattr(settings, "APP_ENV", "production")

    def _bad(token):
        raise HTTPException(status_code=401, detail="Token Google không hợp lệ")

    monkeypatch.setattr(auth_mod, "_verify_google_token", _bad)
    client = build_client(router, db)
    resp = client.post("/v1/api/auth/google", json={"idToken": "bad"})
    assert resp.status_code == 401


# ---------------------------------------------------------- seed bền vững
def _seed_env(tmp_path: Path) -> dict:
    env = dict(os.environ)
    env["DATABASE_URL"] = f"sqlite:///{tmp_path}/app.db"
    env["APP_ENV"] = "development"
    env["SECRET_KEY"] = LONG_KEY
    return env


def _count(db_file: Path) -> dict:
    conn = sqlite3.connect(str(db_file))
    try:
        out = {}
        for table in ("users", "trips", "expenses", "places"):
            out[table] = conn.execute(
                f"SELECT COUNT(*) FROM {table}").fetchone()[0]
        out["hue_budget"] = conn.execute(
            "SELECT budget_minor FROM trips WHERE title='Huế 3N2D'"
        ).fetchone()[0]
        out["hue_expenses_sum"] = conn.execute(
            "SELECT COALESCE(SUM(amount_minor),0) FROM expenses WHERE "
            "trip_id=(SELECT id FROM trips WHERE title='Huế 3N2D')"
        ).fetchone()[0]
        return out
    finally:
        conn.close()


def test_seed_idempotent_and_persists(tmp_path):
    """Chạy seed 2 lần trên DB file: không nhân đôi; dữ liệu đọc được
    từ process mới (tức là còn nguyên sau khi server restart)."""
    env = _seed_env(tmp_path)
    for _ in range(2):
        proc = subprocess.run(
            [PY, "-m", "app.seed"], cwd=BACKEND_DIR, env=env,
            capture_output=True, text=True, timeout=120,
        )
        assert proc.returncode == 0, proc.stderr
    db_file = tmp_path / "app.db"
    assert db_file.is_file()
    first = _count(db_file)
    assert first["users"] == 12
    assert first["trips"] == 3
    assert first["expenses"] == 4
    assert first["hue_budget"] == 9868104
    assert first["hue_expenses_sum"] == 9868104  # 822.342đ x 12 người
    # Process mới đọc lại (mô phỏng restart server): số liệu không đổi.
    second = _count(db_file)
    assert second == first
