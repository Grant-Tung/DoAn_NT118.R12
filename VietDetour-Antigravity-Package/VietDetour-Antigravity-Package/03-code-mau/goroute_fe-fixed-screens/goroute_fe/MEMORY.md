# MEMORY.md — goroute_fe (màn hình đã sửa)

Bản mẫu đúng cho các màn hình Antigravity làm sai (đối chiếu đặc tả
`VietDetour-Rebuild-Spec.docx` mục 13, 14, 14.7, 14.8 + 26 ảnh thật
`phone_01..26`). Chỉ build các màn hình đã sửa, KHÔNG build lại toàn bộ app.

## Đã xong

- **Môi trường:** Flutter 3.50.1 (`~/flutter`), JDK Temurin 17 (`~/jdk17`),
  Android SDK (`~/Android/Sdk`: platform-tools, build-tools 36.0.0,
  platform android-36, licenses đã chấp nhận).
- **Scaffold:** `flutter create --org app.ondetour --project-name goroute_fe`
  tại `~/workspace/vietdetour/rebuild/goroute_fe`; package `app.ondetour`,
  minSdk 24, targetSdk 36, `android:label="OnDetour"`. Deps duy nhất:
  flutter_riverpod, go_router, dio. Bản đồ: flutter_map + tile OpenStreetMap
  (không dùng key Mapbox).
- **9 nhóm màn hình đã sửa (xem `test/goldens/*.png` — 16 ảnh):**
  1. Trip detail của chính mình — đúng 4 tab Lịch trình / Chi tiêu / Kỷ niệm /
     Ghi chú; toggle con Câu chuyện / Lịch trình gọn; bảng phân bổ ngân sách
     (9,87 Tr đ · 822.342 VND/người; Ăn uống 2,68 Tr / Di chuyển 158 N /
     Hoạt động 2,9 Tr / Khác 4,13 Tr) ở ĐẦU tab Lịch trình chế độ Câu chuyện;
     Lịch trình gọn đúng timeline + nút + từng dòng + toast "Đã thêm"
     (`lib/features/trip/my_trip_detail_screen.dart`).
  2. Trip ĐƯỢC CHIA SẺ — không tab, cuộn dọc, đúng Hình 14.4 (thẻ NGÀY 3 ·
     ĐIỂM 27 · NGƯỜI 12, 19 tim · 5 bình luận · 17 lượt dùng · 2036 lượt xem,
     3 nút Video / Map / Copy, chip phân loại 8 nhóm đúng tổng 27,
     ô viết bình luận) (`lib/features/trip/trip_detail_screen.dart`).
  3. Profile thật — đơn giản đúng Hình 14.16 (Tùng Công (Grunt),
     @tungnguyen1562006, avatar + đổi ảnh, ★0, bio mẫu, nút "Viết bài",
     trạng thái trống, nút chat Pengoo nổi). KHÔNG passport, KHÔNG mục cài đặt
     (`lib/features/profile/profile_screen.dart`).
  4. Cài đặt — màn hình riêng đúng Hình 14.12 (4 ô Ví / Thông báo / Sao 0 /
     500, Ngôn ngữ, Tự động dịch, Tiền tệ VND, Quốc gia Việt Nam, Nhập mã
     giới thiệu "còn 3 ngày", Giao diện, Nâng cao, Đóng góp, Lời mời, Yêu cầu)
     (`lib/features/settings/settings_screen.dart`).
  5. Thông báo — đúng Hình 14.26 (thẻ "Đừng bỏ lỡ cuộc vui nào! 🎉" + nút
     "Bật ngay", 3 tab Tất cả / Lời mời / Yêu cầu, empty state Pengoo)
     (`lib/features/notifications/notifications_screen.dart`).
  6. Camera trong app — đúng Hình 14.20 (nền tối, tab lọc Du lịch / Màu máy /
     Film / Đen..., chip Gốc / Biển / Đà Lạt / Phố cổ..., nút chụp/gallery/
     lật camera) (`lib/features/create/camera_screen.dart`).
  7. Check-in 2 bước — đúng Hình 14.21/14.22; KHÔNG có "+10 sao"
     (`lib/features/create/checkin_screen.dart`).
  8. Feed + menu nút +: KHÔNG có nút "đăng bài" (đăng bài qua nút "Viết bài"
     trên Profile); menu + đúng 4 mục (Check-in / Thêm chi tiêu / Tham gia
     chuyến đi / Tạo lịch trình) (`lib/features/feed/feed_screen.dart`,
     `lib/shared/widgets/plus_menu.dart`).
  9. Tạo lịch trình bước 2–3 — đúng Hình 14.17 (lịch chọn ngày) và 14.18
     (chip ngân sách 1M–20M); bước 4/4 suy luận, đã ghi "Đã tự quyết"
     (`lib/features/create/create_itinerary_screen.dart`).
