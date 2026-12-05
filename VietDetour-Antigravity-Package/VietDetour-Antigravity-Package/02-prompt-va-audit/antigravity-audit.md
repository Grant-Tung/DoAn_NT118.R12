# Audit bản build Antigravity — đối chiếu đặc tả + 26 ảnh chụp thật

Ngày audit: 05/12/2026. Căn cứ: `MEMORY.md` của agent Antigravity (nhật ký Phase 0–4 + Backend MVP + vòng kiểm chứng cuối), đặc tả `VietDetour-Rebuild-Spec.docx` (đặc biệt mục 4.4, 13, 14, 14.7, 14.8, mục 5 — 180 endpoints), và 26 ảnh chụp thật `phone_01..26`.

**Phạm vi và giới hạn của audit này:** chỉ đọc log `MEMORY.md` (code nằm trên máy PC của bạn, không có ở đây), nên các mục ghi "không thấy trong log" có 2 khả năng — hoặc agent chưa làm, hoặc đã làm nhưng không ghi vào log. Với các mục đó, hãy mở app thật trên điện thoại đối chiếu trực tiếp rồi mới kết luận. Ngược lại, các mục ghi rõ trong log mà trái với ảnh thật thì chắc chắn là lệch.

**Kết luận chung:** khung app (shell, điều hướng, màu, font, mascot) và phần lớn màn hình làm đúng; nhưng màn hình quan trọng nhất — **chi tiết chuyến đi** — sai cấu trúc tab, và **tab Profile bị gộp nhầm với Cài đặt**. Vòng "kiểm chứng cuối" của agent đã bỏ sót chính những lệch này, dù đặc tả mục 14.8 đã ghi rõ đáp án đúng. Backend MVP chỉ là server viết lại chạy local, phủ ~11–14% endpoint.

---

## (a) Danh sách lỗi / lệch — xếp theo mức độ ảnh hưởng tới người dùng

Mỗi mục viết sẵn dạng lệnh sửa, bạn copy-paste thẳng cho agent Antigravity.

### 1. [NGHIÊM TRỌNG] Chi tiết chuyến đi: 6 tab sai — app thật chỉ có 4 tab, tên khác hẳn

- **Agent đang làm (MEMORY.md §2 Phase 3):** `trip_detail_screen.dart` có 6 tab: Tổng quan / Lịch trình / Ngân sách / Thành viên / Ảnh / Ghi chú.
- **App thật (Hình 14.19 — trip Hanoi mới tạo, 10/12–24/12/2026):** chỉ có **4 tab: Lịch trình / Chi tiêu / Kỷ niệm / Ghi chú**. Không có tab "Tổng quan", không có tab "Ngân sách", không có tab "Thành viên", không có tab "Ảnh".
- **Đối chiếu thêm:** ảnh marketing Play Store (Hình 13.1) cũng chỉ có 4 tab: Itinerary / Expenses / Memory / Notes — khớp đúng 4 tab tiếng Việt trên (Lịch trình = Itinerary, Chi tiêu = Expenses, Kỷ niệm = Memory, Ghi chú = Notes). Đặc tả mục 4.4 ghi 6 tab là theo phân tích tĩnh, nhưng **mục 14.8 đã sửa lại thành 4 tab** — agent đọc mục 14.8 rồi mà vẫn giữ 6 tab.
- **Sửa thành:** bỏ 2 tab thừa, đổi tên tab theo đúng ảnh thật — 4 tab: **Lịch trình / Chi tiêu / Kỷ niệm / Ghi chú**. Tab "Lịch trình" giữ nguyên toggle con **Câu chuyện / Lịch trình gọn** (đúng Hình 14.5–14.7). Ghi vào MEMORY.md là đã sửa theo Hình 14.19, không giữ 6 tab của mục 4.4 nữa.

### 2. [NGHIÊM TRỌNG] Tab "Ngân sách" đặt sai chỗ — app thật không có tab này; bảng phân bổ 4 nhóm nằm trong tab Lịch trình

- **Agent đang làm (mục "Vòng kiểm chứng cuối" số 4):** "phân bổ 4 nhóm chi phí (Ăn uống / Di chuyển / Hoạt động / Khác) ở tab Ngân sách".
- **App thật (Hình 14.5):** bảng phân bổ nằm ở **đầu tab Lịch trình, chế độ "Câu chuyện"** — tổng "9,87 Tr đ · 822.342 VND / người", 4 nhóm: Ăn uống 2,68 Tr đ · Di chuyển 158 N đ · Hoạt động 2,9 Tr đ · Khác 4,13 Tr đ. Không có tab nào tên "Ngân sách".
- **Sửa thành:** xóa tab "Ngân sách", chuyển bảng phân bổ 4 nhóm + tổng tiền vào **đầu tab Lịch trình (chế độ Câu chuyện)**, đúng Hình 14.5. Tab thật tên **"Chi tiêu"** (Hình 14.19) — nếu tab Chi tiêu hiển thị danh sách chi phí thì giữ, nhưng bảng tổng/phân bổ 4 nhóm phải nằm ở Lịch trình như ảnh thật.

