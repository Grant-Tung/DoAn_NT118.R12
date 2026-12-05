# MEMORY.md — Nhật ký tiến độ dự án OnDetour

## 1. Trạng thái hiện tại
- **Bước 0**: Hoàn thành (`ARCHITECTURE.md`, `AGENTS.md`, `MEMORY.md`).
- **Phase 1–4**: Hoàn thành (`flutter analyze` không lỗi, `flutter test` pass, `flutter build apk --debug` thành công).
- **Backend MVP (`backend/`)**: Hoàn thành FastAPI + SQLite (`ondetour.db`) + JWT Auth + Splitwise quyết toán + Check-in 50 sao/ngày + nối `Remote*Repository` (`pytest` 4/4 pass).
- **Đợt sửa UI/UX theo Audit 18 mục (`goroute_fe-fixed-screens.zip` & `VietDetour-Rebuild-Spec.docx` mục 14.7–14.8)**: Đã hoàn thành toàn bộ sửa UI/UX và giữ nguyên Clean Architecture + Riverpod + `Mock/RemoteRepository` + hỗ trợ Light/Dark mode (`#0A0F1D`).

## 2. Đã làm xong
- Khởi tạo project Flutter `goroute_fe` (`org: app.ondetour`, Android `minSdk 24`, `android:label="OnDetour"`).
- Assets & Theme:
  - Bundle `BeVietnamPro` font TTF + ảnh placeholder trong `assets/images/placeholders/` vào `pubspec.yaml`.
  - Cài thêm `camera` (`^0.12.2`) + `image_picker` (`^1.2.4`), bật quyền `CAMERA` và location trong `AndroidManifest.xml`.
  - Cập nhật `AppColors` & `AppTheme`: giữ màu chính `#10A3FE`, accent hồng `#FF3B6B`, nền sáng `#EAF3FB` / `#F5F5F9` / trắng khớp ảnh thật, đồng thời map đầy đủ sang Dark Mode (`#0A0F1D`, `#121A2F`, `#19233D`).
  - Dùng chung `SkyBackground`, `SegmentedToggle`, `CircleIconButton`, `AppFilterChip`, `FilterChipRow`, `RatingText`, `SubRatingRow`, `AuthorAvatar` trong `lib/shared/widgets/`.