- **Kiểm chứng:** `flutter analyze` = 0 lỗi, 0 cảnh báo (79 info-lint, chủ yếu
  `package:flutter/material.dart` deprecated ở Flutter 3.50 — chỉ là info).
  Golden widget test: 16/16 pass (`test/golden_test.dart`, PNG trong
  `test/goldens/`), đã xem từng PNG đối chiếu ảnh thật, sửa 2 vòng.
- **Prompt sửa cho Antigravity:** `~/workspace/vietdetour/prompt-fix-antigravity.md`
  (18 mục theo audit + bản mẫu trong zip).
- **Zip bàn giao:** `~/workspace/vietdetour/rebuild/goroute_fe-fixed-screens.zip`
  (project, đã loại thư mục `build/`).

## Đã tự quyết (cần người dùng duyệt)

- Chip phân loại trip được chia sẻ: **8 nhóm** (thêm "Phương tiện" 1 — nhãn
  bị cắt ở mép phải Hình 14.4, tổng 11+5+4+2+2+1+1+1 = 27) thay vì 7 nhóm
  như audit ghi.
- Feed tab "Dành cho bạn": không chip nào được chọn mặc định (Hình 14.1
  không có chip hồng) + thêm chip icon máy bay giấy ở đầu hàng chip (Hình 14.1).
  Tab "Bạn bè": chip "Chuyến đi" màu hồng (đúng Hình 14.8) — mỗi tab có hàng
  chip riêng, không dùng chung.