### 3. [NGHIÊM TRỌNG] Tab "Tổng quan" không tồn tại — thống kê + chip phân loại thuộc màn hình trip ĐƯỢC CHIA SẺ, không phải tab

- **Agent đang làm (mục "Vòng kiểm chứng cuối" số 4):** "chip phân loại điểm đến + thống kê tim/bình luận/lượt dùng ở tab Tổng quan".
- **App thật (Hình 14.4 — trip Huế 3N2D được chia sẻ):** màn hình này **không có tab nào cả** — là một trang cuộn: ảnh bìa → thẻ NGÀY 3 · ĐIỂM 27 · NGƯỜI 12 · MỖI NGƯỜI 822 N đ → tác giả + nút "Theo dõi" → 19 tim · 5 bình luận · 17 lượt dùng · 2036 lượt xem → 3 nút Video / Map / Copy (Copy màu hồng) → mô tả → "27 ĐIỂM ĐẾN" với chip phân loại (11 Nhà hàng, 5 Điểm tham quan, 4 Tâm linh, 2 Thiên nhiên, 2 Mua sắm, 1 Khách sạn, 1 Giải trí) → ô "Viết bình luận...".
- **Sửa thành:** xóa tab "Tổng quan". Làm riêng **màn hình trip được chia sẻ** (không tab, cuộn dọc) đúng Hình 14.4, gồm đủ: thẻ 4 chỉ số (NGÀY/ĐIỂM/NGƯỜI/MỖI NGƯỜI), thống kê 19 tim · 5 bình luận · 17 lượt dùng · 2036 lượt xem, 3 nút Video / Map / Copy, chip phân loại 7 nhóm với đúng số lượng (11/5/4/2/2/1/1), ô viết bình luận ở dưới. Đây là màn hình khác với chi tiết trip của chính mình (Hình 14.19, có 4 tab) — đừng gộp 2 loại trip này thành một màn hình.

### 4. [NGHIÊM TRỌNG] Tab Profile bị gộp nhầm với Cài đặt + lấy số liệu từ ảnh marketing

- **Agent đang làm (MEMORY.md §2 Phase 4, profile):** `profile_screen.dart` gồm "4 ô Ví / Thông báo / Sao / AI Credits theo Hình 14.12, Passport 18/34 tỉnh, Tùy chọn ngôn ngữ/dịch/VND/mã giới thiệu còn 3 ngày, chuyển theme Sáng/Tối/Hệ thống".
- **App thật:**
  - **Tab Profile thật (Hình 14.16):** rất đơn giản — tên "Tùng Công (Grunt)", @tungnguyen1562006, avatar + nút đổi ảnh, ★0, dòng giới thiệu mẫu, nút **"Viết bài"**, trạng thái trống "Chưa có bài đăng / Chuyến đi và đánh giá sẽ hiển thị tại đây", nút chat Pengoo nổi góc dưới phải. **Không có** bản đồ Passport, không có số liệu trips/check-ins, không có 4 ô Ví/Thông báo/Sao/500, không có mục ngôn ngữ/tiền tệ/theme.
  - **4 ô Ví / Thông báo / ★0 / 500 và các mục Ngôn ngữ, Tự động dịch, Tiền tệ VND, Quốc gia Việt Nam, Nhập mã giới thiệu, Giao diện, Nâng cao, Đóng góp địa điểm, Lời mời, Yêu cầu — tất cả đều thuộc màn hình CÀI ĐẶT (Hình 14.12)**, mở bằng icon bánh răng ở góc phải Profile, không phải nội dung của tab Profile.
  - **"Passport 18/34 tỉnh" lấy từ ảnh marketing Play Store (Hình 13.3)** — đó là hồ sơ của user khác ("quyen nguyen PRO"), ảnh ghép quảng cáo, không phải UI thật. Profile thật (Hình 14.16) không có mục Passport nào.
- **Sửa thành:** tách làm 2 màn hình riêng — (1) **Tab Profile** đúng Hình 14.16: tên, username, avatar + nút đổi ảnh, ★0, bio, nút **"Viết bài"** (đây là chỗ đăng bài — xem mục 6), trạng thái trống + Pengoo pixel-art, nút chat Pengoo nổi; (2) **Màn hình Cài đặt** đúng Hình 14.12: 4 ô Ví / Thông báo / ★0 / 500, mục "Tùy chọn" (Ngôn ngữ Tiếng Việt, Tự động dịch bài viết bật, Tiền tệ VND, Quốc gia của bạn Việt Nam, Nhập mã giới thiệu "Bạn còn 3 ngày", Giao diện, Nâng cao) và mục "Hoạt động của bạn" (Đóng góp địa điểm, Đóng góp của tôi, Lời mời, Yêu cầu). Xóa "Passport 18/34 tỉnh" khỏi Profile — khi nào có ảnh thật của Passport mới làm lại.

