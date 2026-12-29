"""App FastAPI. Router của từng cụm được khai báo trong app/routers_registry.py
(bước tích hợp) — mỗi cụm chỉ cần xuất biến `router` (APIRouter) từ file của mình.

Production (Phase 3):
- lifespan: tạo bảng DB khi khởi động (init_db) — fail-fast nếu DB lỗi.
- Security headers + rate limit auth (app/middleware.py).
- CORS lấy từ settings (mặc định chỉ localhost; production liệt kê domain).
"""
import os
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles

from app.config import settings
from app.errors import register_exception_handlers
from app.middleware import AuthRateLimitMiddleware, SecurityHeadersMiddleware


@asynccontextmanager
async def lifespan(app: FastAPI):
    from app.admin_bootstrap import ensure_admin_user
    from app.database import SessionLocal, init_db

    init_db()  # tạo bảng nếu chưa có; lỗi DB thì app không khởi động được
    # Tài khoản admin demo: chỉ tạo khi APP_ENV != production và có đủ
    # ADMIN_USERNAME + ADMIN_PASSWORD trong .env (xem admin_bootstrap.py).
    db = SessionLocal()
    try:
        ensure_admin_user(db)
    finally:
        db.close()
    yield


def create_app() -> FastAPI:
    app = FastAPI(
        title="TravelPlanner API ", version="0.1.0", lifespan=lifespan
    )
    register_exception_handlers(app)
    app.add_middleware(SecurityHeadersMiddleware)
    app.add_middleware(AuthRateLimitMiddleware)
    # CORSMiddleware thêm cuối để nằm ngoài cùng: preflight OPTIONS được
    # trả lời trước khi chạm tới rate limit.
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.CORS_ORIGINS,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    @app.get("/health")
    def health():
        return {"ok": True, "service": "travelplanner-api", "version": "0.1.0"}

    try:
        from app.routers_registry import ROUTERS

        for router in ROUTERS:
            app.include_router(router)
    except ImportError:
        pass

    if os.path.isdir(settings.UPLOAD_DIR):
        app.mount("/uploads", StaticFiles(directory=settings.UPLOAD_DIR), name="uploads")
    return app


app = create_app()
