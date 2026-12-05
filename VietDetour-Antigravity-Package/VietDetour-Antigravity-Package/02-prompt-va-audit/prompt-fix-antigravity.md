# Prompt sửa UI/UX cho agent Antigravity — bản build OnDetour/GoRoute

> Dán toàn bộ prompt này vào chat của agent Antigravity, kèm 2 file: đặc tả
> `VietDetour-Rebuild-Spec.docx` (đã có mục 13, 14, 14.7, 14.8 + 26 ảnh thật)
> và file zip `goroute_fe-fixed-screens.zip` (bản mẫu đúng đã build sẵn bằng
> Flutter, xem được bằng `flutter test` + golden PNG trong `test/goldens/`).
> Agent đọc file zip trước: mỗi màn hình dưới đây đã có bản mẫu đúng trong zip
> (đường dẫn file mẫu ghi ở từng mục) — copy cấu trúc + số liệu từ bản mẫu,
> đừng làm lại từ đầu, đừng tự bịa số liệu.

## Quy tắc chung (bắt buộc)

- Ngôn ngữ UI: tiếng Việt. Màu chính `#10A3FE`, nền tối `#0A0F1D`, accent
  hồng/đỏ (nút chính, nút +), card trắng bo tròn, chip pill. Font Be Vietnam Pro.
- Chỉ dùng ảnh thật trong đặc tả (mục 13, 14, 14.7, 14.8) làm căn cứ.
  Ảnh marketing Play Store (mục 13) chỉ tham khảo bố cục, KHÔNG lấy số liệu
  từ đó (ví dụ Passport 18/34 tỉnh là của user khác, không phải UI thật).
- Không dùng key/token nào của app gốc. Bản đồ dùng Mapbox bằng key của mình,
  hoặc flutter_map + tile OpenStreetMap nếu chưa có key.
- Sau mỗi màn hình sửa xong: chạy `flutter analyze` (0 lỗi) rồi mới sang
  màn hình tiếp theo; cuối cùng `flutter build apk --debug` phải thành công.
- Mọi chỗ đặc tả không nói rõ thì tự quyết hợp lý và ghi vào MEMORY.md mục
  "Đã tự quyết" để người dùng duyệt — không tự ghi số liệu (sao, credit, giá)
  như fact.

## 1. [NGHIÊM TRỌNG NHẤT] Trip detail của chính mình — đúng 4 tab, không phải 6

- **Đang sai:** `trip_detail_screen.dart` có 6 tab: Tổng quan / Lịch trình /
  Ngân sách / Thành viên / Ảnh / Ghi chú.
- **App thật (Hình 14.19):** chỉ có **4 tab: Lịch trình / Chi tiêu / Kỷ niệm /
  Ghi chú**. Không có tab "Tổng quan", "Ngân sách", "Thành viên", "Ảnh".
- **Sửa thành:** bỏ 2 tab thừa, đổi tên đúng 4 tab trên. Tab "Lịch trình" giữ
  toggle con **Câu chuyện / Lịch trình gọn** (Hình 14.5–14.7).
- **Bản mẫu đúng trong zip:** `lib/features/trip/my_trip_detail_screen.dart`
  (4 tab, tab Lịch trình có toggle, nút + hồng hình tròn góc dưới phải).

## 2. [NGHIÊM TRỌNG] Bảng phân bổ ngân sách nằm trong tab Lịch trình, không có tab "Ngân sách"

- **Đang sai:** bảng phân bổ 4 nhóm chi phí đang đặt ở tab "Ngân sách".
- **App thật (Hình 14.5):** bảng nằm ở **đầu tab Lịch trình, chế độ
  "Câu chuyện"** — tổng "9,87 Tr đ · 822.342 VND / người", 4 nhóm:
  Ăn uống 2,68 Tr đ · Di chuyển 158 N đ · Hoạt động 2,9 Tr đ · Khác 4,13 Tr đ.
- **Sửa thành:** xóa tab "Ngân sách", chuyển bảng phân bổ + tổng tiền vào đầu
  tab Lịch trình (chế độ Câu chuyện). Tab thật tên "Chi tiêu" (Hình 14.19) —
  nếu tab Chi tiêu hiển thị danh sách chi phí thì giữ, nhưng bảng tổng/phân bổ
  phải nằm ở Lịch trình như ảnh thật.
