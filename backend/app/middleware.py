"""Middleware production: security headers + rate limit cho endpoint auth.

Không thêm dependency ngoài (chỉ dùng Starlette/FastAPI có sẵn).
Rate limit là sliding-window trong bộ nhớ — đủ cho 1 instance; khi chạy
nhiều instance sau reverse proxy thì thay bằng Redis (ghi chú trong DEPLOY.md).
"""
import threading
import time

from fastapi.responses import JSONResponse
from starlette.middleware.base import BaseHTTPMiddleware

from app.config import settings

# Chỉ giới hạn các endpoint auth nhạy cảm (POST). GET /health và các
# endpoint khác không bị giới hạn.
AUTH_PATHS = frozenset({
    "/v1/api/auth/login",
    "/v1/api/auth/register",
    "/v1/api/auth/google",
    "/v1/api/auth/refresh",
})

_MAX_BUCKETS = 10_000  # chống đầy bộ nhớ khi bị quét IP.


class SecurityHeadersMiddleware(BaseHTTPMiddleware):
    """Thêm security headers cho mọi response.

    Không đặt Content-Security-Policy ở đây vì /docs (Swagger UI) cần
    inline script — chặn frame đã có X-Frame-Options: DENY.
    """

    async def dispatch(self, request, call_next):
        response = await call_next(request)
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["X-Frame-Options"] = "DENY"
        response.headers["Referrer-Policy"] = "strict-origin-when-cross-origin"
        response.headers["Permissions-Policy"] = (
            "camera=(), microphone=(), geolocation=()"
        )
        if request.url.path.startswith("/v1/api"):
            response.headers["Cache-Control"] = "no-store"
        return response


class AuthRateLimitMiddleware(BaseHTTPMiddleware):
    """Sliding-window rate limit cho endpoint auth.

    Key = (IP client, path). Giới hạn đọc từ settings MỖI request để test
    có thể monkeypatch. Trả 429 theo đúng envelope lỗi của app
    ({ok:false, error:{code, message}}) + header Retry-After.
    """

    def __init__(self, app):
        super().__init__(app)
        self._buckets: dict = {}
        self._lock = threading.Lock()

    def _client_ip(self, request) -> str:
        if settings.RATE_LIMIT_TRUST_PROXY:
            forwarded = request.headers.get("x-forwarded-for")
            if forwarded:
                return forwarded.split(",")[0].strip()
        if request.client is not None:
            return request.client.host
        return "unknown"

    def _check(self, key: tuple) -> int | None:
        """Trả về số giây phải chờ nếu vượt giới hạn, ngược lại None."""
        now = time.monotonic()
        window = settings.RATE_LIMIT_AUTH_WINDOW_SECONDS
        limit = settings.RATE_LIMIT_AUTH_PER_MINUTE
        with self._lock:
            stamps = [t for t in self._buckets.get(key, ()) if now - t < window]
            if len(stamps) >= limit:
                oldest = min(stamps) if stamps else now
                return max(1, int(window - (now - oldest)) + 1)
            stamps.append(now)
            self._buckets[key] = stamps
            if len(self._buckets) > _MAX_BUCKETS:
                # Phòng thủ chống đầy bộ nhớ: dọn các bucket đã hết hạn.
                self._buckets = {
                    k: [t for t in v if now - t < window]
                    for k, v in self._buckets.items()
                }
                self._buckets = {
                    k: v for k, v in self._buckets.items() if v
                }
            return None

    async def dispatch(self, request, call_next):
        if (
            settings.RATE_LIMIT_ENABLED
            and request.method == "POST"
            and request.url.path in AUTH_PATHS
        ):
            key = (self._client_ip(request), request.url.path)
            retry_after = self._check(key)
            if retry_after is not None:
                return JSONResponse(
                    status_code=429,
                    content={
                        "ok": False,
                        "error": {
                            "code": 429,
                            "message": "Quá nhiều lần thử, vui lòng thử lại sau",
                        },
                    },
                    headers={"Retry-After": str(retry_after)},
                )
        return await call_next(request)
