"""App FastAPI. Router của từng cụm được khai báo trong app/routers_registry.py
(bước tích hợp) — mỗi cụm chỉ cần xuất biến `router` (APIRouter) từ file của mình.
"""
import os

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles

from app.config import settings
from app.errors import register_exception_handlers


def create_app() -> FastAPI:
    app = FastAPI(title="OnDetour API (rebuild)", version="0.1.0")
    register_exception_handlers(app)
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.CORS_ORIGINS,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    @app.get("/health")
    def health():
        return {"ok": True, "service": "ondetour-api", "version": "0.1.0"}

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