- **Bản mẫu đúng trong zip:** `lib/features/trip/trip_detail_screen.dart`
  (class `_BudgetCard`, chỉ render khi `_mode == 0`, tức chế độ Câu chuyện).

## 3. [NGHIÊM TRỌNG] Trip ĐƯỢC CHIA SẺ là màn hình riêng, không tab, không gộp với trip của mình

- **Đang sai:** thống kê + chip phân loại đang đặt ở tab "Tổng quan".
- **App thật (Hình 14.4 — trip Huế 3N2D được chia sẻ):** màn hình này
  **không có tab nào** — trang cuộn dọc: ảnh bìa → thẻ NGÀY 3 · ĐIỂM 27 ·
  NGƯỜI 12 · MỖI NGƯỜI 822 N đ → tác giả + nút "Theo dõi" → 19 tim ·
  5 bình luận · 17 lượt dùng · 2036 lượt xem → 3 nút Video / Map / Copy
  (Copy màu hồng) → mô tả → "27 ĐIỂM ĐẾN" với chip phân loại 8 nhóm
  (11 Nhà hàng, 5 Điểm tham quan, 4 Tâm linh, 2 Thiên nhiên, 2 Mua sắm,
  1 Phương tiện, 1 Khách sạn, 1 Giải trí — cộng lại đúng 27) → ô
  "Viết bình luận...".
- **Sửa thành:** xóa tab "Tổng quan". Làm riêng màn hình trip được chia sẻ
  (không tab, cuộn dọc) đúng Hình 14.4, gồm đủ các thành phần trên. Đây là
  màn hình khác với chi tiết trip của chính mình (Hình 14.19, có 4 tab) —
  đừng gộp 2 loại trip này thành một màn hình.
- **Bản mẫu đúng trong zip:** `lib/features/trip/trip_detail_screen.dart`
  (màn hình trip được chia sẻ: `_TicketCard`, `_StatsRow`, `_ActionButtons`,
  `_CategoryChips` 8 chip, ô bình luận ghim dưới).

## 4. [NGHIÊM TRỌNG] Tách Profile và Cài đặt thành 2 màn hình riêng

- **Đang sai:** `profile_screen.dart` gộp 4 ô Ví / Thông báo / Sao / AI Credits
  + Passport 18/34 tỉnh + mục ngôn ngữ/dịch/VND/mã giới thiệu/theme vào tab
  Profile.
- **App thật:**
  - **Tab Profile (Hình 14.16):** rất đơn giản — tên "Tùng Công (Grunt)",
    @tungnguyen1562006, avatar + nút đổi ảnh, ★0, dòng giới thiệu mẫu, nút
    **"Viết bài"**, trạng thái trống "Chưa có bài đăng / Chuyến đi và đánh giá
    sẽ hiển thị tại đây", nút chat Pengoo nổi góc dưới phải. KHÔNG có bản đồ
    Passport, không có số liệu trips/check-ins, không có 4 ô Ví/Thông báo/
    Sao/500, không có mục ngôn ngữ/tiền tệ/theme.
  - **Màn hình Cài đặt (Hình 14.12):** 4 ô Ví / Thông báo / ★0 / 500, mục
    "Tùy chọn" (Ngôn ngữ Tiếng Việt, Tự động dịch bài viết bật, Tiền tệ VND,
    Quốc gia của bạn Việt Nam, Nhập mã giới thiệu "Bạn còn 3 ngày", Giao diện,
    Nâng cao) và mục "Hoạt động của bạn" (Đóng góp địa điểm, Đóng góp của tôi,
    Lời mời, Yêu cầu). Mở bằng icon bánh răng ở góc phải Profile.
  - **"Passport 18/34 tỉnh" lấy từ ảnh marketing Play Store (Hình 13.3)** —
    đó là hồ sơ của user khác ("quyen nguyen PRO"), ảnh ghép quảng cáo, không
    phải UI thật. Xóa khỏi Profile; khi nào có ảnh thật của Passport mới làm lại.
