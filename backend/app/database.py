"""SQLAlchemy engine + session. SQLite mặc định (file ./data/app.db).

Production: DB là FILE bền vững (tạo thư mục chứa nếu chưa có) + tạo bảng
khi app khởi động (lifespan trong app/main.py gọi init_db()). Test vẫn
dùng sqlite :memory: qua fixture riêng (tests/conftest.py).

Các model của từng cụm nằm ở app/<cluster>_models.py và được import tập trung
ở app/models.py (bước tích hợp) để Base.metadata biết đủ bảng.
"""
from pathlib import Path

from sqlalchemy import create_engine
from sqlalchemy.orm import DeclarativeBase, sessionmaker

from app.config import settings


def _ensure_sqlite_dir(database_url: str) -> None:
    """Tạo thư mục chứa file SQLite (vd ./data/) nếu chưa có.

    Bỏ qua :memory: và URL không phải file SQLite.
    """
    if not database_url.startswith("sqlite:///"):
        return
    path = database_url[len("sqlite:///"):]
    if not path or path == ":memory:":
        return
    parent = Path(path).expanduser().parent
    parent.mkdir(parents=True, exist_ok=True)


_ensure_sqlite_dir(settings.DATABASE_URL)
_connect_args = (
    {"check_same_thread": False} if settings.DATABASE_URL.startswith("sqlite") else {}
)
engine = create_engine(settings.DATABASE_URL, connect_args=_connect_args)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)


class Base(DeclarativeBase):
    pass


def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()


def _ensure_user_role_column() -> None:
    """Guard cho DB SQLite đã tồn tại từ trước (vd DB thật trên PC user):
    thêm cột users.role nếu chưa có, để code mới không vỡ với lỗi
    "no such column". DB mới tạo bằng create_all đã có cột này nên
    guard không làm gì. Chỉ áp dụng cho SQLite (PostgreSQL dùng
    migration riêng khi deploy thật).
    """
    if not settings.DATABASE_URL.startswith("sqlite"):
        return
    from sqlalchemy import text

    with engine.connect() as conn:
        cols = [
            row[1]
            for row in conn.execute(
                text("PRAGMA table_info(users)")
            ).fetchall()
        ]
        if "role" not in cols:
            conn.execute(
                text("ALTER TABLE users ADD COLUMN role VARCHAR DEFAULT 'user'")
            )
            conn.commit()


def init_db() -> None:
    """Tạo toàn bộ bảng. Import mọi module model trước khi create_all."""
    import app.economy_models  # noqa: F401
    import app.user_model  # noqa: F401

    try:
        import app.models  # noqa: F401  (import tập trung các model cụm)
    except ImportError:
        pass
    Base.metadata.create_all(bind=engine)
    _ensure_user_role_column()
