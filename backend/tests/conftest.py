"""Fixture dùng chung cho mọi test cụm.

Quy tắc:
- DATABASE_URL ép về sqlite :memory: TRƯỚC khi import app.* (đặt env ở đầu file).
- Mỗi test chạy trên DB trống riêng (create_all/drop theo fixture).
- Test của từng cụm tự build client cho router của mình bằng build_client().
"""
import os
import random
import string

os.environ.setdefault("DATABASE_URL", "sqlite:///:memory:")
# Test chạy với key mạnh (>= 32 ký tự) để không dính cảnh báo key yếu.
# Key này CHỈ dùng cho test local, không phải secret thật.
os.environ.setdefault(
    "SECRET_KEY", "test-only-secret-key-32-chars-minimum-0123456789"
)
# Tắt rate limit mặc định cho test cũ (middleware chỉ có ở create_app);
# test rate limit bật lại bằng monkeypatch trong test_production.py.
os.environ.setdefault("RATE_LIMIT_ENABLED", "false")

import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app import economy_models, user_model  # noqa: F401  (đăng ký bảng dùng chung)
from app.database import Base, get_db
from app.security import create_access_token, hash_password
from app.user_model import User


@pytest.fixture()
def db():
    engine = create_engine(
        "sqlite:///:memory:",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    TestingSession = sessionmaker(bind=engine)
    Base.metadata.create_all(bind=engine)
    session = TestingSession()
    try:
        yield session
    finally:
        session.close()


@pytest.fixture()
def make_user(db):
    def _make(**kwargs):
        # Mã giới thiệu mặc định là duy nhất cho mỗi user (tránh trùng unique
        # khi 1 test tạo nhiều user). Test nào cần mã cụ thể thì truyền vào.
        referral_code = kwargs.pop("referral_code", None) or "".join(
            random.choices(string.ascii_uppercase + string.digits, k=6)
        )
        user = User(
            username=kwargs.pop("username", "testuser"),
            email=kwargs.pop("email", "test@example.com"),
            display_name=kwargs.pop("display_name", "Test User"),
            password_hash=hash_password(kwargs.pop("password", "secret123")),
            referral_code=referral_code,
        )
        for key, value in kwargs.items():
            setattr(user, key, value)
        db.add(user)
        db.commit()
        db.refresh(user)
        return user

    return _make


@pytest.fixture()
def auth_headers(make_user):
    """Trả về (headers, user) — tạo user mới rồi phát access token cho user đó."""

    def _headers(user=None, **kwargs):
        target = user or make_user(**kwargs)
        return {"Authorization": f"Bearer {create_access_token(target.id)}"}, target

    return _headers


def build_client(router, db):
    """Tạo TestClient chỉ gắn 1 router (để test cụm độc lập)."""
    test_app = FastAPI()
    test_app.include_router(router)

    def _override_get_db():
        try:
            yield db
        finally:
            pass

    test_app.dependency_overrides[get_db] = _override_get_db
    return TestClient(test_app, raise_server_exceptions=False)