### 5. [NGHIÊM TRỌNG] Thiếu hẳn màn hình Thông báo

- **Agent đang làm:** không có `notifications_screen` nào trong log Phase 1–4. Ô "Thông báo" chỉ xuất hiện trong danh sách 4 ô của màn hình Cài đặt.
- **App thật (Hình 14.26):** màn hình "Thông báo" gồm thẻ nhắc "Đừng bỏ lỡ cuộc vui nào! 🎉" + nút **"Bật ngay"** màu hồng (kèm dòng "Lượt thích / Tin nhắn / Nhắc lịch"), 3 tab **Tất cả / Lời mời / Yêu cầu**, trạng thái trống "Chưa có thông báo nào cả" + Pengoo pixel-art.
- **Sửa thành:** làm màn hình Thông báo đúng Hình 14.26 (thẻ nhắc + nút "Bật ngay", 3 tab Tất cả / Lời mời / Yêu cầu, empty state Pengoo). Nút chuông trên các màn hình (Home, Feed, Bạn bè) và ô "Thông báo" trong Cài đặt phải mở ra màn hình này. Tab "Lời mời" / "Yêu cầu" liên quan tới lời mời tham gia trip — nối với luồng mời/tham gia trip.

### 6. [CAO] Thiếu camera trong app + bộ lọc — Check-in đang dùng "ảnh mock"

- **Agent đang làm (Phase 3, checkin):** `checkin_screen.dart` dùng "ảnh mock".
- **App thật (Hình 14.20):** camera trong app có giao diện riêng — nền đen, thông báo khi chưa cấp quyền ("Quyền camera đang tắt. Bật trong Cài đặt, hoặc chọn ảnh từ thư viện."), nút **"Chọn máy ảnh"**, tab bộ lọc **Du lịch / Màu máy / Film / Đen...**, chip lọc **Gốc / Biển / Đà Lạt / Phố cổ...**, nút chụp tròn ở giữa, nút thư viện + nút đổi camera 2 bên.
- **Sửa thành:** làm màn hình camera trong app đúng Hình 14.20 (nền đen, nút "Chọn máy ảnh", tab bộ lọc Du lịch/Màu máy/Film, chip lọc Gốc/Biển/Đà Lạt/Phố cổ, nút chụp + thư viện + đổi camera, thông báo khi chưa có quyền camera). Luồng Check-in phải mở camera thật này để chụp ảnh, không dùng ảnh mock.

### 7. [CAO] Check-in "+10 sao" là sai — 10 sao là phí MỞ TRIP MỚI, không phải thưởng check-in

- **Agent đang làm (Phase 3, checkin):** "địa điểm, ảnh mock, caption, 5 sao, công khai/riêng tư, **+10 sao**".
- **App thật / đặc tả:** đặc tả mục 4.6 ghi check-in được thưởng sao theo mức xác thực (ảnh chụp trong app + vị trí xác thực được nhiều sao nhất, **tối đa 50 sao/ngày**), không có con số "+10 sao" cho mỗi lần check-in. Con số **10 sao là phí mở trip mới** (đặc tả mục 4.11: "Mở trip mới tốn 10 sao"). Agent đã lấy nhầm con số phí mở trip gán thành thưởng check-in.
- **Sửa thành:** bỏ "+10 sao" khỏi màn hình Check-in. Hiển thị đúng quy tắc theo đặc tả mục 4.6: sao thưởng theo mức xác thực (ảnh trong app + GPS xác thực = cao nhất), tối đa 50 sao/ngày; ảnh từ thư viện thưởng thấp hơn. Không tự ghi con số thưởng cố định nào khi chưa có dữ liệu thật. (Phần đánh giá 5 sao + caption + công khai/riêng tư trong luồng check-in thì giữ, đúng đặc tả mục 4.6.)

### 8. [CAO] Nút "đăng bài" đặt sai chỗ — đăng bài đi qua Profile, không phải trong Feed

- **Agent đang làm (Phase 2, feed):** `feed_section.dart` có "đăng bài mock".
- **App thật:** menu nút + (Hình 14.13) KHÔNG có mục "Đăng bài"; nút đăng bài duy nhất thấy trong ảnh thật là nút **"Viết bài" trên tab Profile (Hình 14.16)**. Đặc tả mục 14.8 ghi rõ điểm này.
- **Sửa thành:** bỏ chức năng đăng bài khỏi Feed. Nút "Viết bài" nằm trên tab Profile (Hình 14.16) mới là chỗ đăng bài. Menu nút + giữ đúng 4 mục đã làm đúng (Check-in / Thêm chi tiêu / Tham gia chuyến đi / Tạo lịch trình).

