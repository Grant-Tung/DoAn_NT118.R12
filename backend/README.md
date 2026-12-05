# Backend đầy đủ — OnDetour / GoRoute (bản rebuild)

> **Trạng thái: BẢN NHÁP — toàn bộ shape API là SUY LUẬN theo
> `../api-contract-draft.md`, chưa kiểm chứng bằng traffic thật.**
> Đừng coi bất kỳ tên field JSON, method hay logic nào ở đây là đúng cho tới
> khi đối chiếu với traffic bắt từ app gốc (xem `../huong-dan-bat-traffic-api.md`).

Backend FastAPI + SQLite, viết lại đầy đủ 53 nhóm endpoint trong hợp đồng
(180 endpoint), thay cho backend MVP chỉ phủ ~11–14%.

## Chạy nhanh

```bash
python3 -m venv venv
./venv/bin/pip install -r requirements.txt
./venv/bin/python -m app.seed      # tạo DB + dữ liệu mẫu (trip Huế, Hà Nội, Hồ Hoàn Kiếm...)
./run.sh                           # http://127.0.0.1:8000  (docs: /docs)
```

Kiểm tra:

```bash
./venv/bin/pytest -q               # 350 test + test production — toàn bộ phải pass
curl http://127.0.0.1:8000/health
```

### Dữ liệu mẫu (seed)

`python -m app.seed` tạo 12 user (mật khẩu demo: `demo1234`), 17 địa điểm,
3 món ăn, 2 hoạt động, 3 trip (Huế 3N2D 12 người — tổng chi tiêu 9.868.104 VND,
chia đều 822.342 VND/người; Quảng Trị 4 ngày; Hà Nội 10–24/12/2026), 4 check-in
đã xác thực, 2 post, 2 review, 2 city story, 1 quest, 1 event. Chạy lại sẽ
bỏ qua (đã seed rồi); `--reset` để xóa dữ liệu demo cũ rồi seed lại.
Tài khoản chính: `tung` / `demo1234` (Tùng Công (Grunt), @tungnguyen1562006).
DB mặc định là file `./data/app.db` (bền vững, còn nguyên sau khi restart);
backup bằng `python scripts/backup_db.py` (xem `DEPLOY.md`).

### Production (Phase 3 — bản backend-prod)

- `APP_ENV=production` bắt buộc `SECRET_KEY` từ biến môi trường, >= 32 ký tự
  (thiếu/ngắn -> app fail-fast khi khởi động). Tạo key bằng `openssl rand -hex 32`.
- Security headers mọi response (nosniff, DENY frame, Referrer-Policy...),
  `Cache-Control: no-store` cho `/v1/api/*`.
- Rate limit sliding-window cho endpoint auth (mặc định 10 lần/phút/IP),
  quá giới hạn trả 429 + `Retry-After`. Cấu hình qua `RATE_LIMIT_*` trong `.env`.
- `/auth/google` verify id_token thật qua Google tokeninfo khi có
  `GOOGLE_CLIENT_ID`; chưa cấu hình thì production trả 503 (không tin
  id_token/email do client tự khai như bản MOCK cũ).
- Deploy: `Dockerfile` + `docker-compose.yml` + hướng dẫn từng bước trong
  `DEPLOY.md` (VPS Docker/systemd, nginx + HTTPS, Render/Railway, backup/restore).
- Test production: `tests/test_production.py` (SECRET_KEY fail-fast, CORS,
  security headers, rate limit, Google verify, seed idempotent + bền vững).

### Kiểm chứng đã chạy (2026-12-05)

- **pytest toàn bộ: 350 passed, 0 failed** (chạy ~3,5 phút, chủ yếu do bcrypt).
- **Smoke test bằng curl/urllib trên uvicorn thật (port 8001, bản copy DB):
  18/18 PASS** — đăng ký → đăng nhập → ví khởi đầu 50 sao → tạo trip trừ
  đúng 10 sao → thêm chi tiêu → quyết toán → check-in camera + xác thực
  +5 sao (ví 45) → tham gia trip bằng mã `HUE3N2` (mã sai → 404) → quyết
  toán trip Huế: đúng **11 giao dịch, tổng 7.243.068 VND** → passport của
  `tung`: `provinces=["Hà Nội"]`, `stamps=1` → GET place Hồ Hoàn Kiếm
  rating 4.7. Script smoke: `/tmp/smoke_test.py` (không commit vào repo).