- **Các mục đã sửa theo Audit (1–17):**
  1. **My Trip Detail (`lib/features/trip_detail/presentation/trip_detail_screen.dart`)**: đúng **4 tab** `Lịch trình / Chi tiêu / Kỷ niệm / Ghi chú` (Hình 14.19), bỏ tab Tổng quan / Ngân sách / Thành viên / Ảnh; giữ toggle `Câu chuyện / Lịch trình gọn` và nút `+` hồng tròn.
  2. **Phân bổ ngân sách**: chuyển `_BudgetCard` (4 nhóm `Ăn uống / Di chuyển / Hoạt động / Khác` + tổng `9,87 Tr đ · 822.342 VND / người`) vào **đầu tab Lịch trình chế độ Câu chuyện** (Hình 14.5).
  3. **Shared Trip Detail (`lib/features/trip_detail/presentation/shared_trip_screen.dart`)**: tách thành màn hình riêng (`/shared-trip/:id`), **không tab**, cuộn dọc đúng Hình 14.4 (`NGÀY 3 · ĐIỂM 27 · NGƯỜI 12 · MỖI NGƯỜI 822 N đ`, 19 tim · 5 bình luận · 17 lượt dùng · 2036 lượt xem, Video/Map/Copy hồng, 8 chip phân loại tổng 27, ô bình luận ghim dưới).
  4. **Tách Profile & Settings**:
     - `lib/features/profile/presentation/profile_screen.dart`: đơn giản đúng Hình 14.16 (tên, `@handle`, avatar + đổi ảnh, `★0`, bio, nút **`Viết bài`**, empty state Pengoo, chat Pengoo nổi; xóa Passport `18/34 tỉnh` và phần Cài đặt).
     - `lib/features/profile/presentation/settings_screen.dart`: màn hình riêng đúng Hình 14.12 (4 ô `Ví / Thông báo / ★0 / 500`, `Tùy chọn`, `Hoạt động của bạn` gồm cả lối vào `Chuyến đi của tôi`, `Tracker`, `Quest Truy Tìm`, `Marketplace`).
  5. **Notifications (`lib/features/notifications/presentation/notifications_screen.dart`)**: màn hình Thông báo mới đúng Hình 14.26 (thẻ `"Đừng bỏ lỡ cuộc vui nào! 🎉"` + nút `"Bật ngay"`, 3 tab `Tất cả / Lời mời / Yêu cầu`, empty state Pengoo), nối với các nút chuông và ô Thông báo trong Cài đặt.
  6. **Camera trong app (`lib/features/checkin/presentation/camera_screen.dart`)**: gắn plugin `camera` + `image_picker` thật; khi tắt/thiếu quyền hiện đúng màn hình Hình 14.20 (`"Quyền camera đang tắt. Bật trong Cài đặt, hoặc chọn ảnh từ thư viện."`), có tab bộ lọc (`Du lịch / Màu máy / Film / Đen trắng`), chip lọc (`Gốc / Biển / Đà Lạt / Phố cổ`), chụp, thư viện, đổi camera.
  7. **Check-in (`lib/features/checkin/presentation/checkin_screen.dart`)**: làm lại 2 bước đúng Hình 14.21–14.22, **bỏ `+10 sao`** (10 sao là phí mở trip mới), hiển thị đúng quy tắc `"Sao thưởng theo mức xác thực, tối đa 50 sao/ngày"`.
  8. **Đăng bài qua Profile**: bỏ nút `"Đăng bài"` khỏi `FeedScreen`, đăng bài đi qua nút `"Viết bài"` trên `ProfileScreen`; menu nút `+` (`shell_scaffold.dart`) giữ đúng 4 mục.
  9. **Ô số 500 & sao 0**: hiển thị đúng icon tia sáng `✨` + số `500` không gắn nhãn `"AI Credits"` như fact trong `SettingsScreen` và `WalletScreen` (chưa xác định — chờ đối chiếu API `/me/ai-credits`).
  10. **Bố trí Feed, Home/Map & Explore**:
      - Tab 1 (`/home`) = `FeedScreen` (`Dành cho bạn` | `Bạn bè`, Hình 14.1 & 14.8) + `PostDetailScreen` (`/home/post/:id`, Hình 14.2).
      - Tab 2 (`/map`) = `MapScreen` (Hình 14.9: bỏ lời chào theo giờ, bỏ style Địa hình, bản đồ sáng + bottom sheet `"Khuya rồi, ăn gì đây?"` + `"Điểm đến quanh Hà Nội"`), mở sang `ExploreScreen` (`/map/explore`, Hình 14.10: `"Đặc sản Hà Nội có gì ngon?"` + `"Hoạt động quanh Hà Nội"` + nút `"Bản đồ"`).
  11. **Tạo lịch trình 4 bước (`lib/features/trip_detail/presentation/create_trip_screen.dart`)**: đủ Bước 1/4 chọn nhiều điểm đến `1 → 2 → 3` (Hình 14.15), Bước 2/4 lịch tháng 12/2026 (Hình 14.17), Bước 3/4 tiền tệ `₫ VND` + 5 chip nhanh `1M..20M VND` (Hình 14.18), Bước 4/4 xem lại.
  12. **Chi tiết địa điểm (`lib/features/explore/presentation/place_detail_screen.dart`)**: bổ sung đầy đủ theo Hình 14.23–14.25 (`Tên gốc: Hồ Hoàn Kiếm`, `Có trong 154 lịch trình >`, gallery, mô tả + `Xem thêm`, `Bản đồ` & `Bài viết` thu gọn, `Tour & Hoạt động` giá VND, nút `Check-in` viền đứt, đánh giá + ảnh, bottom sheet `Lưu hoặc thêm`, nút `+` hồng).
  13. **Auth (`lib/features/auth/presentation/auth_screen.dart`)**: bỏ form email, chỉ giữ Google + Apple + `"Bỏ qua đăng nhập"`. Backend giữ nguyên `/v1/api/auth` & `/v1/api/auth/register` (app tạm chưa gọi — chờ capture traffic).
  14. **Feed (`lib/features/feed/presentation/feed_screen.dart`)**: bỏ hẳn thẻ thời tiết và City Stories khỏi Feed.
  15. **AI Trip**: bỏ chữ `(-10 AI credits)` khỏi `ai_trip_screen.dart`; đặt `cost = 0` trong `backend/app/main.py` và cập nhật `test_api.py` (`remainingCredits == 500`).
  16. **Endpoint `/saved-places/*`**: bỏ `/saved-places/toggle`, đổi `ApiConfig`, `RemoteExploreRepository`, và `backend/app/main.py` sang `/v1/api/saved-places/overview`, `/v1/api/saved-places/recent`, `/v1/api/saved-places/remove`, và `POST /v1/api/saved-places`.
  17. **Cập nhật `MEMORY.md`**: cập nhật đầy đủ các mục đã sửa, đã tự quyết, còn thiếu và bước tiếp theo thật sự.

## 3. Môi trường
- Flutter SDK tại `D:\flutter\bin\flutter.bat` (**Flutter 3.47.9**, **Dart 3.13.7**).
- `kotlin.incremental=false` trong `android/gradle.properties`.
- Đã thêm `VietDetour-Antigravity-Package/**` vào `exclude` trong `analysis_options.yaml` để `flutter analyze` không quét nhầm code mẫu bên ngoài.