### 9. [TRUNG BÌNH] "AI Credits" (số 500) chưa được xác nhận — agent ghi như fact

- **Agent đang làm:** `wallet_screen.dart` ("Sao, AI Credits...") và `profile_screen.dart` ("4 ô Ví / Thông báo / Sao / AI Credits") đều ghi "AI Credits" như tên chính thức của ô số 500.
- **App thật (Hình 14.12):** ô thứ 4 chỉ hiện số **500** với icon tia sáng (✨), không có nhãn chữ nào. Đặc tả mục 14.6 ghi rõ: "500 (điểm/AI credit — **chưa xác định chắc chắn là gì**, cần đối chiếu API /me)".
- **Sửa thành:** đừng ghi nhãn "AI Credits" như fact. Hiển thị ô thứ 4 đúng như ảnh thật: icon tia sáng + số 500, không gắn nhãn chắc chắn; ghi vào MEMORY.md là "chưa xác định — chờ đối chiếu API /me/ai-credits". Tương tự, ô sao trong Cài đặt hiện ★0 — giữ đúng số 0 như ảnh thật, đừng tự điền số khác.

### 10. [TRUNG BÌNH] "Hoạt động quanh Hà Nội" đặt nhầm vào Home — nó thuộc màn hình Khám phá; Home thật không có lời chào theo giờ

- **Agent đang làm:** `home_screen.dart` có "chào theo giờ" + "Hoạt động quanh {thành phố}" (mục "Vòng kiểm chứng cuối" số 2 còn ghi bổ sung mục này vào `home_screen.dart`).
- **App thật:** Hình 14.9 (Trang chủ/Bản đồ) mở đầu bằng **bản đồ + bottom sheet "Khuya rồi, ăn gì đây?"** (chip Ăn đêm / Đi uống / Hỏi Pengoo) rồi tới "Điểm đến quanh Hà Nội" — **không có lời chào "Hi, {tên}"** ở đầu màn hình. Mục **"Hoạt động quanh Hà Nội" thuộc màn hình Khám phá (Hình 14.10)**, cùng với "Đặc sản Hà Nội có gì ngon?" (Kem Tràng Tiền 4.4 (12.542), Bún chả 74 Hàng Quạt 4.3 (681)).
- **Sửa thành:** bỏ lời chào theo giờ khỏi đầu màn hình Home (hoặc kiểm chứng lại trên app thật nếu log cho rằng nó nằm ở chỗ khác). Chuyển mục "Hoạt động quanh {thành phố}" + "Đặc sản {thành phố} có gì ngon?" sang màn hình Khám phá đúng Hình 14.10. Màn hình Home giữ: chọn thành phố "Hà Nội", ô "Tìm địa điểm", chuông, bản đồ với ghim, chip Đề xuất / Bạn bè / Sự kiện, bottom sheet "Khuya rồi, ăn gì đây?", "Điểm đến quanh Hà Nội" (card có nút bookmark).

### 11. [TRUNG BÌNH] Tạo lịch trình bước 2–3: log không ghi chi tiết — cần đối chiếu code

- **Agent đang làm:** `create_trip_screen.dart` "4 bước, bước 1/4 chọn nhiều điểm đến 1 → 2 → 3 theo Hình 14.15" — chỉ mô tả bước 1.
- **App thật:**
  - **Bước 2/4 "Lên lịch thời gian" (Hình 14.17):** thẻ điểm đến "Hanoi", lịch tháng 12/2026, hướng dẫn "Chạm ngày bắt đầu, rồi chạm ngày kết thúc. Đi trong ngày thì chạm cùng một ngày hai lần.", nút "Quay lại" / "Tiếp tục" (hồng).
  - **Bước 3/4 "Ngân sách" (Hình 14.18):** chọn Tiền tệ "₫ VND - Việt Nam Đồng", ô "Ngân sách (không bắt buộc)" + chip nhanh **1.000.000 / 3.000.000 / 5.000.000 / 10.000.000 / 20.000.000 VND**.
  - Thanh tiến trình 4 đoạn (bước 1: 1/4, bước 2: 2/4, bước 3: 3/4). Bước 4/4 chưa có ảnh thật.
- **Sửa thành:** đối chiếu code `create_trip_screen.dart` với Hình 14.17–14.18 — bắt buộc có: lịch tháng với hướng dẫn chạm ngày bắt đầu/kết thúc, chọn tiền tệ VND, ô ngân sách không bắt buộc + đúng 5 chip nhanh (1M/3M/5M/10M/20M VND), nút Quay lại/Tiếp tục, thanh tiến trình 4 đoạn. Bước 4/4 chưa có ảnh thật — làm màn hình xem lại/xác nhận theo suy luận hợp lý và ghi "Đã tự quyết" vào MEMORY.md.

