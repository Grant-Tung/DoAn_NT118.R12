# OnDetour (`goroute_fe`)

Bản rebuild bằng Flutter của app du lịch OnDetour (tên code gốc: GoRoute,
package `app.ondetour` v1.0.27) — khám phá địa điểm, lên lịch trình, chia chi
phí nhóm kiểu Splitwise, check-in nhận sao, chat với trợ lý AI Pengoo.

> Tài liệu kiến trúc đầy đủ xem `ARCHITECTURE.md`, luật làm việc cho agent xem
> `AGENTS.md`, nhật ký tiến độ xem `MEMORY.md`. Đặc tả chi tiết nằm trong
> `VietDetour-Antigravity-Package/01-doc-dac-ta/`.

## Trạng thái hiện tại

- **HEAD `main`: `8f45ff7`** (2026-12-05) — đợt sửa tổng theo báo cáo Antigravity
  (`da940a8` backend + `307bf3d` Flutter + `0f68092` sửa ảnh tour) rồi vòng gắn
  animation (`8f45ff7`). Đã push lên GitHub, working tree sạch.
- **Kiểm chứng trên VM (2026-12-05):** `flutter analyze` 0 lỗi / 0 warning
  (125 info, toàn deprecated `material.dart` có sẵn); `flutter test` **109/109
  passed**; backend pytest **372 passed** (1 warning anyio có sẵn).
- **Chưa kiểm chứng trên máy thật** (VM không build được APK): deep link thật,
  tile OSM, Ticket card Huế trên Feed, ví tổng hợp quyết toán, thread Pengoo,
  màn Passport, build APK với `compileSdk 37`. Xem checklist trong
  `~/workspace/vietdetour/prompt-test-sau-sua-all.md` (file ngoài repo).
- **Việc cần làm trên PC trước khi test:** `git pull`, chạy 1 lần
  `python -m app.seed --reset` trong `backend/` để dọn dòng quest trùng cũ
  trong DB thật, rồi build APK debug với
  `--dart-define=USE_MOCK_DATA=false --dart-define=API_BASE_URL=http://127.0.0.1:8000`.
- Mọi endpoint/shape API trong backend vẫn là **SUY LUẬN** cho tới khi bắt được
  traffic thật của app gốc (xem `~/workspace/vietdetour/huong-dan-bat-traffic-api.md`).

## Tech stack

- **Flutter** (Dart) + **Riverpod** (state) + **go_router** (điều hướng) + **dio** (HTTP)
- **Bản đồ:** `flutter_map` + OpenStreetMap (miễn phí, không cần token)
- **Backend:** Python + FastAPI + SQLite, JWT auth, 53 nhóm endpoint — xem `backend/`
- **Theme:** Light/Dark (`#0A0F1D` ở dark mode), font Be Vietnam Pro

> Mọi endpoint, method và shape API trong backend đều là **SUY LUẬN** từ
> phân tích tĩnh, chưa kiểm chứng bằng traffic thật của app gốc.

## Chạy app Flutter

Mặc định app chạy bằng **dữ liệu giả** (mock), không cần backend:

```bash
flutter pub get
flutter run
```

Chạy với backend thật trên máy (xem mục backend bên dưới):

```bash
flutter run \
  --dart-define=USE_MOCK_DATA=false \
  --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

Trên điện thoại Android thật, cần chuyển tiếp cổng 8000 từ máy sang điện
thoại trước khi chạy app:

```bash
adb reverse tcp:8000 tcp:8000
```

## Chạy backend (backend-full)

```bash
cd <thư-mục-repo>
python3 -m venv .venv
source .venv/bin/activate        # Windows: .venv\Scripts\activate
pip install -r backend/requirements.txt
cp backend/.env.example backend/.env   # rồi sửa SECRET_KEY trong .env
uvicorn app.main:app --app-dir backend --host 0.0.0.0 --port 8000
```

Backend tự đọc file `backend/.env` (qua `backend/app/config.py`), tự tạo +
seed database SQLite (`ondetour.db`) khi khởi động. Không commit file
`.env` thật (`.gitignore` đã chặn).

Chạy test backend:

```bash
python3 -m pytest backend/tests -q
```

### Tài khoản demo (backend-full trong repo này)

- Tài khoản: `tung` (đăng nhập bằng `tung` hoặc `tung@demo.local`)
- Mật khẩu: `demo1234`
- Dữ liệu seed: chuyến Huế 3N2D, 12 người, tổng 9.868.104 VND
  (822.342 VND/người, 4 khoản chi).

## Lưu ý về tương thích

Code Flutter đã chuẩn bị để tương thích cả backend-full lẫn JSON phẳng:
`DioClient` tự bóc envelope `{"ok": true, "data": ...}` khi gặp,
`ApiConfig.authLogin` là `/v1/api/auth/login` (backend-full).