- **Bug tìm được nhờ smoke test (đã sửa):** giao dịch starter +50 lúc đăng
  ký bị tính vào hạn mức 50 sao/ngày nên user mới không nhận được sao
  check-in trong ngày đầu. Đã sửa `_earned_today()` trong
  `app/services_stars.py` (loại `reason="starter"` khỏi hạn mức) + thêm
  test hồi quy trong `tests/test_health.py`.

## Cấu trúc

```
app/
  main.py            FastAPI app (gắn router qua routers_registry.py)
  config.py          Cấu hình qua biến môi trường (.env)
  database.py        SQLAlchemy engine/session (SQLite data/app.db)
  security.py        bcrypt + JWT (PyJWT)
  deps.py            get_current_user / phân trang
  envelope.py        Envelope response {"ok": true, "data": ...} (SUY LUẬN)
  errors.py          Exception handler chuẩn
  user_model.py      User, UserSettings, UserBlock, RefreshToken
  economy_models.py  StarWallet, StarTransaction, AiCreditWallet, AiCreditTransaction
  services_stars.py  Cộng/trừ sao (giới hạn 50 sao/ngày), AI credits
  notify.py          Helper tạo thông báo (phòng thủ)
  *_models.py        Model SQLAlchemy từng cụm (auth_users, trips_places,
                     feed_checkins, money, commerce_ai, system)
  schemas_*.py       Schema Pydantic từng cụm (camelCase JSON)
  routers/           Router FastAPI từng cụm (prefix /v1/api/...):
                     auth_users, trips_places, feed_checkins, money,
                     commerce_ai, system
  routers_registry.py  Danh sách ROUTERS gắn vào app
  models.py          Import tất cả model (đăng ký bảng)
  seed.py            Dữ liệu mẫu từ số liệu thật trong đặc tả
                     (python -m app.seed; mật khẩu demo: demo1234)
tests/               pytest từng cụm — 350 test (conftest: DB :memory: + auth helper)
                     + tests/test_production.py (cấu hình, bảo mật, seed bền vững)
CONVENTIONS.md       Quy ước bắt buộc cho mọi cụm (đọc trước khi sửa code)
```

## Ráp vào project Antigravity (ngày mai)

1. Copy toàn bộ thư mục này đè lên thư mục `backend/` trong project Flutter
   (`goroute_fe/backend/`), giữ nguyên file `backend/.venv` cũ thì xóa đi
   rồi tạo lại venv theo hướng dẫn trên (project dùng Python 3.13, Windows).
2. Chạy:
   ```powershell
   backend\.venv\Scripts\uvicorn.exe app.main:app --app-dir backend --host 0.0.0.0 --port 8000
   adb reverse tcp:8000 tcp:8000
   ```
3. Build/cài app Flutter với:
   ```
   --dart-define=USE_MOCK_DATA=false --dart-define=API_BASE_URL=http://127.0.0.1:8000
   ```
4. Lưu ý: endpoint `/saved-places/toggle` của MVP cũ đã BỎ (tên sai) — sửa
   `RemoteExploreRepository` phía Flutter sang `/saved-places` +
   `/saved-places/remove` (xem audit mục 16). Client `Remote*Repository`
   vẫn viết theo shape cũ của MVP — khi có traffic thật phải viết lại DTO
   theo shape thật, không giữ shape suy luận này.

## Những gì còn suy luận / chưa kiểm chứng (đọc trước khi dùng)

- Base URL API thật chưa biết (host `onestudy.id.vn` probe 404 ở `/v1/api/`).
- Tên field JSON, method HTTP, envelope, phân trang: toàn bộ là suy luận.
- Công thức thưởng sao check-in theo mức xác thực: dùng bảng PLACEHOLDER
  (`services_stars.py`), chỉ chắc chắn giới hạn 50 sao/ngày + phí mở trip 10 sao.
- Chi phí AI trip: `AI_TRIP_CREDIT_COST` mặc định 0 (PLACEHOLDER — đã tự quyết
  không trừ credit cho tới khi bắt traffic thật).
- Số sao tặng tài khoản mới: `STARTER_STARS` mặc định 50 (PLACEHOLDER).
- Goong / thời tiết / AI Pengoo / AI trip / quét hóa đơn: MOCK dữ liệu xác định,
  chưa có key thật, chưa gọi dịch vụ ngoài nào.
- Số 500 ở màn Cài đặt: chưa xác định có phải AI credits không — không ghi nhãn
  cứng trong code.