### 12. [TRUNG BÌNH] Chi tiết địa điểm: log không ghi các chi tiết đặc trưng — cần đối chiếu code

- **Agent đang làm:** chỉ ghi có `place_detail_screen.dart`, không mô tả nội dung.
- **App thật (Hình 14.23–14.25, Hồ Hoàn Kiếm):** dòng "Tên gốc: Hồ Hoàn Kiếm", địa chỉ, ★4.7 (12.641), chip "Thiên nhiên", link **"Có trong 154 lịch trình >"**, "Xem chi tiết >", thư viện ảnh, mô tả tiếng Anh + "Xem thêm", 2 mục thu gọn **"Bản đồ"** và **"Bài viết"**, mục **"Tour & Hoạt động"** (Thang Long Water Puppet Show 119.802 VND ★4.5 (3.300); Hanoi Sightseeing Double-Decker Bus 135.600 VND ★4.3 (2.500)), nút **"Check-in" viền đứt**, bài đánh giá (5 sao + "Không gian ★5" + ảnh), bottom sheet **"Lưu hoặc thêm"** (ô "Vì sao bạn lưu nơi này? Món nên thử, ai giới thiệu...", 2 lựa chọn "Thêm vào chuyến đi" / "Lưu lại"), nút + hồng góc dưới phải, 3 nút trên cùng (chia sẻ, Google Maps, ⋮).
- **Sửa thành:** đối chiếu code `place_detail_screen.dart` với Hình 14.23–14.25 và bổ sung đủ các thành phần trên — nhất là "Tên gốc", "Có trong 154 lịch trình", "Tour & Hoạt động" kèm giá VND, nút "Check-in" viền đứt, và bottom sheet "Lưu hoặc thêm" (Thêm vào chuyến đi / Lưu lại). Nếu màn hình hiện tại thiếu các thành phần này thì bổ sung.

### 13. [TRUNG BÌNH] Đăng nhập bằng email chưa có căn cứ — app thật chỉ thấy nút Google/Apple

- **Agent đang làm (Phase 1, auth):** `auth_screen.dart` có "email đăng nhập/đăng ký, nút Google/Apple mock, 'Bỏ qua đăng nhập'".
- **App thật / đặc tả:** endpoint auth trong đặc tả mục 5 chỉ có `/auth/google`, `/auth/logout`, `/auth/refresh` (đăng nhập Google); asset trong APK có `google.png` và `apple.png` cho nút đăng nhập. Không có bằng chứng nào về đăng nhập bằng email. Đặc tả mục 3.1 chỉ ghi "Đăng nhập/Đăng ký (có 'Bỏ qua đăng nhập')" mà không nói phương thức email.
- **Sửa thành:** kiểm chứng lại trên app thật: nếu app thật chỉ có Google/Apple thì bỏ form email khỏi màn hình đăng nhập, chỉ giữ nút Google + Apple + "Bỏ qua đăng nhập". Nếu app thật có đăng nhập email thì ghi rõ nguồn (ảnh chụp) vào MEMORY.md.

### 14. [TRUNG BÌNH] Thẻ thời tiết + City Stories trong Feed chưa thấy trong ảnh thật

- **Agent đang làm (Phase 2, feed):** `feed_section.dart` có "thẻ thời tiết, City Stories".
- **App thật (Hình 14.1, 14.3, 14.7):** không thấy thẻ thời tiết hay City Stories trong các ảnh Feed đã chụp. Đặc tả mục 4.3 ghi 2 thành phần này theo suy luận từ code (endpoint `/weather`, `/city-stories`), không phải từ ảnh thật.
- **Sửa thành:** kiểm chứng trên app thật: nếu Feed thật không có thẻ thời tiết/City Stories ở vị trí agent đang đặt thì bỏ hoặc dời xuống đúng vị trí; nếu có thì ghi rõ vị trí (trên/dưới tab nào) vào MEMORY.md. Đừng đặt 2 thành phần suy luận từ code lên đầu Feed khi ảnh thật không có.

### 15. [THẤP] "Trừ 10 AI credits" cho mỗi lần tạo AI Trip — con số 10 không có trong đặc tả

- **Agent đang làm (Backend MVP):** `/v1/api/ai-trip-generations/stream` "(trừ 10 AI credits)".
- **App thật / đặc tả:** đặc tả mục 4.4 chỉ ghi tạo trip bằng AI "tốn AI credits", không nêu con số. Không có căn cứ cho số 10.
- **Sửa thành:** bỏ con số 10 khỏi code và MEMORY.md (hoặc ghi rõ là số tạm tự đặt để demo, chờ dữ liệu thật). Tương tự, đừng ghi con số cụ thể nào cho giá marketplace/PRO/AI credits khi đặc tả chưa có số.

