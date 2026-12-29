"""Cấu hình qua biến môi trường. Không hardcode base URL hay key/token thật.

Mọi giá trị mặc định có ghi MẶC ĐỊNH DEMO đều là số tạm để chạy demo —
thiết kế không nêu số thật, phải đối chiếu dữ liệu sau (xem README.md).

Quy tắc production (Phase 3):
- ``APP_ENV=production`` bắt buộc ``SECRET_KEY`` từ biến môi trường, dài
  tối thiểu 32 ký tự — thiếu hoặc ngắn thì app fail-fast ngay khi khởi
  động (raise ở import). Ở dev/test, key yếu chỉ cảnh báo qua log.
- ``DATABASE_URL`` mặc định là file SQLite ``./data/app.db`` (dữ liệu bền
  vững). KHÔNG dùng ``:memory:`` cho app runtime (chỉ test mới dùng).
- ``CORS_ORIGINS`` mặc định chỉ localhost/127.0.0.1. Không bao giờ dùng
  ``*`` kèm ``allow_credentials=True`` ở production.
"""
import logging
import os
from pathlib import Path

logger = logging.getLogger(__name__)

_ENV_PATH = Path(__file__).resolve().parent.parent / ".env"
if _ENV_PATH.is_file():
    for _line in _ENV_PATH.read_text(encoding="utf-8").splitlines():
        _stripped = _line.strip()
        if not _stripped or _stripped.startswith("#") or "=" not in _stripped:
            continue
        _k, _v = _stripped.split("=", 1)
        os.environ.setdefault(_k.strip(), _v.strip())

DEV_SECRET_KEY = "dev-secret-change-me"  # CHỈ dùng cho dev/test local.
MIN_SECRET_KEY_LEN = 32


def validate_secret_key(key: str | None, env: str) -> None:
    """Fail-fast cho SECRET_KEY yếu.

    Production: thiếu hoặc ngắn hơn 32 ký tự -> raise ValueError (app
    không được khởi động). Dev/test: chỉ cảnh báo, vẫn cho chạy.
    """
    if not key:
        if env == "production":
            raise ValueError(
                "SECRET_KEY chưa được đặt — đặt biến môi trường SECRET_KEY "
                "(chuỗi ngẫu nhiên >= 32 ký tự) trước khi chạy production."
            )
        logger.warning(
            "SECRET_KEY chưa được đặt, đang dùng key dev mặc định "
            "(chỉ dùng cho dev local, KHÔNG dùng cho production)."
        )
        return
    if len(key) < MIN_SECRET_KEY_LEN:
        if env == "production":
            raise ValueError(
                f"SECRET_KEY quá ngắn ({len(key)} ký tự) — production yêu cầu "
                f">= {MIN_SECRET_KEY_LEN} ký tự ngẫu nhiên."
            )
        logger.warning(
            "SECRET_KEY chỉ dài %d ký tự (< %d) — chỉ chấp nhận được ở dev "
            "local, KHÔNG dùng cho production.",
            len(key), MIN_SECRET_KEY_LEN,
        )


def _parse_origins(raw: str) -> list:
    seen: list = []
    for item in raw.split(","):
        item = item.strip()
        if item and item not in seen:
            seen.append(item)
    return seen


class Settings:
    APP_ENV: str = os.environ.get("APP_ENV", "development").strip().lower()
    if APP_ENV == "prod":
        APP_ENV = "production"

    DATABASE_URL: str = os.environ.get(
        "DATABASE_URL", "sqlite:///./data/app.db"
    )
    # SECRET_KEY: production bắt buộc lấy từ env + đủ dài (fail-fast ở dưới).
    _secret_from_env: str | None = os.environ.get("SECRET_KEY")
    SECRET_KEY: str = _secret_from_env or DEV_SECRET_KEY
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
    # MẶC ĐỊNH DEMO: số sao tặng tài khoản mới (thiết kế không nêu).
    STARTER_STARS: int = int(os.environ.get("STARTER_STARS", "50"))
    # Phí mở trip mới: 10 sao (theo thiết kế mục 11 — đã kiểm chứng từ ảnh/chuỗi).
    TRIP_CREATE_STAR_COST: int = 10
    # Tối đa 50 sao/ngày từ check-in (theo thiết kế mục 11).
    DAILY_STAR_CAP: int = 50
    # Đã tự quyết vòng trước: tạm đặt cost = 0 (không trừ credit AI trip) cho tới khi bắt dữ liệu thật.
    AI_TRIP_CREDIT_COST: int = int(os.environ.get("AI_TRIP_CREDIT_COST", "0"))
    # Không dùng '*' khi allow_credentials=True (trình duyệt sẽ chặn).
    # Mặc định chỉ cho origin local dùng để dev.
    CORS_ORIGINS: list = _parse_origins(os.environ.get(
        "CORS_ORIGINS",
        "http://127.0.0.1:8000,http://localhost:8000,"
        "http://127.0.0.1:3000,http://localhost:3000",
    ))
    # Google login: chỉ verify thật khi có GOOGLE_CLIENT_ID. Chưa có thì
    # production trả 503 ở /auth/google, dev/test giữ hành vi MOCK cũ.
    GOOGLE_CLIENT_ID: str = os.environ.get("GOOGLE_CLIENT_ID", "").strip()
    # Rate limit cho endpoint auth (xem app/middleware.py).
    RATE_LIMIT_ENABLED: bool = os.environ.get(
        "RATE_LIMIT_ENABLED", "true"
    ).strip().lower() in ("1", "true", "yes", "on")
    RATE_LIMIT_AUTH_PER_MINUTE: int = int(
        os.environ.get("RATE_LIMIT_AUTH_PER_MINUTE", "10")
    )
    RATE_LIMIT_AUTH_WINDOW_SECONDS: int = int(
        os.environ.get("RATE_LIMIT_AUTH_WINDOW_SECONDS", "60")
    )
    # Chỉ tin X-Forwarded-For khi chạy sau reverse proxy do mình quản lý.
    RATE_LIMIT_TRUST_PROXY: bool = os.environ.get(
        "RATE_LIMIT_TRUST_PROXY", "false"
    ).strip().lower() in ("1", "true", "yes", "on")


settings = Settings()

# Fail-fast ngay khi import ở production; ở dev chỉ cảnh báo (xem hàm trên).
validate_secret_key(
    Settings._secret_from_env, settings.APP_ENV
)
if "*" in settings.CORS_ORIGINS and settings.APP_ENV == "production":
    raise ValueError(
        "CORS_ORIGINS chứa '*' — không dùng được với allow_credentials=True "
        "ở production. Liệt kê domain cụ thể."
    )
if "*" in settings.CORS_ORIGINS:
    logger.warning(
        "CORS_ORIGINS chứa '*' — trình duyệt sẽ chặn khi allow_credentials=True."
    )
