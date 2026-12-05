# Prompt build lại app OnDetour bằng Antigravity (Gemini Pro)

Model: Hydrogen (Medium) mặc định cho các phase build. Neon (High) CHỈ dùng 1 lần ở bước 0 để tạo 3 file md, và khi kẹt kiến trúc hoặc lỗi lặp lại (xem quy tắc leo thang ở cuối).
File đính kèm: VietDetour-Rebuild-Spec.docx (đọc trước) + VietDetour-UI-Resources-Catalog.docx (tra cứu khi cần).

---

Bạn là một lập trình viên Flutter. Nhiệm vụ: build lại app du lịch OnDetour (Flutter) từ đặc tả đính kèm, chạy được trên Android trước.

File đính kèm:
1. VietDetour-Rebuild-Spec.docx — đặc tả chính. ĐỌC HẾT file này trước khi viết code. Giữ đúng tên package/module/route/model/endpoint trong đặc tả.
2. VietDetour-UI-Resources-Catalog.docx — catalog tài nguyên miễn phí. CHỈ mở tra cứu khi cần làm từng màn (ví dụ làm màn Chat thì xem mục chat). Ưu tiên dùng lại đồ có sẵn trong catalog thay vì viết từ đầu: lấy Travenor (MIT) làm khung màn hình, flutter_chat_ui cho chat, flutter_map cho bản đồ (hoặc Mapbox nếu có token riêng), template/widget fluttertemplates.dev cho từng màn.

Stack: Flutter + Riverpod + go_router + Dio. Màu chính #10A3FE, nền tối #0A0F1D. Ngôn ngữ UI: tiếng Việt.

## Bước 0 — Tạo 3 file md ở gốc project (làm 1 lần duy nhất, trước khi code)
Từ 2 file docx, tạo 3 file:
1. ARCHITECTURE.md — bản đồ cấu trúc app, rút gọn từ đặc tả: cây thư mục Flutter, 48 module, kiến trúc clean-architecture + Riverpod + go_router, luồng dữ liệu, 192 endpoint chia theo nhóm, 332 model, các màn hình chính và màn nào dùng tài nguyên free nào.
2. AGENTS.md — luật bắt buộc agent tuân thủ mọi lần làm việc: đọc ARCHITECTURE.md + MEMORY.md trước khi code, làm theo đúng đặc tả, chỉ dùng đồ free, không tự bịa base URL hay API, chưa có backend thật thì dùng dữ liệu giả, làm từng phase, không viết lại từ đầu khi đã có code tái sử dụng.
3. MEMORY.md — nhật ký: đã làm xong gì, đang làm dở ở đâu, quyết định nào đã chốt, cái gì còn thiếu (ví dụ base URL), bước tiếp theo là gì. Sau mỗi phase phải tự cập nhật file này.
Quy tắc khi tạo 3 file: giữ nguyên tên endpoint/model/số liệu trong đặc tả, KHÔNG tự bịa. Chỗ nào đặc tả thiếu hoặc không chắc thì ghi rõ "chưa chắc — cần tra docx" thay vì đoán. File docx vẫn là nguồn chi tiết khi cần tra cứu sâu (tên endpoint, model, ảnh màn hình).

## Các phase build (đọc ARCHITECTURE.md + MEMORY.md trước mỗi buổi, chỉ mở docx khi cần chi tiết)
Quy tắc:
- Dữ liệu: dùng mock data khớp đúng model trong đặc tả, vì chưa có base URL API thật (đặc tả mục 12 đã ghi rõ). Tách lớp Dio riêng để sau này chỉ cần thay base URL là chạy với API thật, không sửa màn hình.
- KHÔNG dùng bất kỳ key/token nào ghi trong đặc tả (đó là key của app gốc). Mapbox/Google key để trống, cấu hình qua --dart-define hoặc file .env riêng.
- KHÔNG bịa thêm tính năng ngoài đặc tả. Chỗ nào đặc tả thiếu (ví dụ thứ tự tab bottom nav, màu từng màn hình) thì tự quyết theo ảnh chụp trong đặc tả, và ghi lại vào danh sách "Đã tự quyết" trong MEMORY.md để tôi duyệt.
- Code phải sạch: tách file theo feature như đặc tả mục 2, không nhét tất cả vào một file.
- Sau mỗi phase: cập nhật MEMORY.md (đã xong gì, đang dở đâu, bước tiếp theo), rồi báo cáo ngắn.

Làm theo 4 phase, làm xong 1 phase thì chạy `flutter analyze` và `flutter build apk --debug`, sửa hết lỗi rồi mới sang phase sau:
- Phase 1: khung app + go_router (3 nhánh) + theme sáng/tối + onboarding + đăng nhập/đăng ký (mock).
- Phase 2: Home/Map + Explore + Feed (đăng bài, like, comment — mock).
- Phase 3: Trip (6 tab, lịch trình, ngân sách, check-in) + Tracker + Quest.
- Phase 4: Marketplace + Ví + AI trip + Chat (chat thường + chat AI Pengoo mock).

Cuối cùng giao: code chạy được + hướng dẫn chạy + danh sách "Đã tự quyết" + danh sách còn thiếu (base URL API, key Mapbox/Google, logic server: tính sao, gợi ý AI, giá marketplace/PRO).

## Quy tắc leo thang model (đừng tự lặp lại vô ích)
- Làm bình thường bằng Hydrogen (Medium). Nếu một lỗi build lặp lại 2–3 lần không sửa được, hoặc gặp quyết định kiến trúc mà đặc tả không có, thì DỪNG lại, ghi rõ vấn đề vào MEMORY.md và báo cho tôi để chuyển sang Neon (High/Extra) xử lý bước đó — không tự thử mãi.