### 16. [THẤP] Endpoint `/saved-places/toggle` — tên này không có trong đặc tả

- **Agent đang làm (Backend MVP):** liệt kê `/v1/api/saved-places/toggle` là endpoint hoạt động thật.
- **App thật / đặc tả (mục 5, nhóm /saved-places):** chỉ có `/saved-places/overview`, `/saved-places/recent`, `/saved-places/remove` (và `/saved-places/places/r` bị cắt chuỗi). Không có endpoint nào tên `toggle`.
- **Sửa thành:** đổi tên endpoint theo đúng đặc tả (lưu/bỏ lưu dùng `/saved-places/remove` + `/saved-places/overview` hoặc `/saved-places/recent` theo đúng hành vi), và sửa cả `RemoteExploreRepository` phía Flutter cho khớp. Đừng tự đặt tên endpoint mới — tên phải khớp với app gốc để sau này nối server thật không phải viết lại.

### 17. [THẤP] Dòng "Bước tiếp theo: Bắt đầu Phase 2" là log cũ chưa cập nhật

- **Agent đang làm (MEMORY.md §6):** "Bước tiếp theo — Bắt đầu Phase 2", trong khi §1 đã đánh dấu Phase 2–4 hoàn thành.
- **Sửa thành:** cập nhật MEMORY.md §6 thành bước tiếp theo thật sự sau Phase 4 (ví dụ: sửa các lệch trong audit này, rồi build release + kiểm thử trên điện thoại thật). Đây chỉ là log cũ, không phải việc cần làm — nhưng log sai sẽ làm các session sau đi nhầm hướng, nên sửa ngay.

### 18. [CHƯA KIỂM CHỨNG ĐƯỢC — cần mở app thật đối chiếu] Các màn hình log có ghi nhưng không có ảnh thật

Những mục này agent có ghi trong log nhưng không có ảnh thật nào để đối chiếu, nên audit không kết luận đúng/sai được — cần người dùng mở app thật kiểm tra:

- **Tracker** (`tracker_screen.dart`, ghi GPS mock + timer + quãng đường): đặc tả mục 4.1 ghi Home có FAB "Ghi hành trình", nhưng **ảnh thật Hình 14.9 không thấy FAB này** (chỉ có nút + ở bottom nav). Kiểm tra xem nút vào Tracker nằm ở đâu trong app thật.
- **Quest/AR** (`quest_screen.dart`, gợi ý nóng/lạnh, quét QR mock): không có ảnh thật. Đặc tả mục 4.8 có AR (QuestArMarker/Object/Clip) — kiểm tra xem agent có làm phần AR không (log không nhắc).
- **Marketplace** (`marketplace_screen.dart`, tab Khách sạn/Hoạt động, giỏ hàng, "nút Klook mock"): không có ảnh thật của màn hình Marketplace riêng. Lưu ý: tour có giá VND xuất hiện trong **chi tiết địa điểm (Hình 14.24)**, không phải trong Marketplace — kiểm tra xem agent có đặt tour vào đúng chỗ không.
- **AI Trip** (`ai_trip_screen.dart`, stream từng ngày → lưu thành Trip): không có ảnh thật của luồng tạo trip bằng AI.
- **Tham gia chuyến đi / Join trip** (`join_trip_screen.dart`): không có ảnh thật của màn hình này (chỉ biết nó là 1 trong 4 mục menu +).
- **Travel book**: log không nhắc tới — đặc tả mục 4.12 có tạo sách ảnh + xuất PDF. Kiểm tra xem agent đã làm chưa; nếu chưa thì ghi vào danh sách còn thiếu.
- **Onboarding 4 slide "đúng text mục 3.1"**: log khẳng định đúng text nhưng audit này không trích được bảng text onboarding từ đặc tả để đối chiếu — cần kiểm tra lại text từng slide với ảnh onboarding trong APK (Hình 13.10–13.13).
- **Map style "Địa hình"** (`map_screen.dart` chuyển style Tiêu chuẩn/Địa hình): không có căn cứ trong ảnh thật hay đặc tả; bản đồ thật dùng style sáng (đặc tả mục 13.4). Nếu giữ thì ghi rõ là tự thêm, không phải của app gốc.

---

## (b) Những thứ agent làm ĐÚNG — đừng sửa lung tung

