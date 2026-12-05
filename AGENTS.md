# AGENTS.md — Luật bắt buộc cho mọi Agent làm việc trên dự án OnDetour

1. **Đọc ngữ cảnh trước khi code**:
   - Luôn đọc `ARCHITECTURE.md` và `MEMORY.md` trước khi bắt đầu bất kỳ buổi làm việc hoặc phase nào.
   - Chỉ mở `VietDetour-Rebuild-Spec.docx` và `VietDetour-UI-Resources-Catalog.docx` khi cần tra cứu chi tiết (tên endpoint, model, text UI, mô tả ảnh chụp màn hình, link tài nguyên).

2. **Tuân thủ đặc tả & cấu trúc**:
   - Giữ đúng kiến trúc Clean Architecture theo feature (`application/`, `data/`, `presentation/`) + `core/` + `shared/`, sử dụng `flutter_riverpod`, `go_router`, `dio`.
   - Giữ đúng tên module, nhóm route, tên endpoint `/v1/api/...` và tên model trong đặc tả.
   - Không tự ý bịa thêm tính năng ngoài đặc tả. Chỗ nào đặc tả thiếu/chưa chắc (ví dụ thứ tự tab, mã màu phụ, field JSON) thì tự quyết hợp lý theo ảnh chụp trong mục 13–14 của spec và ghi rõ vào mục **"Đã tự quyết"** trong `MEMORY.md`.

3. **Chỉ dùng tài nguyên miễn phí & tôn trọng bản quyền**:
   - Ưu tiên tái sử dụng code/template từ `VietDetour-UI-Resources-Catalog.docx` (MIT, Apache-2.0, BSD-3-Clause, ISC, OFL). Không viết lại từ đầu những gì đã có template/package phù hợp.
   - Kiểm tra license trước khi dùng bất kỳ repo/package nào có ghi chú `CHƯA XÁC MINH` (ví dụ `pro_image_editor`, `dash_chat_2`). Không dùng code từ repo `AGPL-3.0` (`TREK`).
   - Giữ file `LICENSE` / `NOTICE` cho các thư viện mã nguồn mở được sử dụng.

4. **Bảo mật & Dữ liệu**:
   - **TUYỆT ĐỐI KHÔNG** sử dụng bất kỳ API key, Mapbox token, Google/Firebase key nào của app gốc. Cấu hình key qua `--dart-define` hoặc `.env` riêng (để trống mặc định).
   - **KHÔNG** tự bịa Base URL API thật. Vì chưa có backend thật, tách riêng lớp `DioClient` / `ApiClient` và dùng `MockDataSource` khớp đúng tên model trong đặc tả để sau này chỉ cần trỏ Base URL là chạy với API thật mà không sửa UI.

5. **Quy trình làm việc theo Phase & Kiểm thử**:
   - Build tuần tự theo 4 phase:
     - Phase 1: Khung app + `go_router` + theme sáng/tối + onboarding + auth (mock)
     - Phase 2: Home/Map + Explore + Feed (mock)
     - Phase 3: Trip (6 tab, lịch trình, ngân sách, check-in) + Tracker + Quest (mock)
     - Phase 4: Marketplace + Ví + AI trip + Chat (chat thường + AI Pengoo mock)
   - Xong mỗi phase bắt buộc chạy `flutter analyze` và `flutter build apk --debug`, sửa hết lỗi mới sang phase tiếp theo.
   - Cập nhật `MEMORY.md` sau mỗi phase.

6. **Quy tắc leo thang (Escalation)**:
   - Nếu một lỗi build lặp lại 2–3 lần không sửa được, hoặc gặp quyết định kiến trúc lớn mà đặc tả không có: **DỪNG lại**, ghi rõ vấn đề vào `MEMORY.md` và báo cáo cho người dùng để chuyển sang model **Neon (High/Extra)** xử lý.
