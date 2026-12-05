"""Mật khẩu (bcrypt) + JWT (PyJWT). Không dùng passlib (lỗi tương thích bcrypt 4.x)."""
import uuid
from datetime import datetime, timedelta, timezone

import bcrypt
import jwt

from app.config import settings


def hash_password(password: str) -> str:
    return bcrypt.hashpw(password.encode("utf-8"), bcrypt.gensalt()).decode("utf-8")


def verify_password(password: str, password_hash: str) -> bool:
    try:
        return bcrypt.checkpw(password.encode("utf-8"), password_hash.encode("utf-8"))
    except Exception:
        return False


def _encode(payload: dict, expires: timedelta) -> str:
    data = dict(payload)
    data["exp"] = datetime.now(timezone.utc) + expires
    return jwt.encode(data, settings.SECRET_KEY, algorithm=settings.ALGORITHM)


def create_access_token(user_id: str) -> str:
    return _encode(
        {"sub": user_id, "type": "access"},
        timedelta(minutes=settings.ACCESS_TOKEN_EXPIRE_MINUTES),
    )


def create_refresh_token(user_id: str) -> str:
    # jti để mỗi lần phát là 1 chuỗi token khác nhau (tránh trùng unique khi
    # phát 2 token trong cùng 1 giây cho cùng user).
    return _encode(
        {"sub": user_id, "type": "refresh", "jti": uuid.uuid4().hex},
        timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS),
    )


def decode_token(token: str) -> dict:
    return jwt.decode(token, settings.SECRET_KEY, algorithms=[settings.ALGORITHM])