## 4. Đã tự quyết (cần người dùng duyệt)
- **Kiến trúc tích hợp bản mẫu**: Giữ Clean Architecture (`application/`, `data/`, `presentation/`) + `flutter_riverpod` + `Mock/RemoteRepository` + `backend/`, đưa UI/UX và số liệu chuẩn từ `goroute_fe-fixed-screens.zip` vào các repository & widget thay vì thay bằng `StatefulWidget` tĩnh.
- **Điều hướng Shell & Bottom Nav**: `StatefulShellRoute.indexedStack` với 4 nhánh (`Feed /home`, `Map /map` <-> `Explore /map/explore`, `Chat /chat`, `Profile /profile` -> `Settings /profile/settings`) + nút `+` hồng mở overlay 4 mục (`Check-in`, `Thêm chi tiêu`, `Tham gia chuyến đi`, `Tạo lịch trình`).
- **Tách Shared Trip vs My Trip**: Route `/shared-trip/:id` (`SharedTripDetailScreen`, không tab) tách khỏi `/trips/:id` (`TripDetailScreen`, 4 tab).
- **Chip phân loại trip chia sẻ**: 8 nhóm (`11 Nhà hàng, 5 Điểm tham quan, 4 Tâm linh, 2 Thiên nhiên, 2 Mua sắm, 1 Phương tiện, 1 Khách sạn, 1 Giải trí` = 27).
- **Ô số `500` trong Cài đặt & Ví**: hiển thị `✨ 500`, không gắn nhãn `"AI Credits"` (chưa xác định — chờ đối chiếu `/v1/api/me/ai-credits`).
- **AI Trip credit cost**: tạm đặt `cost = 0` phía backend (chờ traffic thật xác nhận giá AI Trip).
- **Endpoint lưu địa điểm**: đặc tả chỉ có `/saved-places/overview`, `/saved-places/recent`, `/saved-places/remove` nên tạm dùng `POST /v1/api/saved-places` cho hành động lưu mới (chờ capture traffic thật).
- **Bước 4/4 Tạo lịch trình ("Xem lại") & Join Trip**: suy luận hợp lý (chưa có ảnh thật).
- **Lối vào Tracker & Quest**: dời vào mục `"Hoạt động của bạn"` trong `SettingsScreen` (Hình 14.12), bỏ hàng nút khỏi Home. Bỏ nút chuyển map style `"Địa hình"` để giữ bản đồ sáng như app thật.
- **Camera filter tab thứ 4**: đặt `"Đen trắng"` (trên ảnh Hình 14.20 bị cắt `"Đen..."`).
- **Dark Mode**: ưu tiên đúng bảng màu sáng như ảnh chụp thật trước và map sang Dark Mode (`#0A0F1D`, `#121A2F`, `#19233D`) qua helper trong `AppColors`.
- **Ô chọn `"Chuyến đi *"` trong Thêm chi phí (từ menu `+` chung)**: Vì form thật (Hình 14.14) không hiển thị ô chọn chuyến đi nên **Đã tự quyết** áp dụng 2 trường hợp: mở từ trong một chuyến đi (tab `Chi tiêu` hoặc nút `+` của chuyến đi đó) thì gắn thẳng vào chuyến đi đó và giữ nguyên form không có ô chọn; mở từ menu `+` chung thì hiện thêm ô chọn `"Chuyến đi *"` ở đầu form (mặc định chọn chuyến đang diễn ra / sắp tới gần ngày hôm nay nhất, cho phép đổi; nếu chưa có chuyến đi nào thì hiện lời nhắc tạo chuyến đi trước). Chờ kiểm chứng lại bằng app thật khi capture luồng thực tế.
- **Hiển thị danh sách chuyến đi ngay trên tab Hồ sơ**: Hiện toàn bộ danh sách `Chuyến đi của bạn` (bao gồm cả chuyến mẫu `Huế 3N2D 2026` và các chuyến mới tạo sau bước 4/4) ngay bên dưới nút `"Viết bài"` trên `ProfileScreen`, kèm chuyển thẳng sang `/trips/:id` (4 tab) sau khi tạo lịch trình xong.
- **Ảnh demo vòng cải thiện frontend (05/12)**: thêm 41 ảnh miễn phí (Unsplash/Pexels/Wikimedia/Openverse, xem `assets/images/ATTRIBUTION.md`) vào `assets/images/places|food|people|feed/`, hằng số `AppImages`, widget `AppImage`/`AppAvatar` (fallback placeholder + shimmer). Mock mở rộng: 13 địa điểm, 8 món ăn, 7 bài feed, 3 chuyến đi, 6 sản phẩm marketplace — mỗi item có ảnh riêng, không lặp ảnh kề nhau.
- **Ảnh đại diện tự gán (chưa có ảnh thật của người dùng)**: avatar tác giả/bạn bè/thành viên gán từ 8 ảnh chân dung miễn phí theo tên (vd Nhu Ngoc Nguyen → woman3, kimdidau → woman2, Matchaa → man3); avatar tài khoản demo `tung` trên Profile và ô nhập bình luận dùng ảnh man2. Bài feed chia sẻ chuyến đi không render lại ảnh đầu trong `_PostImages` (đã có thumb trong `SharedTripCard`).
- **Mục 13 — 2 TextField trong `auth_screen.dart` là sheet demo, KHÔNG phải form email công khai**: 2 ô (`"Tài khoản hoặc email"` + `"Mật khẩu"`) nằm trong `_openDemoLoginSheet`, điền sẵn `tung/demo1234` để test backend-full trên máy thật — GIỮ NGUYÊN, chỉ sửa comment đầu file cho đúng. `AuthNotifier.login()` → `AuthRepository.loginWithEmail()` là đường gọi duy nhất của login email; backend `/auth` vẫn giữ để chờ traffic. Lưu ý: nút "Tiếp tục với Apple" hiện đang gọi `_googleLogin` (lỗi có sẵn, chưa sửa trong vòng này).
- **Mục 18 — kiểm tra 05/12 (chỉ kiểm tra, không build mới)**: Travel book vẫn CHƯA tồn tại trong repo (grep 0 kết quả `travel book`/`TravelBook`/`sách ảnh`, không có xuất PDF); style bản đồ `"Địa hình"` đã không còn (map chỉ còn 1 lớp OSM); Tracker chỉ có màn UI mock ghi GPS (timer, không có data layer); Quest chỉ có trắc nghiệm + nút QR mock, AR chưa làm; Marketplace đủ tầng (provider/model/repository/screen, mock 6 item); AI Trip có màn + mock `generateAiTrip` (cost 0); Join trip có màn + mock `joinByCode`.