1. **Shell + bottom nav (Phase 1, mục "Đã tự quyết"):** `StatefulShellRoute` 4 nhánh (Home / Map / Chat / Profile) + nút + hồng ở giữa mở menu đúng 4 mục **Check-in / Thêm chi tiêu / Tham gia chuyến đi / Tạo lịch trình**, nút + đổi thành ✕ đỏ khi mở, nền mờ đi — khớp đúng Hình 14.13 và đặc tả mục 14.7.
2. **Màu + font + mascot:** primary `#10A3FE`, nền tối `#0A0F1D` (đặc tả mục 7), font Be Vietnam Pro (đúng gợi ý mục 7.2, hỗ trợ tiếng Việt), mascot Pengoo tự vẽ vector (không copy file ảnh gốc) — đúng hướng.
3. **Chat 5 tab (Hình 14.11):** Tất cả / Chưa đọc / Nhóm / Tin nhắn / Đặt chỗ — khớp đúng ảnh thật; hội thoại Pengoo + `AssistantProposal` card khớp đặc tả mục 4.10.
4. **Feed:** tab "Dành cho bạn / Bạn bè", chip lọc (Chuyến đi / Nhà hàng / Đồ uống / Tham quan / Lưu trú), card bài đăng có 4 chỉ số con (Đồ ăn / Giá cả / Không gian / Dịch vụ), Top tích cực tuần này + empty state Pengoo ở tab Bạn bè (Hình 14.1, 14.8) — đúng.
5. **Thêm chi phí (Hình 14.14):** đủ 6 nhóm (Ăn uống / Di chuyển / Lưu trú / Hoạt động / Mua sắm / Khác), chia tiền kiểu Splitwise ("Chỉ mình bạn — thêm người để chia tiền như Splitwise"), quét hóa đơn, nút mờ khi thiếu trường bắt buộc — đúng.
6. **Tạo lịch trình bước 1 (Hình 14.15):** chọn nhiều điểm đến theo thứ tự 1 → 2 → 3 — đúng.
7. **Home/Map (Hình 14.9):** chọn thành phố "Hà Nội", ô "Tìm địa điểm", chuông, chip Đề xuất / Bạn bè / Sự kiện, bottom sheet "Khuya rồi, ăn gì đây?" (Ăn đêm / Đi uống / Hỏi Pengoo), "Điểm đến quanh Hà Nội" với card có nút bookmark — đúng.
8. **Khám phá (Hình 14.10):** "Đặc sản Hà Nội có gì ngon?" (Kem Tràng Tiền 4.4 (12.542), Bún chả 74 Hàng Quạt 4.3 (681)) và "Hoạt động quanh Hà Nội" + chip "Bản đồ" — đúng nội dung (chỉ sai vị trí đặt, xem mục 10 phần (a)).
9. **Lịch trình gọn (Hình 14.6–14.7):** timeline theo giờ + giá từng điểm dừng + nút + ở mỗi dòng + toast "Đã thêm" ở đầu màn hình; tổng tiền ngày đang chọn ("4,29 Tr đ" cho Ngày 1) — đúng.
10. **Phân bổ ngân sách đúng số liệu (Hình 14.5):** Ăn uống 2,68 Tr đ · Di chuyển 158 N đ · Hoạt động 2,9 Tr đ · Khác 4,13 Tr đ, tổng 9,87 Tr đ / 822.342 VND/người — đúng số, chỉ sai vị trí đặt (xem mục 2 phần (a)).
11. **Check-in 2 bước (Hình 14.21–14.22):** tìm địa điểm ("Tìm quán, địa danh, địa chỉ...") → bản đồ + caption + "Tiếp tục" — đúng luồng (chỉ sai phần thưởng sao, xem mục 7 phần (a)).
12. **Nền tảng kỹ thuật:** `minSdk 24`, đổi `android:label` thành `OnDetour`, Dio tách riêng + JWT refresh, Mock/Remote repository tách riêng (đổi được sang backend thật bằng `--dart-define`), `flutter analyze` sạch + build debug APK thành công ở cả 4 phase — đúng quy trình.
13. **Các mục "Đã tự quyết" về shell/màu/font/mascot** đều có căn cứ ảnh thật và đã ghi rõ lý do trong MEMORY.md — cách làm đúng, chỉ cần áp dụng cùng cách này cho các quyết định khác (ví dụ bước 4/4 Tạo lịch trình, số AI credits).

---

## (c) Nhận xét về Backend MVP — nó là server viết lại chạy local, KHÔNG phải server thật

**Bản chất:** backend trong thư mục `backend/` (FastAPI + SQLite + JWT, chạy tại `http://127.0.0.1:8000` trên PC của bạn, điện thoại nối qua `adb reverse`) là **server do agent tự viết lại từ đầu**, không phải server thật của OnDetour. Nó chỉ chạy được khi: PC bật backend + điện thoại cắm USB + build app với `--dart-define=USE_MOCK_DATA=false`. Rút cáp USB hoặc tắt backend là app mất dữ liệu. Không có dữ liệu thật nào trong đó (database tự seed).

