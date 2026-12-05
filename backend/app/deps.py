"""Dependency dùng chung: xác thực + phân trang."""
from fastapi import Depends, HTTPException
from fastapi.security import OAuth2PasswordBearer
from sqlalchemy.orm import Session

from app.database import get_db
from app.security import decode_token
from app.user_model import User

# tokenUrl chỉ để OpenAPI hiển thị; login thật là POST /v1/api/auth/login (JSON).
oauth2_scheme = OAuth2PasswordBearer(
    tokenUrl="/v1/api/auth/login", auto_error=False
)


def get_current_user(
    token: str | None = Depends(oauth2_scheme),
    db: Session = Depends(get_db),
) -> User:
    if not token:
        raise HTTPException(status_code=401, detail="Chưa đăng nhập")
    try:
        payload = decode_token(token)
    except Exception:
        raise HTTPException(status_code=401, detail="Token không hợp lệ")
    if payload.get("type") != "access":
        raise HTTPException(status_code=401, detail="Token không hợp lệ")
    user = db.get(User, payload.get("sub"))
    if user is None:
        raise HTTPException(status_code=401, detail="Người dùng không tồn tại")
    return user


def get_current_user_optional(
    token: str | None = Depends(oauth2_scheme),
    db: Session = Depends(get_db),
) -> User | None:
    if not token:
        return None
    try:
        payload = decode_token(token)
        if payload.get("type") != "access":
            return None
        return db.get(User, payload.get("sub"))
    except Exception:
        return None


def require_admin(
    current_user: User = Depends(get_current_user),
) -> User:
    """Chỉ tài khoản role == "admin" mới qua được.

    Dùng cho các endpoint quản trị demo (hiện chỉ có PATCH /places/{id}).
    DB cũ chưa có cột role thì init_db() đã thêm guard ALTER TABLE; phòng
    thủ thêm: role None coi như "user".
    """
    if (current_user.role or "user") != "admin":
        raise HTTPException(
            status_code=403, detail="Chỉ tài khoản admin mới được làm việc này"
        )
    return current_user


def pagination(skip: int = 0, limit: int = 20) -> tuple[int, int]:
    """skip/limit chuẩn cho mọi endpoint danh sách (limit tối đa 100)."""
    return max(skip, 0), min(max(limit, 1), 100)
