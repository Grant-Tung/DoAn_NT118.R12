"""Tạo tài khoản admin demo/dev từ biến môi trường — KHÔNG seed mặc định.

Chỉ chạy khi ``APP_ENV`` != production VÀ có đủ cả ``ADMIN_USERNAME`` +
``ADMIN_PASSWORD`` (>= 8 ký tự) trong biến môi trường (đặt trong ``.env``).
Production không bao giờ tự tạo admin. Không có mật khẩu mặc định, không
ghi mật khẩu vào log, không seed admin vào dữ liệu demo mặc định.

Tài khoản này chỉ có thêm 1 quyền so với user thường: sửa mô tả + ảnh
địa điểm (``PATCH /v1/api/places/{id}`` — xem ``app/deps.py``:
``require_admin``). Không đụng tới user khác, tiền hay quyết toán.

Đọc ``os.environ`` trực tiếp lúc gọi hàm (không đọc ``settings`` đã
chụp lúc import) để test có thể đổi env bằng monkeypatch.
"""
import logging
import os

from sqlalchemy.orm import Session

from app.security import hash_password
from app.user_model import User

logger = logging.getLogger(__name__)

MIN_ADMIN_PASSWORD_LEN = 8


def ensure_admin_user(db: Session) -> User | None:
    """Tạo tài khoản admin demo nếu đủ điều kiện, trả về user vừa tạo.

    Trả ``None`` (không tạo gì) khi: đang chạy production, thiếu
    ``ADMIN_USERNAME``/``ADMIN_PASSWORD``, mật khẩu ngắn hơn 8 ký tự,
    hoặc đã có user trùng username (không đổi mật khẩu/role lặng lẽ).
    """
    env = os.environ.get("APP_ENV", "development").strip().lower()
    if env in ("production", "prod"):
        return None
    username = (os.environ.get("ADMIN_USERNAME") or "").strip()
    password = os.environ.get("ADMIN_PASSWORD") or ""
    if not username or not password:
        return None
    if len(password) < MIN_ADMIN_PASSWORD_LEN:
        logger.warning(
            "ADMIN_PASSWORD quá ngắn (< %d ký tự) — bỏ qua tạo tài khoản admin.",
            MIN_ADMIN_PASSWORD_LEN,
        )
        return None
    existing = db.query(User).filter(User.username == username).first()
    if existing is not None:
        return None
    email = (os.environ.get("ADMIN_EMAIL") or "").strip()
    user = User(
        username=username,
        email=email or f"{username}@admin.local",
        display_name=username,
        password_hash=hash_password(password),
        role="admin",
    )
    db.add(user)
    db.commit()
    db.refresh(user)
    logger.info(
        "Đã tạo tài khoản admin demo '%s' (chỉ dùng cho demo/dev).",
        username,
    )
    return user