**Độ phủ endpoint — khoảng 20–25 / 180 endpoint (~11–14%):**

| Nhóm | Đặc tả mục 5 có | Backend MVP có | Ghi chú |
|---|---|---|---|
| auth | 4 | ~3 (`/auth/*`) | Khớp |
| users | 10 | 2 (`/users/me`, `/users/top-active`) | Thiếu 8 (tìm kiếm, chặn, avatar, cài đặt, hồ sơ theo id...) |
| places | 5 | 1 (`/places/search`) | Thiếu trending, map-tiles, sub-type-counts |
| saved-places | 4 | 1 (`/saved-places/toggle` — tên này không có trong đặc tả, xem mục 16 phần (a)) | Sai tên |
| foods | 1 | 1 | Khớp |
| weather | 1 | 1 | Khớp |
| posts | 4 | 1 (`/posts/feed`) | Thiếu following, tạo bài... |
| content-comments | 2 | có (nhóm) | Khớp nhóm |
| checkins | 12 | 1 (`/checkins`) | Thiếu 11 (feed, following, videos, visited-wards, mine, context...) |
| trips | 5 | có (nhóm `/trips/*`) | Khớp nhóm (cần kiểm tra đủ invitations/join-by-code/access-requests) |
| settlements | 1 | 1 | Khớp |
| wallet | 3 | 1 (`/wallet`) | Thiếu converted, reminders |
| public | 14 | 1 (`/public/marketplace-activities`) | Thiếu 13 (configs, geo, hotels, trips, users...) |
| marketplace-cart | 2 | có (nhóm) | Khớp nhóm |
| activity-orders | 1 | 1 | Khớp |
| assistant | 5 | có (`/assistant/conversations/*`) | Thiếu profile, proposals |
| ai-trip-generations | 3 | 1 (`/stream`) | Thiếu active; "trừ 10 credits" không có căn cứ (mục 15 phần (a)) |
| **0 endpoint — thiếu hoàn toàn (34 nhóm)** | — | 0 | activity-bookings, ai-trips (eligibility), book (travel book), city-stories, consents, contributions, devices (push), events, expenses (quét hóa đơn), feed, files (upload), following (moments), goong (proxy bản đồ VN), hotel-bookings, location-images, marketplace-chat, me (sao/AI credits/subscription/tracks/quest-runs), meetups, notifications, partner, partner-onboarding, passport, personal-expenses, place-edit-suggestions, quests, quest-builder, quest-runs, referrals, reports, reviews, routes, saved-categories, saved-posts, search, social-location, ws (WebSocket realtime) |

**3 giới hạn lớn cần hiểu rõ:**

1. **Client viết theo API tự bịa, không khớp server thật.** Tên field JSON thật của 332 model chưa từng khôi phục được (đặc tả mục 12: chỉ có tên class từ `fromJson`). Agent tự đặt tên field cho cả backend lẫn `Remote*Repository` phía Flutter, nên 2 phía khớp nhau — nhưng không có gì đảm bảo khớp với server thật. Dù sau này tìm được base URL thật (`onestudy.id.vn` mới chỉ là host deep link, chưa phải base URL), app vẫn gần như chắc chắn **không gọi được server thật** nếu không capture traffic thật để đối chiếu request/response rồi viết lại client. `pytest 4/4 pass` chỉ chứng tỏ backend tự viết chạy được với chính nó.
2. **Logic server là suy luận, không phải thật.** Splitwise quyết toán, "50 sao/ngày", trừ AI credits, giá marketplace/PRO — đều là agent tự cài đặt theo mô tả chữ trong đặc tả, chưa từng kiểm chứng với server thật. Đặc biệt 2 con số "+10 sao" check-in và "trừ 10 AI credits" không có căn cứ trong đặc tả (xem mục 7 và 15 phần (a)).
3. **Thiếu toàn bộ mảng realtime + hệ thống:** không có WebSocket (`/v1/api/ws`), không có push notification (nhóm `/devices`, `/notifications`), không upload file (`/files/*`), không có Goong proxy, không có Passport, Quest, Partner, Referrals, Reviews, Book (travel book). Những mảng này chiếm phần lớn 180 endpoint — muốn thành app thật thì đây mới là phần việc lớn còn lại, không phải vài màn hình UI.

**Kết luận phần (c):** Backend MVP có giá trị làm "server giả chạy local" để demo luồng end-to-end (đăng nhập → xem feed/trip → tạo đơn → chat AI mock) trên máy của bạn, nhưng **đừng gọi nó là "backend thật"** và đừng đánh giá độ hoàn thiện của app dựa trên nó. Muốn nối server thật thì bước bắt buộc tiếp theo là capture traffic từ app gốc trên điện thoại để lấy base URL + format request/response thật, rồi viết lại client theo đó.
