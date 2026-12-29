"""Model người dùng — dùng chung cho mọi module (đặt ở phần dùng chung để tránh import vòng).

id: chuỗi UUID hex. username/email unique. password_hash có thể null
(tài khoản đăng nhập bằng Google chưa có mật khẩu).
"""
import uuid
from datetime import datetime

from sqlalchemy import Boolean, Column, DateTime, Integer, String, Text
from sqlalchemy.sql import func

from app.database import Base


def new_uuid() -> str:
    return uuid.uuid4().hex


class User(Base):
    __tablename__ = "users"

    id = Column(String, primary_key=True, default=new_uuid)
    email = Column(String, unique=True, index=True, nullable=True)
    username = Column(String, unique=True, index=True, nullable=False)
    display_name = Column(String, nullable=False, default="")
    password_hash = Column(String, nullable=True)
    google_id = Column(String, unique=True, nullable=True)
    avatar_url = Column(String, nullable=True)
    bio = Column(Text, default="")
    birth_year = Column(Integer, nullable=True)
    # Mã giới thiệu 6 ký tự của chính user này (dùng để mời người khác).
    referral_code = Column(String, unique=True, index=True, nullable=True)
    # Mã giới thiệu user này đã nhập khi đăng ký (nếu có).
    referred_by = Column(String, nullable=True)
    is_pro = Column(Boolean, default=False)
    # Vai trò toàn app: "user" (mặc định) / "admin". Admin CHỈ dùng để demo:
    # được sửa mô tả + ảnh địa điểm (PATCH /v1/api/places/{id}). Tài khoản
    # admin chỉ tạo từ biến môi trường khi APP_ENV != production (xem
    # app/admin_bootstrap.py) — KHÔNG có mật khẩu mặc định, KHÔNG seed.
    role = Column(String, default="user", nullable=False)
    pro_until = Column(DateTime(timezone=True), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())


class UserSettings(Base):
    __tablename__ = "user_settings"

    user_id = Column(String, primary_key=True)
    language = Column(String, default="vi")
    currency = Column(String, default="VND")
    theme = Column(String, default="system")
    notifications_enabled = Column(Boolean, default=True)
    auto_translate = Column(Boolean, default=True)
    country = Column(String, default="Việt Nam")


class UserBlock(Base):
    __tablename__ = "user_blocks"

    id = Column(String, primary_key=True, default=new_uuid)
    blocker_id = Column(String, index=True, nullable=False)
    blocked_id = Column(String, index=True, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class RefreshToken(Base):
    __tablename__ = "refresh_tokens"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, index=True, nullable=False)
    token = Column(String, unique=True, nullable=False)
    expires_at = Column(DateTime(timezone=True), nullable=False)
    revoked = Column(Boolean, default=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