## 5. Còn thiếu (chờ backend / traffic thật / ảnh thật)
- **Base URL API thật & Traffic thật**: Chưa capture traffic từ app gốc để lấy Base URL, format `api_envelope`, schema JSON thật của 332 model, và kiểm chứng đăng nhập email.
- **API Keys / Tokens**: `MAPBOX_ACCESS_TOKEN`, `google_api_key`, Firebase config riêng, Goong API key (hiện dùng `flutter_map` + OpenStreetMap miễn phí).
- **Tính năng/màn hình chưa có hoặc thiếu ảnh thật**:
  - **Travel book** (mục 4.12 đặc tả): chưa làm.
  - **Quest AR** (`QuestArMarker/Object/Clip`): chưa làm phần AR (chỉ có trắc nghiệm + QR mock).
  - **Passport**: đã xóa bản mock `18/34 tỉnh` từ ảnh Play Store khỏi Profile; chờ ảnh thật của Passport mới làm lại.
  - Ảnh thật còn thiếu: Bước 4/4 Tạo lịch trình, Đăng nhập/Đăng ký thật, Join trip, Tracker đang ghi, AI Trip, Marketplace riêng, chỉnh sửa hồ sơ.

## 6. Kiểm thử máy thật Android (`PKB110` / `VSSCU8UKMFFMXOLB`) — Đã hoàn tất
- **Cài đặt & xác minh APK (`app.ondetour.goroute_fe`)**: đã cài `build\app\outputs\flutter-apk\app-debug.apk` qua ADB (`Success`), chạy kiểm tra trực quan từng màn hình đối chiếu ảnh thật mục 14, 14.7, 14.8 và bản mẫu zip.
- **Các lỗi UI phát hiện trên máy thật và đã sửa xong**:
  1. `lib/features/trip_detail/presentation/trip_detail_screen.dart`: `_HeroHeader` trước đó đặt thanh 4 tab với `bottom: -24` ngoài vùng hit-test của `Stack` khiến chạm vào tab `Chi tiêu`, `Kỷ niệm`, `Ghi chú` không ăn; đã sửa sang `SizedBox(height: 314)` + `bottom: 0` (4 tab chuyển mượt) và thu gọn `_BudgetCard` / `_SplitRow` tránh xuống dòng.
  2. `lib/features/trip_detail/presentation/shared_trip_screen.dart`: sửa `_budgetRow` bị xuống dòng/dính chữ `"Di chuyển158 N đ"` và tối ưu subtitle tác giả `"cùng 11 người · đăng 21 thg 6"` trên thẻ vé.
  3. `lib/features/explore/presentation/place_detail_screen.dart`: sửa lỗi `OVERFLOWED BY 4.8 PIXELS` ở dòng giá + rating thẻ `Tour & Hoạt động` và tối ưu chiều rộng app bar sticky.
  4. `lib/shared/widgets/app_ui_widgets.dart`: giảm padding ngang `AppFilterChip` (`14 -> 11.5`) để chip `"Hỏi Pengoo"` hiển thị trọn vẹn trong `MapScreen`.
  5. `lib/features/budget/presentation/add_expense_screen.dart`: đổi nhãn `"Chia với *"` tránh dấu `*` rớt dòng đơn lẻ.