- **Sửa thành:** tách làm 2 màn hình riêng theo đúng 2 ảnh trên.
- **Bản mẫu đúng trong zip:** `lib/features/profile/profile_screen.dart`
  (Profile đơn giản + nút "Viết bài") và
  `lib/features/settings/settings_screen.dart` (Cài đặt riêng, ô "Thông báo"
  mở ra màn hình Thông báo).

## 5. [NGHIÊM TRỌNG] Làm màn hình Thông báo (đang thiếu hẳn)

- **Đang sai:** không có `notifications_screen` nào; ô "Thông báo" chỉ xuất
  hiện trong Cài đặt.
- **App thật (Hình 14.26):** màn hình "Thông báo" gồm thẻ nhắc "Đừng bỏ lỡ
  cuộc vui nào! 🎉" + nút **"Bật ngay"** màu hồng (kèm dòng "Lượt thích /
  Tin nhắn / Nhắc lịch"), 3 tab **Tất cả / Lời mời / Yêu cầu**, trạng thái
  trống "Chưa có thông báo nào cả" + Pengoo.
- **Sửa thành:** làm màn hình Thông báo đúng Hình 14.26. Nút chuông trên các
  màn hình (Home, Feed, Bạn bè) và ô "Thông báo" trong Cài đặt phải mở ra
  màn hình này.
- **Bản mẫu đúng trong zip:**
  `lib/features/notifications/notifications_screen.dart`.

## 6. [CAO] Camera trong app + bộ lọc (đang dùng "ảnh mock")

