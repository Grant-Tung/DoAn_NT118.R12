"""Cấu hình qua biến môi trường. Không hardcode base URL hay key/token thật.

Mọi giá trị mặc định có ghi PLACEHOLDER đều là số tạm để chạy demo —
đặc tả không nêu số thật, phải đối chiếu traffic sau (xem README.md).
"""
import os
from pathlib import Path

_ENV_PATH = Path(__file__).resolve().parent.parent / ".env"
if _ENV_PATH.is_file():
    for _line in _ENV_PATH.read_text(encoding="utf-8").splitlines():
        _stripped = _line.strip()
        if not _stripped or _stripped.startswith("#") or "=" not in _stripped:
            continue
        _k, _v = _stripped.split("=", 1)
        os.environ.setdefault(_k.strip(), _v.strip())


class Settings:
    DATABASE_URL: str = os.environ.get("DATABASE_URL", "sqlite:///./ondetour.db")
    # DEV ONLY — đổi SECRET_KEY thật qua biến môi trường khi deploy.
    SECRET_KEY: str = os.environ.get("SECRET_KEY", "dev-secret-change-me")
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = int(
        os.environ.get("ACCESS_TOKEN_EXPIRE_MINUTES", "60")
    )
    REFRESH_TOKEN_EXPIRE_DAYS: int = int(
        os.environ.get("REFRESH_TOKEN_EXPIRE_DAYS", "30")
    )
    UPLOAD_DIR: str = os.environ.get("UPLOAD_DIR", "./uploads")
    MAX_UPLOAD_MB: int = int(os.environ.get("MAX_UPLOAD_MB", "10"))
    API_PREFIX: str = "/v1/api"
    # PLACEHOLDER: số sao tặng tài khoản mới (đặc tả không nêu).
    STARTER_STARS: int = int(os.environ.get("STARTER_STARS", "50"))
    # Phí mở trip mới: 10 sao (theo đặc tả mục 11 — đã kiểm chứng từ ảnh/chuỗi).
    TRIP_CREATE_STAR_COST: int = 10
    # Tối đa 50 sao/ngày từ check-in (theo đặc tả mục 11).
    DAILY_STAR_CAP: int = 50
    # Đã tự quyết vòng trước: tạm đặt cost = 0 (không trừ credit AI trip) cho tới khi bắt traffic thật.
    AI_TRIP_CREDIT_COST: int = int(os.environ.get("AI_TRIP_CREDIT_COST", "0"))
    # Không dùng '*' khi allow_credentials=True (trình duyệt sẽ chặn).
    # Mặc định chỉ cho origin local dùng để dev.
    CORS_ORIGINS: list = os.environ.get(
        "CORS_ORIGINS",
        "http://127.0.0.1:8000,http://localhost:8000,"
        "http://127.0.0.1:3000,http://localhost:3000",
    ).split(",")


settings = Settings()