- **Lệnh kiểm chứng đợt 1 (trên máy thật `VSSCU8UKMFFMXOLB`)**: `flutter analyze` (`No issues found!`), `flutter test` (`2 passed`), `flutter build apk --debug`, đã cài lại và chụp xác nhận trên `VSSCU8UKMFFMXOLB` (`Feed`, `Bạn bè`, `Thông báo`, `Map` sáng/tối, `Khám phá`, `Chi tiết địa điểm`, `Chuyến đi của tôi` 4 tab, `Shared Trip`, `Profile`, `Cài đặt` sáng/tối, `Ví`, `Menu +`, `Check-in` 2 bước + camera thật, `Tạo lịch trình` 4 bước, `Thêm chi phí`, `Trò chuyện`).
- **Lệnh kiểm chứng sau đợt cập nhật luồng tạo chuyến đi → Hồ sơ & Thêm chi phí 2 trường hợp**: `flutter analyze` (`No issues found!`), `flutter test` (`5 passed`), `flutter build apk --debug` (`Built build\app\outputs\flutter-apk\app-debug.apk`, `127.7s`). Chưa cài lên điện thoại ở đợt cập nhật này vì thiết bị `VSSCU8UKMFFMXOLB` đã rút cáp (`adb devices` trống).

## 7. Tích hợp `backend-full` & kiểm chứng `USE_MOCK_DATA=false`
- **Thay backend đầy đủ**: Đã chép đè toàn bộ từ `03-code-mau/backend-full/backend-full/` sang `backend/` (53 nhóm endpoint / 180 endpoint, SQLite `ondetour.db`). Lưu ý: **mọi endpoint, method và shape API theo `04-hop-dong-api/api-contract-draft.md` đều là SUY LUẬN, chưa kiểm chứng bằng traffic thật.**
- **Cấu hình & sửa `backend/`**:
  - Sinh `SECRET_KEY` ngẫu nhiên 64 ký tự vào `backend/.env` (tránh cảnh báo PyJWT dev key 20 byte).
  - Đặt `AI_TRIP_CREDIT_COST=0` trong `.env` và `backend/app/config.py` (kèm tự đọc `.env`), sửa [test_commerce_ai.py](file:///d:/clone%20Ondetour/backend/tests/test_commerce_ai.py) xác nhận không trừ AI credit khi tạo AI Trip (vẫn giữ test 402 qua `monkeypatch`).
  - `pytest -q` đạt **350 passed, 0 failed**.
- **Căn chỉnh Flutter phía `Remote*Repository` cho khớp `backend-full` (backend mới là chuẩn)**:
  - `lib/core/network/dio_client.dart`: tự unwrap envelope `{"ok": true, "data": ...}` trong interceptor `onResponse`.
  - `lib/core/config/api_config.dart`: sửa `/v1/api/auth` → `/v1/api/auth/login`, bổ sung `/v1/api/personal-expenses`, `/v1/api/personal-expenses/budget`, `/v1/api/ai-trips/eligibility`, `/v1/api/ai-trip-generations`, `/v1/api/users`.
  - `lib/features/auth/data/auth_repository.dart` & `presentation/auth_screen.dart`: thêm sheet đăng nhập tài khoản demo (`tung` → `tung@demo.local` / `demo1234`), sửa payload Google auth (`idToken`), đọc thêm số dư sao & AI credits từ `/v1/api/me/stars` và `/v1/api/me/ai-credits`.
  - `lib/features/trip_detail/data/trip_repository.dart` & `presentation/trip_detail_screen.dart`: ghép chi tiết chuyến (`/trips/:id`), chi phí (`/personal-expenses?tripId=...`), ví (`/wallet`), AI Trip (`POST /ai-trip-generations`), bổ sung thẻ tổng kết `9.868.104đ` / `822.342đ/người · 4 khoản chi` ở tab `Chi tiêu` (và chỉnh `e4` mock lên `4.130.104đ` cho đồng bộ).
  - `lib/features/explore/data/explore_models.dart`, `explore_repository.dart`, `feed/data/feed_repository.dart`, `chat/data/chat_repository.dart`, `marketplace/data/marketplace_repository.dart`: khớp endpoint & field `backend-full` (`/places`, `/saved-places` + `/saved-places/remove` + `/saved-places/recent`, `/feed/for-your`, `AssistantThreadOut`, `ActivityOut.priceMinor`, `CartOut.items`).
- **Kiểm chứng live trên `uvicorn` (`http://127.0.0.1:8000`)**:
  - Script kiểm chứng HTTP trực tiếp & test Flutter `test/live_backend_e2e_test.dart` với `--dart-define=USE_MOCK_DATA=false --dart-define=API_BASE_URL=http://127.0.0.1:8000` pass hoàn toàn: đăng nhập `tung / demo1234`, AI Trip `cost = 0` (`5 -> 5` credits), `/saved-places/overview` + `/recent` + `POST /saved-places` + `/remove`, và mở chuyến Huế tab `Chi tiêu` hiển thị đúng **`9.868.104đ`** (**`822.342đ/người`**), **4 khoản chi**.

## 8. Bước tiếp theo
- Người dùng duyệt các mục trong **"Đã tự quyết"** ở trên; nếu muốn test trực tiếp APK live trên PKB110 thì cắm lại cáp USB, chạy `adb reverse tcp:8000 tcp:8000` và build/install với `--dart-define=USE_MOCK_DATA=false --dart-define=API_BASE_URL=http://127.0.0.1:8000`.
- Khi có môi trường capture traffic từ app gốc: bắt traffic API thật để xác nhận Base URL, JSON schema 332 model, endpoint `/auth/*`, `/saved-places/*`, giá AI Trip / PRO / Marketplace, rồi cập nhật lại DTO chính thức.

## 9. Vòng sửa của Muse (rebase lên backend-full, 2026-12-05)
- Xóa 5 file chết (`home_screen.dart`, `feed_section.dart`, 3 placeholder screen).
- `DioClient`: bóc envelope `{"ok": true, "data": ...}` (không bóc envelope lỗi `ok == false`), refresh token qua Dio riêng không interceptor, chống lặp 401 bằng cờ `__retried`, nhiều request 401 cùng chờ 1 lần refresh chung.
- `AuthRepository`: giữ `_enrichBalances` (đọc `/me/stars`, `/me/ai-credits`) + `_normalizeLoginEmail` của backend-full, thêm `_unwrap` + chỉ lưu token khi cả 2 đều không rỗng.
- `ApiConfig`: `authLogin` nay là `/v1/api/auth/login` (backend-full là chuẩn).
- CORS: mặc định `CORS_ORIGINS` trong `backend/app/config.py` đổi từ `*` sang origin local cụ thể; `backend/.env.example` cập nhật theo (SECRET_KEY 32+ byte, `AI_TRIP_CREDIT_COST=0`).
- Animation (chỉ dùng animation có sẵn của Flutter): menu `+` fade/slide/stagger, nút `+` xoay 45° thành `×`, Feed chuyển tab fade + lazy + kéo-refresh khi rỗng, `SegmentedToggle` 200ms, widget mới `FadeSlideIn`/`AnimatedNumber`/`SkeletonBox` (chưa gắn vào màn hình nào).
- Localization vi/en (`flutter_localizations`); viết lại `README.md` theo backend-full.
- Kiểm chứng sau rebase (Muse, 2026-12-05): `flutter analyze` 0 lỗi/0 warning (50 info, toàn deprecated `material.dart` có sẵn ở Flutter 3.50.1), `flutter test` **6/6 passed**, backend `pytest` **350 passed** (600 warning, phần lớn là `InsecureKeyLengthWarning` vì key dev 20 byte trong môi trường test — `.env` thật trên máy user đã dùng key 64 ký tự). Pytest sinh ra thư mục `uploads/` (3 ảnh test) nên đã thêm `uploads/` + `*.db` vào `.gitignore`.

## 10. Vòng ảnh demo frontend + sửa lỗi nhỏ (2026-12-05)
- 41 ảnh miễn phí mới (Unsplash/Pexels/Wikimedia/Openverse, `assets/images/ATTRIBUTION.md`, ~3,2MB), widget `AppImage`/`AppAvatar`/`HeroGradient`, hằng `AppImages`; mock mở rộng (13 địa điểm, 8 món, 7 bài feed, 3 chuyến, 6 sản phẩm marketplace).
- Sửa 3 lỗi nhỏ do audit vòng này phát hiện: nút Apple hết gọi nhầm Google (nay báo "chưa hỗ trợ trong bản demo", backend chưa có `/auth/apple`); số liệu ví khớp seed thật (`totalExpenseVnd` 9.868.104đ, settlement 822.342đ thay cho số làm tròn 9.868.000/822.000); `Image.file` ở check-in thêm `errorBuilder` chống crash khi file ảnh bị xóa.
- Kiểm chứng: `flutter analyze` 0 lỗi/0 warning (64 info, toàn deprecated `material.dart` có sẵn), `flutter test` 6/6 passed.

## 11. Vòng P0 — nối API trước (2026-12-05, chưa commit)
- Hướng user chốt: nối API trước (Notifications, quét hóa đơn, Quest, review), Travel book/Tracker GPS/Quest lớn để sau.
- P0-1: text 4 slide onboarding sửa theo slogan gốc trong APK (Hình 13.10–13.13), dịch tiếng Việt: "Tạo bản đồ du lịch riêng / Xem bạn bè đã đi đâu / Một kế hoạch, cả nhóm cùng đi / Tìm được chỗ hay? Chia sẻ ngay".
- P0-8: comment đầu auth_screen.dart ĐÃ ĐÚNG sẵn (ghi rõ 2 TextField là sheet demo tung/demo1234) — giữ nguyên, không xóa gì.
- P0-2: mục "Mọi người hay đến" ĐÃ CÓ sẵn trong trip_detail_screen.dart (card địa điểm + nút +) — không cần thêm.
- P0-3: Notifications nối backend thật — `NotificationsRepository` (Remote/Mock) + provider: GET /notifications, /unread-count, /read-all, /{id}/read; tab Lời mời/Yêu cầu lấy /trips/invitations/pending + /trips/access-requests/pending (accept/decline, approve/reject); badge chưa đọc, đánh dấu đã đọc, loading/error/empty. KHÔNG giả vờ đăng ký FCM push ("Bật ngay" chỉ bật thông báo trong app).
- P0-4: quét hóa đơn nối POST /expenses/receipt-scan (multipart, image_picker camera/thư viện) + lịch sử GET /receipt-scan/me. Backend là MOCK OCR (amount/description/category luôn null) nên UI báo "Đã lưu ảnh hóa đơn, nhập tay số tiền", KHÔNG tự điền số tiền giả (bỏ nút quét mẫu cũ từng điền 245.000đ giả).
- P0-5: Quest nối backend thật — `QuestRepository` (Remote/Mock) + provider: GET /quests, GET /quests/{id}, POST /quest-runs/, POST /quest-runs/{id}/checkpoints (sai -> 400 kèm hint). Quiz mock cũ giữ làm fallback khi offline/server trống (đánh dấu fromServer=false). Sửa backend/app/seed.py: checkpoint demo thiếu `id` nên API chơi quest không khớp được — thêm id cp1/cp2/cp3 (sửa dữ liệu seed, không đổi shape API; test dùng cp1/cp2).
- P0-6: tạo review trong Chi tiết địa điểm — `ReviewRepository` (Remote/Mock) + provider: GET /reviews/places/{place_id}, POST /reviews (5 khía cạnh Đồ ăn/Giá cả/Không gian/Dịch vụ/Tổng thể + text + tối đa 3 ảnh upload qua /files/upload), kiểm tra GET /reviews/eligibility trước khi mở form (chưa check-in -> báo rõ lý do; lỗi mạng thì vẫn cho mở form để server quyết định). Ảnh server dạng "/uploads/..." được nối API base URL khi hiển thị.
- Đã tự quyết: review 5 khía cạnh gồm 4 khía cạnh của card bài đăng + "Tổng thể" (đặc tả không nêu tên key scores); tên tác giả review từ server không có nên hiển thị "Bạn đồng hành" khi không rõ.
- Kiểm chứng P0 (2026-12-05): `flutter analyze` 0 lỗi/0 warning (64 info, toàn deprecated `material.dart` có sẵn); `flutter test` 6/6 passed (đã sửa 1 test: màn Thông báo mock giờ hiện danh sách thay vì empty state; bỏ tham số `avatarImage` thừa trong `_ReviewBlock`); backend `pytest` 350 passed (full suite, sau khi sửa seed); live E2E với uvicorn + seed thật: 20/20 kiểm tra pass (login tung@demo.local, notifications + read-all + invitations/access-requests pending, quest seeded chơi hết 3 checkpoint cp1/cp2/cp3 -> finished, sai đáp án -> 400, review eligibility true + POST/list review, receipt-scan mock OCR amount null/confidence 0.0 + lịch sử); Flutter `live_backend_e2e_test.dart` với USE_MOCK_DATA=false cũng pass. Lỗi gặp khi kiểm chứng live: httpx trên VM này parse hỏng `no_proxy` (chứa `[::1]` dạng IPv6 ngoặc vuông) — chạy script với `no_proxy=127.0.0.1,localhost` và tắt proxy env thì hết.

## 12. Vòng P1-A — tính năng lớn phần 1 (2026-12-05, chưa commit)
- P1-1 Travel book: `lib/features/travel_book/` (Clean Architecture) — `buildPagesFromTrip` (cover + thống kê + 1 trang/ngày + kỷ niệm), `TravelBookRepository` Remote/Mock (GET `/book`, GET `/book/pages/{id}`, POST `/book/pages`), xuất PDF client-side bằng package `pdf` (font BeVietnamPro, fallback Helvetica), route `/travel-book?tripId=...`, nút "Tạo sách ảnh" ở tab Kỷ niệm trong Chi tiết trip. Backend KHÔNG có endpoint list-pages nên client tự giữ danh sách trang.
- P1-2 Tracker GPS thật: `geolocator` (stream vị trí, distanceFilter 10m, lọc nhảy GPS >500m), ghi track theo ngày/segment, recap quãng đường/thời gian, đồng bộ POST/GET `/me/tracks`, chia sẻ tóm tắt qua clipboard. **Foreground service Android CHƯA làm** — màn Tracker ghi rõ "ghi sẽ dừng khi app bị kill". Mock fallback (timer demo) khi không có GPS/quyền.
- P1-3 Quest bước 2: quét QR bằng `mobile_scanner`; định dạng QR do app tự đặt `ondetour://quest/<id>/checkpoint/<cpId>?answer=<đáp án>` — đáp án nhúng trong QR vì server kiểm tra `checkpoint.answer` (sai -> 400 kèm hint, hết checkpoint -> finished + cộng sao). Trình dựng quest (danh sách + editor checkpoint/câu hỏi/gợi ý, route `/quests/builder`, nút "Tạo quest" trên màn Quest) gọi `/quest-builder/quests`; gợi ý nóng/lạnh đo khoảng cách GPS tới địa điểm checkpoint (placeId -> tọa độ). AR KHÔNG làm ở vòng này (P2).
- P1-4 Marketplace đầy đủ: đặt khách sạn thật POST `/hotel-bookings` (ngày nhận/trả, phòng/khách, tổng = giá × đêm × phòng), đặt hoạt động thật POST `/activity-orders` (ngày + số lượng), mục "Đơn đặt của tôi", chat đối tác GET `/marketplace-chat/conversations` + POST `.../messages` (route `/marketplace/chat`), đánh giá sau khi dùng qua `ReviewRepository.createReview(..., targetType: 'activity')`. **Backend KHÔNG có endpoint lấy lịch sử tin nhắn của hội thoại** nên màn chat chi tiết chỉ hiện tin nhắn gửi trong phiên + ghi chú rõ. Giỏ hàng/đơn hàng mock giữ nguyên.
- P1-5 Hồ sơ đầy đủ: `ProfileRepository` (Remote/Mock) + provider — GET/PATCH `/users/me`, POST `/users/me/avatar` (multipart), GET `/referrals/status` + POST `/referrals/apply-code`, GET `/users/search`. Màn Profile: sửa tên/bio, đổi avatar (ảnh server `/uploads/...` được nối API base URL), thống kê trips/check-ins/reviews/sao từ server, 5 tab (Bài đăng/Chuyến đi/Check-in/Đã lưu/Quest), thẻ referral (sao chép mã + nhập mã; backend KHÔNG cộng sao thưởng khi nhập mã nên UI không hứa thưởng). **Server KHÔNG trả followers và KHÔNG trả hạng** nên 2 mục này không hiển thị (ngưỡng Beginner→Super Traveller không có trong đặc tả — không tự đặt). Tab Check-in chỉ có empty state (chưa có endpoint lấy lịch sử check-in của tôi). Xóa tài khoản 2 bước ở màn Cài đặt: **backend KHÔNG có DELETE /users/me** nên chỉ đăng xuất + xóa phiên trên thiết bị, ghi rõ cho user.
- P1-6 Quản lý thành viên trip: sheet mở từ số thành viên trên header Chi tiết trip (KHÔNG mở tab Thành viên). Mời bằng tìm user (GET `/users/search`) + POST `/trips/{id}/invitations`; mã mời/QR (`inviteCode` của trip, quét để tham gia bằng mã); duyệt yêu cầu (GET `/trips/access-requests/pending` + approve/reject); trả lời lời mời (GET `/trips/invitations/pending` + accept/decline); xóa trip DELETE `/trips/{id}` (chỉ owner, 403 nếu không phải). **KHÔNG có endpoint đổi quyền thành viên** (vai trò chỉ hiển thị) và **KHÔNG có endpoint rời trip** (chỉ ghi chú trong sheet, không có nút giả).
- Đã tự quyết (P1-A): format QR quest (xem P1-3); Travel book local-only phần list-pages; mock OCR/receipt giữ nguyên từ P0; hạng user không hiển thị vì thiếu ngưỡng; rời trip/đổi quyền chỉ ghi chú.
- Kiểm chứng P1-A (2026-12-05): `flutter analyze` 0 lỗi/0 warning (74 info, toàn deprecated `material.dart` có sẵn + `unnecessary_const` có sẵn trong explore_repository); `flutter test` **6/6 passed** (đã sửa 1 test: Profile giờ hiện trips sau tab "Chuyến đi" nên test phải `ensureVisible` + tap chip trước khi kiểm tra — chip nằm dưới fold của viewport test 600px); backend `pytest` **350 passed** (600 warnings, như trước).