- **Đang sai:** Check-in dùng "ảnh mock".
- **App thật (Hình 14.20):** camera trong app có giao diện riêng — nền đen,
  thông báo khi chưa cấp quyền ("Quyền camera đang tắt. Bật trong Cài đặt,
  hoặc chọn ảnh từ thư viện."), nút **"Chọn máy ảnh"**, tab bộ lọc
  **Du lịch / Màu máy / Film / Đen...**, chip lọc **Gốc / Biển / Đà Lạt /
  Phố cổ...**, nút chụp tròn ở giữa, nút thư viện + nút đổi camera 2 bên.
- **Sửa thành:** làm màn hình camera trong app đúng Hình 14.20. Luồng
  Check-in phải mở camera thật này để chụp ảnh, không dùng ảnh mock.
- **Bản mẫu đúng trong zip:** `lib/features/create/camera_screen.dart`.

## 7. [CAO] Check-in: bỏ "+10 sao" — 10 sao là phí MỞ TRIP MỚI

- **Đang sai:** màn hình Check-in ghi "+10 sao".
- **App thật / đặc tả (mục 4.6):** check-in được thưởng sao theo mức xác thực
  (ảnh chụp trong app + vị trí xác thực được nhiều sao nhất, **tối đa
  50 sao/ngày**), không có con số "+10 sao" cho mỗi lần check-in. Con số
  **10 sao là phí mở trip mới** (đặc tả mục 4.11: "Mở trip mới tốn 10 sao").
- **Sửa thành:** bỏ "+10 sao" khỏi màn hình Check-in. Hiển thị đúng quy tắc:
  sao thưởng theo mức xác thực, tối đa 50 sao/ngày; ảnh từ thư viện thưởng
  thấp hơn. Không tự ghi con số thưởng cố định nào khi chưa có dữ liệu thật.
  (Phần đánh giá 5 sao + caption + công khai/riêng tư trong luồng check-in
  thì giữ, đúng đặc tả mục 4.6.)
- **Bản mẫu đúng trong zip:** `lib/features/create/checkin_screen.dart`
  (2 bước đúng Hình 14.21–14.22, dòng "Sao thưởng theo mức xác thực,
  tối đa 50 sao/ngày", không có "+10 sao").

## 8. [CAO] Bỏ nút "đăng bài" khỏi Feed và menu + — đăng bài đi qua Profile

- **Đang sai:** Feed có "đăng bài mock".
- **App thật:** menu nút + (Hình 14.13) KHÔNG có mục "Đăng bài"; nút đăng bài
  duy nhất thấy trong ảnh thật là nút **"Viết bài" trên tab Profile
  (Hình 14.16)**.
- **Sửa thành:** bỏ chức năng đăng bài khỏi Feed. Nút "Viết bài" nằm trên tab
  Profile (Hình 14.16) mới là chỗ đăng bài. Menu nút + giữ đúng 4 mục:
  Check-in / Thêm chi tiêu / Tham gia chuyến đi / Tạo lịch trình.
- **Bản mẫu đúng trong zip:** `lib/features/feed/feed_screen.dart`
  (không có nút đăng bài) + `lib/shared/widgets/plus_menu.dart`
  (menu + đúng 4 mục) + `lib/features/profile/profile_screen.dart`
  (nút "Viết bài").

## 9. [TRUNG BÌNH] Ô số 500 trong Cài đặt: đừng ghi nhãn "AI Credits" như fact

- **Đang sai:** `wallet_screen.dart` và `profile_screen.dart` ghi
  "AI Credits" như tên chính thức của ô số 500.
- **App thật (Hình 14.12):** ô thứ 4 chỉ hiện số **500** với icon tia sáng
  (✨), không có nhãn chữ nào. Đặc tả mục 14.6 ghi rõ: "500 (điểm/AI credit —
  **chưa xác định chắc chắn là gì**, cần đối chiếu API /me)".
- **Sửa thành:** hiển thị ô thứ 4 đúng như ảnh thật: icon tia sáng + số 500,
  không gắn nhãn chắc chắn; ghi vào MEMORY.md là "chưa xác định — chờ đối
  chiếu API /me/ai-credits". Tương tự, ô sao trong Cài đặt hiện ★0 — giữ đúng
  số 0 như ảnh thật, đừng tự điền số khác.

## 10. [TRUNG BÌNH] "Hoạt động quanh Hà Nội" thuộc màn hình Khám phá, không phải Home; Home không có lời chào theo giờ

- **Đang sai:** `home_screen.dart` có "chào theo giờ" + "Hoạt động quanh
  {thành phố}".
- **App thật:** Hình 14.9 (Trang chủ/Bản đồ) mở đầu bằng **bản đồ + bottom
  sheet "Khuya rồi, ăn gì đây?"** (chip Ăn đêm / Đi uống / Hỏi Pengoo) rồi
  tới "Điểm đến quanh Hà Nội" — **không có lời chào "Hi, {tên}"** ở đầu màn
  hình. Mục **"Hoạt động quanh Hà Nội" thuộc màn hình Khám phá (Hình 14.10)**,
  cùng với "Đặc sản Hà Nội có gì ngon?" (Kem Tràng Tiền 4.4 (12.542),
  Bún chả 74 Hàng Quạt 4.3 (681)).
- **Sửa thành:** bỏ lời chào theo giờ khỏi đầu màn hình Home. Chuyển mục
  "Hoạt động quanh {thành phố}" + "Đặc sản {thành phố} có gì ngon?" sang màn
  hình Khám phá đúng Hình 14.10. Màn hình Home giữ: chọn thành phố "Hà Nội",
  ô "Tìm địa điểm", chuông, bản đồ với ghim, chip Đề xuất / Bạn bè / Sự kiện,
  bottom sheet "Khuya rồi, ăn gì đây?", "Điểm đến quanh Hà Nội" (card có nút
  bookmark).

## 11. [TRUNG BÌNH] Tạo lịch trình bước 2–3 đúng Hình 14.17–14.18; bước 4/4 tự quyết

- **Đang sai:** `create_trip_screen.dart` chỉ mô tả bước 1 (chọn điểm đến).
- **App thật:**
  - **Bước 2/4 "Lên lịch thời gian" (Hình 14.17):** thẻ điểm đến "Hanoi",
    lịch tháng 12/2026, hướng dẫn "Chạm ngày bắt đầu, rồi chạm ngày kết thúc.
    Đi trong ngày thì chạm cùng một ngày hai lần.", nút "Quay lại" /
    "Tiếp tục" (hồng).
  - **Bước 3/4 "Ngân sách" (Hình 14.18):** chọn Tiền tệ
    "₫ VND - Việt Nam Đồng", ô "Ngân sách (không bắt buộc)" + chip nhanh
    **1.000.000 / 3.000.000 / 5.000.000 / 10.000.000 / 20.000.000 VND**.
  - Thanh tiến trình 4 đoạn (bước 1: 1/4, bước 2: 2/4, bước 3: 3/4).
    Bước 4/4 chưa có ảnh thật.
- **Sửa thành:** đối chiếu code với Hình 14.17–14.18 — bắt buộc có: lịch tháng
  với hướng dẫn chạm ngày bắt đầu/kết thúc, chọn tiền tệ VND, ô ngân sách
  không bắt buộc + đúng 5 chip nhanh (1M/3M/5M/10M/20M VND), nút Quay lại/
  Tiếp tục, thanh tiến trình 4 đoạn. Bước 4/4 chưa có ảnh thật — làm màn hình
  xem lại/xác nhận theo suy luận hợp lý và ghi "Đã tự quyết" vào MEMORY.md.
- **Bản mẫu đúng trong zip:**
  `lib/features/create/create_itinerary_screen.dart` (wizard 4 bước, bước 2
  lịch + bước 3 ngân sách đúng ảnh; bước 4 suy luận, đã ghi "Đã tự quyết").

## 12. [TRUNG BÌNH] Chi tiết địa điểm: bổ sung đủ thành phần theo Hình 14.23–14.25

- **Đang sai:** `place_detail_screen.dart` chỉ ghi có file, không mô tả nội dung.
- **App thật (Hình 14.23–14.25, Hồ Hoàn Kiếm):** dòng "Tên gốc: Hồ Hoàn Kiếm",
  địa chỉ, ★4.7 (12.641), chip "Thiên nhiên", link **"Có trong 154 lịch trình
  >"**, "Xem chi tiết >", thư viện ảnh, mô tả tiếng Anh + "Xem thêm", 2 mục
  thu gọn **"Bản đồ"** và **"Bài viết"**, mục **"Tour & Hoạt động"** (Thang Long
  Water Puppet Show 119.802 VND ★4.5 (3.300); Hanoi Sightseeing Double-Decker
  Bus 135.600 VND ★4.3 (2.500)), nút **"Check-in" viền đứt**, bài đánh giá
  (5 sao + "Không gian ★5" + ảnh), bottom sheet **"Lưu hoặc thêm"** (ô "Vì sao
  bạn lưu nơi này? Món nên thử, ai giới thiệu...", 2 lựa chọn "Thêm vào chuyến
  đi" / "Lưu lại"), nút + hồng góc dưới phải, 3 nút trên cùng (chia sẻ,
  Google Maps, ⋮).
- **Sửa thành:** đối chiếu code với Hình 14.23–14.25 và bổ sung đủ các thành
  phần trên — nhất là "Tên gốc", "Có trong 154 lịch trình", "Tour & Hoạt động"
  kèm giá VND, nút "Check-in" viền đứt, và bottom sheet "Lưu hoặc thêm"
  (Thêm vào chuyến đi / Lưu lại). Nếu màn hình hiện tại thiếu các thành phần
  này thì bổ sung.
- **Bản mẫu đúng trong zip:** `lib/features/places/place_detail_screen.dart`.

## 13. [TRUNG BÌNH] Đăng nhập: bỏ form email nếu app thật chỉ có Google/Apple

- **Đang sai:** `auth_screen.dart` có "email đăng nhập/đăng ký, nút
  Google/Apple mock, 'Bỏ qua đăng nhập'".
- **App thật / đặc tả:** endpoint auth trong đặc tả mục 5 chỉ có
  `/auth/google`, `/auth/logout`, `/auth/refresh` (đăng nhập Google); asset
  trong APK có `google.png` và `apple.png` cho nút đăng nhập. Không có bằng
  chứng nào về đăng nhập bằng email.
- **Sửa thành:** kiểm chứng lại trên app thật: nếu app thật chỉ có
  Google/Apple thì bỏ form email khỏi màn hình đăng nhập, chỉ giữ nút Google
  + Apple + "Bỏ qua đăng nhập". Nếu app thật có đăng nhập email thì ghi rõ
  nguồn (ảnh chụp) vào MEMORY.md.

## 14. [TRUNG BÌNH] Thẻ thời tiết + City Stories trong Feed: kiểm chứng vị trí, đừng đặt lên đầu Feed

- **Đang sai:** `feed_section.dart` có "thẻ thời tiết, City Stories" ở đầu Feed.
- **App thật (Hình 14.1, 14.3, 14.7):** không thấy thẻ thời tiết hay City
  Stories trong các ảnh Feed đã chụp. Đặc tả mục 4.3 ghi 2 thành phần này theo
  suy luận từ code (endpoint `/weather`, `/city-stories`), không phải từ ảnh thật.
- **Sửa thành:** kiểm chứng trên app thật: nếu Feed thật không có thẻ thời
  tiết/City Stories ở vị trí đang đặt thì bỏ hoặc dời xuống đúng vị trí; nếu
  có thì ghi rõ vị trí (trên/dưới tab nào) vào MEMORY.md. Đừng đặt 2 thành phần
  suy luận từ code lên đầu Feed khi ảnh thật không có.

## 15. [THẤP] Bỏ con số "trừ 10 AI credits" và các con số tự đặt khác

- **Đang sai:** Backend MVP `/v1/api/ai-trip-generations/stream`
  "(trừ 10 AI credits)".
- **App thật / đặc tả:** đặc tả mục 4.4 chỉ ghi tạo trip bằng AI "tốn
  AI credits", không nêu con số. Không có căn cứ cho số 10.
- **Sửa thành:** bỏ con số 10 khỏi code và MEMORY.md (hoặc ghi rõ là số tạm
  tự đặt để demo, chờ dữ liệu thật). Tương tự, đừng ghi con số cụ thể nào cho
  giá marketplace/PRO/AI credits khi đặc tả chưa có số.

## 16. [THẤP] Endpoint `/saved-places/toggle` — tên này không có trong đặc tả

- **Đang sai:** Backend MVP liệt kê `/v1/api/saved-places/toggle` là endpoint
  hoạt động thật.
- **App thật / đặc tả (mục 5, nhóm /saved-places):** chỉ có
  `/saved-places/overview`, `/saved-places/recent`, `/saved-places/remove`
  (và `/saved-places/places/r` bị cắt chuỗi). Không có endpoint nào tên `toggle`.
- **Sửa thành:** đổi tên endpoint theo đúng đặc tả (lưu/bỏ lưu dùng
  `/saved-places/remove` + `/saved-places/overview` hoặc `/saved-places/recent`
  theo đúng hành vi), và sửa cả `RemoteExploreRepository` phía Flutter cho
  khớp. Đừng tự đặt tên endpoint mới — tên phải khớp với app gốc để sau này
  nối server thật không phải viết lại.

## 17. [THẤP] Cập nhật dòng "Bước tiếp theo" trong MEMORY.md

- **Đang sai:** MEMORY.md §6 ghi "Bước tiếp theo — Bắt đầu Phase 2", trong khi
  §1 đã đánh dấu Phase 2–4 hoàn thành.
- **Sửa thành:** cập nhật MEMORY.md §6 thành bước tiếp theo thật sự sau Phase 4
  (sửa các lệch trong prompt này, rồi build release + kiểm thử trên điện thoại
  thật). Log sai sẽ làm các session sau đi nhầm hướng, nên sửa ngay.

## 18. [CẦN MỞ APP THẬT ĐỐI CHIẾU] Các màn hình chưa có ảnh thật — đừng khẳng định đúng/sai khi chưa kiểm chứng

- **Tracker** (`tracker_screen.dart`, GPS mock + timer + quãng đường): đặc tả
  mục 4.1 ghi Home có FAB "Ghi hành trình", nhưng **ảnh thật Hình 14.9 không
  thấy FAB này** (chỉ có nút + ở bottom nav). Kiểm tra xem nút vào Tracker nằm
  ở đâu trong app thật.
- **Quest/AR** (`quest_screen.dart`): không có ảnh thật. Đặc tả mục 4.8 có AR
  (QuestArMarker/Object/Clip) — kiểm tra xem đã làm phần AR chưa (log không nhắc).
- **Marketplace** (`marketplace_screen.dart`): không có ảnh thật của màn hình
  Marketplace riêng. Lưu ý: tour có giá VND xuất hiện trong **chi tiết địa điểm
  (Hình 14.24)**, không phải trong Marketplace — kiểm tra xem đã đặt tour vào
  đúng chỗ chưa.
- **AI Trip** (`ai_trip_screen.dart`): không có ảnh thật của luồng tạo trip bằng AI.
- **Tham gia chuyến đi / Join trip** (`join_trip_screen.dart`): không có ảnh thật
  (chỉ biết nó là 1 trong 4 mục menu +).
- **Travel book**: log không nhắc tới — đặc tả mục 4.12 có tạo sách ảnh + xuất
  PDF. Kiểm tra xem đã làm chưa; nếu chưa thì ghi vào danh sách còn thiếu.
- **Onboarding 4 slide**: log khẳng định đúng text nhưng cần kiểm tra lại text
  từng slide với ảnh onboarding trong APK (Hình 13.10–13.13).
- **Map style "Địa hình"** (`map_screen.dart` chuyển style Tiêu chuẩn/Địa hình):
  không có căn cứ trong ảnh thật hay đặc tả; bản đồ thật dùng style sáng
  (đặc tả mục 13.4). Nếu giữ thì ghi rõ là tự thêm, không phải của app gốc.

## Những thứ ĐÃ ĐÚNG — đừng sửa lung tung

- Shell + bottom nav: `StatefulShellRoute` 4 nhánh (Home / Map / Chat / Profile)
  + nút + hồng ở giữa mở menu đúng 4 mục, nút + đổi thành ✕ đỏ khi mở, nền mờ đi.
- Màu + font + mascot: primary `#10A3FE`, nền tối `#0A0F1D`, font Be Vietnam Pro,
  mascot Pengoo tự vẽ vector.
- Chat 5 tab (Hình 14.11): Tất cả / Chưa đọc / Nhóm / Tin nhắn / Đặt chỗ.
- Feed: tab "Dành cho bạn / Bạn bè", chip lọc, card bài đăng có 4 chỉ số con
  (Đồ ăn / Giá cả / Không gian / Dịch vụ), Top tích cực tuần này + empty state
  Pengoo ở tab Bạn bè.
- Thêm chi phí (Hình 14.14): đủ 6 nhóm, chia tiền kiểu Splitwise, quét hóa đơn,
  nút mờ khi thiếu trường bắt buộc.
- Tạo lịch trình bước 1 (Hình 14.15): chọn nhiều điểm đến theo thứ tự 1 → 2 → 3.
- Home/Map (Hình 14.9): chọn thành phố "Hà Nội", ô "Tìm địa điểm", chuông, chip
  Đề xuất / Bạn bè / Sự kiện, bottom sheet "Khuya rồi, ăn gì đây?",
  "Điểm đến quanh Hà Nội" với card có nút bookmark.
- Khám phá (Hình 14.10): "Đặc sản Hà Nội có gì ngon?" + "Hoạt động quanh Hà Nội".
- Lịch trình gọn (Hình 14.6–14.7): timeline theo giờ + giá từng điểm dừng + nút +
  ở mỗi dòng + toast "Đã thêm"; tổng tiền ngày đang chọn ("4,29 Tr đ" cho Ngày 1).
- Phân bổ ngân sách đúng số liệu (Hình 14.5) — chỉ sai vị trí đặt (xem mục 2).
- Check-in 2 bước (Hình 14.21–14.22) — chỉ sai phần thưởng sao (xem mục 7).
- Nền tảng kỹ thuật: `minSdk 24`, `android:label` = "OnDetour", Dio tách riêng +
  JWT refresh, Mock/Remote repository tách riêng, `flutter analyze` sạch +
  build debug APK thành công ở cả 4 phase.

## Kiểm chứng cuối (làm sau khi sửa xong tất cả)

1. `flutter analyze` — 0 lỗi.
2. `flutter build apk --debug` — thành công.
3. Cài APK lên điện thoại thật, mở từng màn hình trong prompt này và đối chiếu
   trực tiếp với 26 ảnh thật trong đặc tả (mục 14, 14.7, 14.8). Chụp lại màn
   hình sau khi sửa, so sánh từng màn hình một — không chỉ nhìn lướt.
4. Cập nhật MEMORY.md: đánh dấu từng mục đã sửa + file đã đổi, cập nhật
   "Bước tiếp theo" thành bước thật sự tiếp theo.
5. Chỉ báo "done" khi cả 3 bước trên đều pass. Nếu kẹt cùng 1 lỗi build quá
   2 lần thì dừng, ghi rõ vào MEMORY.md và báo lại cho người dùng thay vì
   tự lặp lại.
