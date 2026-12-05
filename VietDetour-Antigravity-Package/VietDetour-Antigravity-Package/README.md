# Gói làm việc với Antigravity — OnDetour / GoRoute

Ngày đóng gói: 05/12/2026. Tất cả file trong gói này đều là bản cuối cùng, đã kiểm chứng.

## Đưa cho agent Antigravity theo thứ tự này

**Bước 1 — Sửa UI/UX cho giống app thật (làm trước):**
1. `02-prompt-va-audit/prompt-fix-antigravity.md` — dán toàn bộ prompt này vào chat agent. Nó chứa đủ 18 chỗ cần sửa (4 nghiêm trọng trước), mỗi mục ghi rõ đang sai gì, app thật ra sao, file mẫu nào để copy theo.
2. `03-code-mau/goroute_fe-fixed-screens.zip` — giải nén ra, agent đọc bản mẫu đúng trong này (9 nhóm màn hình đã sửa, golden test 16/16 pass). Đừng làm lại từ đầu.
3. `02-prompt-va-audit/antigravity-audit.md` — bản audit chi tiết để đối chiếu (nếu agent hỏi căn cứ).
4. `01-doc-dac-ta/VietDetour-Rebuild-Spec.docx` — đặc tả đầy đủ (mục 13, 14, 14.7, 14.8 có 26 ảnh thật). Agent mở khi cần chi tiết giao diện.

**Bước 2 — Thay backend bằng bản đầy đủ:**
5. `03-code-mau/backend-full.zip` — giải nén đè vào thư mục `backend/` trong project. Chạy `pip install -r requirements.txt` rồi `./run.sh`. Tài khoản demo: `tung` / `demo1234`. Chi tiết trong `backend-full/README.md` (nằm trong zip).
6. `04-hop-dong-api/api-contract-draft.md` — hợp đồng API 180 endpoint. Lưu ý: mọi shape đều là SUY LUẬN, chưa kiểm chứng bằng traffic thật.

**Bước 3 — Đọc thêm khi cần (không cần đưa hết cùng lúc):**
- `01-doc-dac-ta/VietDetour-UI-Resources-Catalog.docx` — catalog tài nguyên UI miễn phí (tra cứu theo màn hình).
- `01-doc-dac-ta/analysis-notes.md` — ghi chú phân tích APK (endpoints, models).
- `05-thiet-ke-them/invite-and-split-design.md` — thiết kế mời bạn + chia tiền (có ví dụ tính tay).
- `05-thiet-ke-them/map-optimization.md` — tối ưu bản đồ (Goong free tier, clustering, cache tile).
- `05-thiet-ke-them/ui-templates-v2.md` — 47 nguồn template/repo/app miễn phí mới.
- `06-du-lieu/places-data/` — script kéo dữ liệu địa điểm thật: chạy `python3 fetch_places.py` TRÊN PC NÀY (không chạy được trên máy ảo — mạng chặn Overpass). Kết quả là file seed JSON 7 thành phố.
- `06-du-lieu/excel-demos/` — 3 file Excel lịch trình mẫu (Huế 3N2D, Hà Nội, Đà Lạt).
- `07-huong-dan/huong-dan-bat-traffic-api.md` — hướng dẫn bắt traffic trên điện thoại để lấy base URL API thật. Làm bước này khi rảnh — nó là chìa khóa để app gọi được server thật.

## Những gì KHÔNG có trong gói (và vì sao)

- File APK build sẵn: bản màn hình sửa chưa build được APK trên máy ảo (Gradle không tải plugin qua proxy). Build `flutter build apk --debug` trên PC này là được.
- Base URL API thật + key Mapbox/Google/Goong: chưa có — lấy base URL bằng cách bắt traffic (file hướng dẫn ở trên), key thì tự tạo tài khoản.
- Dữ liệu địa điểm seed (JSON 7 thành phố): chưa kéo được — chạy script ở `06-du-lieu/places-data/` trên PC này.

## Quy tắc agent phải nhớ (đã ghi trong prompt sửa)

- UI tiếng Việt; màu chính #10A3FE, nền tối #0A0F1D, accent hồng/đỏ; font Be Vietnam Pro.
- Trip detail đúng 4 tab (Lịch trình / Chi tiêu / Kỷ niệm / Ghi chú), không phải 6.
- Không dùng "+10 sao" cho check-in; không dùng "trừ 10 AI credits"; bỏ endpoint `/saved-places/toggle`.
- Không dùng key/token nào của app gốc. Chỗ nào đặc tả không nói rõ thì tự quyết và ghi vào MEMORY.md để người dùng duyệt.