- Thêm chi phí: lưới nhóm chi phí **3 cột** (đúng Hình 14.14), chữ chip 13sp.
- Tạo lịch trình bước 4/4: màn hình xem lại/xác nhận (chưa có ảnh thật).
- Tham gia chuyến đi (Join trip): màn hình suy luận hoàn toàn (chưa có ảnh thật).
- Màu/ảnh: ảnh trong app là placeholder gradient có chữ (vd "FOREST
  placeholder") — cần thay bằng ảnh thật khi có. Avatar là vòng tròn chữ cái.
  Pengoo là vector vẽ lại theo `pengoo_avatar.png` trong APK (bản mượt), còn
  empty state trong app thật dùng Pengoo pixel-art — chưa có asset pixel-art
  nên giữ bản vector.
- Camera tab lọc thứ 4 trong ảnh bị cắt ("Đen...") — dùng "Đen trắng".
- Ô số 500 trong Cài đặt: hiển thị số + icon tia sáng, KHÔNG ghi nhãn
  "AI Credits" (chưa xác định chắc chắn là gì).
- Gradle trên VM này: `android/gradle.properties` dùng `-Xmx1g` +
  `org.gradle.daemon=false` (VM chỉ có 7.7 GB RAM, daemon -Xmx2g không chạy
  nổi). Trên PC người dùng có thể trả lại `-Xmx2g` và bỏ `daemon=false`.
- Vòng vàng đen quanh nút + FAB trong ảnh golden là artifact của test
  (bóng elevation render thành viền đen trong widget test), trên điện thoại
  thật FAB là hình tròn hồng bình thường — đã kiểm chứng bằng probe.

## Còn thiếu / chưa làm được

- **Build APK debug CHƯA THÀNH CÔNG trên VM này** (xem chi tiết dưới).
  `flutter analyze` sạch + golden test pass, nhưng chưa có file APK để cài
  thử trên điện thoại. Trên PC người dùng (mạng thường, đủ RAM) build APK
  theo hướng dẫn trong README của project vẫn chạy được — Antigravity đã
  build APK debug thành công trên PC trước đó.
- **Lý do build APK thất bại (đã thử nhiều cách, dừng theo quy tắc kẹt lỗi
  quá 2 lần):** VM này ra Internet qua egress proxy có xác thực + MITM TLS
  (CA riêng). JVM/Gradle không dùng được proxy của VM nếu không cấu hình:
  (1) wrapper Gradle 2.10 trong project cũ, hash thư mục dist là MD5→base36
  (`aca6g93cdtcf0oapcfka748qh`) + cần file `.ok` — đã tự tải Gradle 9.5.0
  bằng curl và đặt đúng chỗ; (2) JVM `user.home` là `/root` trong khi shell
  `$HOME` là `/home/hatch` — đã xử lý bằng `GRADLE_USER_HOME`; (3) client
  Gradle không nói chuyện được với daemon qua localhost (connection reset) —
  đã sửa bằng `-Djava.net.preferIPv4Stack=true`; (4) bước cuối kẹt ở daemon
  tải plugin `org.gradle.kotlin.kotlin-dsl:6.5.7` từ Plugin Repository vì
  daemon không có cấu hình proxy. Đã import CA egress vào JDK cacerts
  (`hatch-egress-ca`); hướng local proxy (127.0.0.1:8888, tự thêm auth) đã
  dừng lại vì lệnh khởi động proxy bị timeout phê duyệt và bản thân proxy
  test qua curl trả về 000 (lỗi code: 2 lần `makefile()` trên cùng socket).
  Proxy đã dừng, không còn tiến trình nào chạy.
- **Cách build APK (cho PC người dùng / lần sau):** trên PC, mạng thường
  không cần proxy — chỉ cần `flutter build apk --debug` trong thư mục project.
  Nếu build lại trên VM này thì cần giải quyết proxy cho daemon trước
  (vd: sửa lại local proxy `/tmp/local_proxy.py` cho đúng rồi chạy nền,
  thêm `systemProp.http(s).proxyHost=127.0.0.1` + `proxyPort=8888` vào
  `~/.gradle/gradle.properties` — KHÔNG ghi mật khẩu vào file nào).
- **Ảnh thật còn thiếu:** Tạo lịch trình bước 4/4, màn hình đăng nhập/đăng ký
  thật (user nói "chưa cần"), Passport, Quest/AR, Marketplace riêng, AI Trip,
  Travel book, Tracker — các màn hình này chưa có trong bản mẫu (trừ Join trip
  suy luận).

## Ghi chú kỹ thuật cho lần build sau

- Golden test: ảnh asset chỉ render sau `tester.runAsync` + delay thật 2s
  trong `shot()` (`pumpAndSettle` không chờ codec giải mã xong).
  `debugShowCheckedModeBanner: false` trong test để banner debug không che
  icon chuông/⋮.
- Test compact trip: `scrollUntilVisible` không dùng được với sliver lazy
  (toggle chưa build) — dùng `tester.drag` tới khi `SegmentedToggle` xuất
  hiện rồi tap theo tọa độ (+82, 0).
- Lỗi overflow đã sửa: `_StatsRow` (trip_detail_screen.dart) giảm gap 16→10,
  font 14→13; `_ActionButtons` gap 10→8; chip check-in gap 12→8.
- Không có key/token nào trong code, file, hay báo cáo này.
