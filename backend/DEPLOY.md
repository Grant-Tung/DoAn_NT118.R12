# Deploy backend OnDetour lên production

> Trạng thái API: toàn bộ shape là SUY LUẬN, chưa đối chiếu traffic thật.
> Bản production này chạy được với app Flutter hiện tại; khi có traffic thật
> thì chỉnh DTO theo shape thật (xem README.md).

## 0. Chuẩn bị

- Server: Ubuntu 22.04/24.04, 1 vCPU / 1 GB RAM trở lên, đã mở cổng 80/443.
- Domain (vd `api.onestudy.id.vn`) trỏ về IP server — cần cho HTTPS.
- File `.env` KHÔNG commit: luôn tạo trên server từ `.env.example`.

## 1. Deploy bằng Docker (khuyên dùng)

```bash
# Trên server:
sudo apt update && sudo apt install -y docker.io docker-compose-plugin git
git clone git@github.com:Grant-Tung/clone-ondetour.git   # hoặc copy thư mục backend-prod/
cd clone-ondetour/backend        # sau khi merge backend-prod/ vào repo
cp .env.example .env
```

Điền `.env` (bắt buộc):

```bash
# Tạo key ngẫu nhiên 64 ký tự hex:
openssl rand -hex 32
# rồi sửa trong .env:
APP_ENV=production
SECRET_KEY=<dán key vừa tạo>
CORS_ORIGINS=https://<domain-frontend-của-bạn>   # vd https://onestudy.id.vn
# GOOGLE_CLIENT_ID=xxx.apps.googleusercontent.com   # nếu dùng đăng nhập Google
```

Chạy:

```bash
docker compose up -d --build
docker compose exec api python -m app.seed   # lần đầu: tạo dữ liệu demo
curl http://127.0.0.1:8000/health        # phải trả {"ok": true, ...}
docker compose logs -f api
```

Kiểm tra nhanh bằng tài khoản demo:

```bash
curl -X POST http://127.0.0.1:8000/v1/api/auth/login \
  -H 'Content-Type: application/json' \
  -d '{"email":"tung@demo.local","password":"demo1234"}'
```

## 2. Deploy không dùng Docker (systemd)

```bash
sudo apt install -y python3.13 python3.13-venv git
git clone <repo> && cd backend
python3 -m venv venv && ./venv/bin/pip install -r requirements.txt
cp .env.example .env   # điền SECRET_KEY như mục 1
./venv/bin/python -m app.seed
```

Tạo service `/etc/systemd/system/ondetour-api.service`:

```ini
[Unit]
Description=OnDetour API
After=network.target

[Service]
User=www-data
WorkingDirectory=/opt/ondetour/backend
EnvironmentFile=/opt/ondetour/backend/.env
ExecStart=/opt/ondetour/backend/venv/bin/uvicorn app.main:app --host 127.0.0.1 --port 8000
Restart=always

[Install]
WantedBy=multi-user.target
```

```bash
sudo systemctl daemon-reload && sudo systemctl enable --now ondetour-api
```

## 3. Nginx + HTTPS (cho cả 2 cách)

```nginx
server {
    listen 443 ssl;
    server_name api.<domain-cua-ban>;
    ssl_certificate     /etc/letsencrypt/live/api.<domain-cua-ban>/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/api.<domain-cua-ban>/privkey.pem;

    client_max_body_size 12m;
    location / {
        proxy_pass http://127.0.0.1:8000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

Lấy chứng chỉ: `sudo certbot --nginx -d api.<domain-cua-ban>`.

Lưu ý: chỉ đặt `RATE_LIMIT_TRUST_PROXY=true` trong `.env` khi đã chạy sau
nginx do mình quản lý (để rate limit đọc IP thật từ X-Forwarded-For).

## 4. Backup / restore

```bash
# Backup tay:
./scripts/backup_db.sh                 # lưu vào backups/app-YYYYmmdd-HHMMSS.db
# Backup tự động 2h sáng mỗi ngày (crontab):
#   0 2 * * * cd /opt/ondetour/backend && ./scripts/backup_db.sh >> /var/log/ondetour-backup.log 2>&1

# Restore (DỪNG server/container trước):
docker compose stop api                # hoặc: sudo systemctl stop ondetour-api
python scripts/backup_db.py --restore backups/app-20261205-170000.db --yes
docker compose start api               # hoặc: sudo systemctl start ondetour-api
```

## 5. Render / Railway (nếu không dùng VPS)

- **Render (Web Service, Python):** Build Command `pip install -r requirements.txt`,
  Start Command `uvicorn app.main:app --host 0.0.0.0 --port $PORT`.
  Thêm Persistent Disk mount tại `/app/data` (nếu không, DB SQLite sẽ mất khi
  deploy lại). Đặt biến môi trường trong dashboard: `APP_ENV=production`,
  `SECRET_KEY` (Generate), `DATABASE_URL=sqlite:///./data/app.db`,
  `CORS_ORIGINS=https://<domain-frontend>`, `GOOGLE_CLIENT_ID` (nếu có).
  Chạy seed 1 lần bằng Render Shell: `python -m app.seed`.
- **Railway:** tương tự — Start Command như trên, thêm Volume mount tại
  `/app/data`, đặt biến môi trường trong dashboard. Railway cấp `PORT` động
  nên start command phải dùng `$PORT`.
- Lưu ý chung: rate limit hiện tại lưu trong bộ nhớ từng instance — chạy 1
  instance thì đúng; chạy nhiều instance thì cần Redis (chưa làm — xem mục 6).

## 6. Giới hạn đã biết (chưa làm trong đợt này)

- Rate limit là sliding-window trong bộ nhớ (1 instance). Multi-instance cần
  Redis — chưa implement.
- `/auth/google` chỉ verify thật khi có `GOOGLE_CLIENT_ID`; chưa có thì
  production trả 503.
- DB mặc định là SQLite file — đủ cho demo/lượng nhỏ; lượng lớn thì chuyển
  PostgreSQL bằng cách đổi `DATABASE_URL` (cần `psycopg2` — chưa có trong
  requirements).
- API shapes là SUY LUẬN — sau khi bắt được traffic thật, chỉnh DTO + chạy
  lại toàn bộ pytest trước khi deploy lại.
