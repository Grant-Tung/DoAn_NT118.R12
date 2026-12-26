# Backend OnDetour (FastAPI) — image production.
# Build:  docker build -t ondetour-api .
# Chạy:    docker compose up -d   (xem docker-compose.yml)
# KHÔNG build được trên VM dev của Muse (không có docker) — kiểm chứng
# build lần đầu trên VPS/server deploy.
FROM python:3.13-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    APP_ENV=production

WORKDIR /app

# Cài dependency trước để tận dụng cache layer.
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Chạy bằng user không phải root.
RUN groupadd -r ondetour && useradd -r -g ondetour -d /app ondetour \
    && mkdir -p /app/data /app/uploads /app/backups \
    && chown -R ondetour:ondetour /app

COPY app/ ./app/
COPY scripts/ ./scripts/
COPY run.sh ./
# .env KHÔNG copy vào image — cấp qua env_file / environment khi chạy.

USER ondetour

EXPOSE 8000

# Healthcheck không cần curl (image slim không có): dùng python stdlib.
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=4)"

CMD ["sh", "-c", "python -m app.seed && uvicorn app.main:app --host 0.0.0.0 --port 8000"]
