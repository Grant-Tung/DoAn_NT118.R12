"""SQLAlchemy engine + session. SQLite mặc định (file ondetour.db).

Các model của từng cụm nằm ở app/<cluster>_models.py và được import tập trung
ở app/models.py (bước tích hợp) để Base.metadata biết đủ bảng.
"""
from sqlalchemy import create_engine
from sqlalchemy.orm import DeclarativeBase, sessionmaker

from app.config import settings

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


def init_db() -> None:
    """Tạo toàn bộ bảng. Import mọi module model trước khi create_all."""
    import app.economy_models  # noqa: F401
    import app.user_model  # noqa: F401

    try:
        import app.models  # noqa: F401  (import tập trung các model cụm)
    except ImportError:
        pass
    Base.metadata.create_all(bind=engine)
