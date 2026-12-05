# Thiết kế tính năng Mời bạn bè + Chia chi phí — OnDetour/GoRoute

Ngày: 05/12/2026. Căn cứ: đặc tả mục 14 (ảnh thật), hợp đồng API `api-contract-draft.md`, `antigravity-audit.md`.
Quy ước ghi chú trong file này:

- **Đã có trong ảnh thật** — hành vi/nhãn đã thấy trên ảnh chụp thật, làm đúng y như vậy.
- **Thiết kế mới** — chưa có ảnh thật, do bản thiết kế này đề xuất (ghi rõ để agent Antigravity biết đây là quyết định mới, không phải hành vi app gốc).
- **SUY LUẬN** — suy ra từ tên endpoint/model trong hợp đồng API, chưa kiểm chứng bằng traffic thật.

---

## 1. Mời bạn bè

### 1.1. Các cách mời

| Cách mời | Nội dung gửi đi | Dùng khi nào |
|---|---|---|
| Deep link | Link `https://onestudy.id.vn/trip/join?code=XXXXXX` (SUY LUẬN — host lấy từ deep link đã thấy trong APK; xác nhận lại khi bắt traffic) + scheme `ondetour://trip/join?code=XXXXXX` (thiết kế mới) | Chia sẻ qua bất kỳ app chat nào; người nhận bấm link là mở thẳng màn hình tham gia |
| Mã QR | QR mã hóa deep link trên; quét bằng camera trong app (màn "Tham gia chuyến đi") hoặc app camera thường | Gặp trực tiếp, đi chung xe, dán ở homestay/quán |
| Mã tham gia 6 ký tự | 6 ký tự chữ + số, không phân biệt hoa/thường, loại bỏ ký tự dễ nhầm (`0`/`O`, `1`/`I`/`l`). Ví dụ: `HUE3K9` | Đọc miệng, nhắn tin ngắn, ghi lên bảng |
| Chia sẻ qua chat | Share sheet hệ thống: Zalo, Messenger, Facebook, SMS, copy link | Mời người đã quen, không cần biết username của họ trong app |
| Mời trực tiếp trong app | Tìm theo username/email/người đang theo dõi → gửi lời mời tới tài khoản đó | Mời bạn đã có trong app; lời mời hiện ở tab "Lời mời" của người nhận |

Lưu ý: **mã tham gia trip khác mã giới thiệu** (referral). Mã giới thiệu nằm ở Cài đặt ("Bạn còn 3 ngày để nhập mã giới thiệu", Hình 14.12), dùng để nhận thưởng — không dùng để vào trip. Đừng gộp 2 loại mã này thành một màn hình.

### 1.2. Vai trò và quyền

Căn cứ đặc tả: mời bằng email/username, mã mời, QR; phân quyền owner / editor / viewer; duyệt yêu cầu tham gia; liên kết tài khoản cho khách (guest); rời trip; xóa trip (chỉ owner).

| Quyền | Chủ trip | Quản trị viên (= editor) | Thành viên | Khách xem (= viewer) | Khách chưa đăng ký (guest) |
|---|:---:|:---:|:---:|:---:|:---:|
| Xem trip, lịch trình, chi phí, kỷ niệm | ✓ | ✓ | ✓ | ✓ | ✓ (chỉ trip được chia sẻ công khai qua link) |
| Thêm/sửa hoạt động trong lịch trình | ✓ | ✓ | ✗ | ✗ | ✗ |
| Thêm chi phí | ✓ | ✓ | ✓ | ✗ | ✗ |
| Sửa/xóa chi phí của mình | ✓ | ✓ | ✓ | ✗ | ✗ |
| Sửa/xóa chi phí của người khác | ✓ | ✓ | ✗ | ✗ | ✗ |
| Mời thành viên mới | ✓ | ✓ | ✗ | ✗ | ✗ |
| Duyệt / từ chối yêu cầu tham gia | ✓ | ✓ | ✗ | ✗ | ✗ |
| Đổi vai trò người khác | ✓ | ✗ | ✗ | ✗ | ✗ |
| Xóa thành viên | ✓ | ✓ (không xóa được chủ trip và quản trị viên khác) | ✗ | ✗ | ✗ |
| Rời trip | — (phải chuyển quyền chủ trip trước) | ✓ | ✓ | ✓ | — |
| Xóa trip | ✓ | ✗ | ✗ | ✗ | ✗ |
| Đổi cài đặt trip (riêng tư/công khai, bật/tắt duyệt, tạo mã mới) | ✓ | ✗ | ✗ | ✗ | ✗ |

- Vai trò mặc định khi tham gia: **Thành viên**.
- Chủ trip có thể nâng/hạ vai trò bất kỳ lúc nào từ màn hình Thành viên.
- Khách (guest) bấm "Tham gia" trên trip được chia sẻ → app bắt đăng nhập/đăng ký trước (liên kết tài khoản), rồi mới cho xin tham gia — không cho guest vào thẳng trip riêng tư.

### 1.3. Duyệt tham gia, hết hạn mã, giới hạn (thiết kế mới)

| Mục | Quy tắc đề xuất |
|---|---|
| Duyệt tham gia | Toggle "Duyệt thành viên mới" trong cài đặt trip. Mặc định **BẬT** với trip riêng tư, **TẮT** với trip công khai. Khi bật: yêu cầu vào tab "Yêu cầu" chờ chủ trip/quản trị viên duyệt. Khi tắt: vào thẳng, chủ trip chỉ nhận thông báo. |
| Mã tham gia | Mỗi trip chỉ có **1 mã đang hiệu lực**. Mặc định hiệu lực **30 ngày** kể từ ngày tạo. Chủ trip bấm "Tạo mã mới" → mã cũ vô hiệu ngay, mã mới sinh ngẫu nhiên. Hiển thị ngày hết hạn cạnh mã. |
| Lời mời trực tiếp | Hết hạn sau **7 ngày** nếu người nhận không trả lời → tự động thu hồi, báo cho người mời. |
| Yêu cầu xin tham gia | Hết hạn sau **7 ngày** nếu không được duyệt → tự động từ chối, báo cho người xin. |
| Giới hạn số người | Tối đa **50 thành viên/trip** (thiết kế mới — chưa có căn cứ từ app gốc; trip mẫu Huế 3N2D có 12 người). Khi đầy: nút mời ẩn, hiện "Trip đã đủ 50 người". |
| Chuyển quyền chủ trip | Chủ trip rời trip → bắt buộc chọn 1 quản trị viên/thành viên làm chủ mới trước khi rời. Nếu trip chỉ còn 1 người thì trip tự xóa (hỏi xác nhận trước). |

### 1.4. Luồng màn hình (theo thứ tự)

**Luồng A — Chủ trip mời người khác:**

1. Chi tiết trip (4 tab, Hình 14.19) → chạm dòng **"NGƯỜI ĐI 12"** hoặc stack avatar ở đầu màn hình (thiết kế mới — chưa có ảnh thật của thao tác này) → màn hình **Thành viên**.
2. Màn hình **Thành viên**: danh sách thành viên (avatar, tên, vai trò, số tiền đã trả / còn nợ), nút **"Mời"** màu hồng.
3. Màn hình **Mời**: 4 ô theo thứ tự — (1) **Sao chép link** (deep link), (2) **Mã QR** (hiện QR + nút lưu ảnh), (3) **Mã tham gia** 6 ký tự + nút sao chép + ngày hết hạn + nút "Tạo mã mới", (4) **Chia sẻ qua...** (share sheet) và **Tìm người để mời** (ô tìm username/email/người đang theo dõi → gửi lời mời trực tiếp).
4. Người được mời nhận link/mã → Luồng B.

**Luồng B — Người được mời / người lạ tự tham gia:**

1. Mở menu nút **+** → **"Tham gia chuyến đi"** (đã có trong ảnh thật, Hình 14.13) → màn hình **Tham gia chuyến đi**.
2. Màn hình **Tham gia chuyến đi** (thiết kế mới — chưa có ảnh thật): ô nhập mã 6 ký tự + nút **"Quét QR"** (mở camera) + tự nhận mã từ clipboard (nếu vừa copy mã) + nút **"Dán link"**.
3. Nhập mã/link hợp lệ → màn hình **Xem trước trip**: tên trip, ngày đi, điểm đến, số người, tên chủ trip, riêng tư/công khai → nút **"Xin tham gia"**.
4. Nếu trip bật duyệt → trạng thái **"Đang chờ duyệt"** (có thể hủy yêu cầu). Nếu tắt duyệt → vào thẳng trip, hiện toast "Đã tham gia chuyến đi". Chủ trip nhận thông báo trong cả 2 trường hợp.

**Luồng C — Xử lý lời mời / yêu cầu (đã có trong ảnh thật, Hình 14.26 + Hình 14.12):**

1. **Thông báo** → tab **"Lời mời"**: lời mời tôi nhận được (tên trip, người mời, ngày đi) → nút **Chấp nhận / Từ chối**.
2. **Thông báo** → tab **"Yêu cầu"**: người xin vào trip của tôi (tên, avatar, trip nào) → nút **Duyệt / Từ chối**.
3. **Cài đặt** → mục "Hoạt động của bạn" → **"Lời mời" / "Yêu cầu"** mở đúng 2 tab trên.
4. Sau khi chấp nhận/duyệt: người tham gia xuất hiện trong màn hình Thành viên với vai trò Thành viên; số "NGƯỜI ĐI" trên trip tăng lên.

---

## 2. Chi phí — tối ưu các tùy chọn chia

### 2.1. Form thêm chi phí

Đã có trong ảnh thật (Hình 14.14): Số tiền * (VND), Mô tả *, Nhóm chi phí * (6 nhóm: Ăn uống / Di chuyển / Lưu trú / Hoạt động / Mua sắm / Khác), Ngày chi (mặc định hôm nay), Chia với * (mặc định chỉ mình bạn — "thêm người để chia tiền như Splitwise"), Hóa đơn, nút **Quét hóa đơn** và nút **Thêm chi tiêu** (mờ khi còn thiếu trường bắt buộc).

Bổ sung (thiết kế mới, giữ đúng form gốc):

- Ô **Chế độ chia** (mặc định "Chia đều") — đổi chế độ thì hiện ngay dòng **"Mỗi người: X VND"** cập nhật trực tiếp khi gõ số tiền.
- Ô **Người trả** (mặc định là tôi; chạm để đổi sang thành viên khác hoặc "Nhiều người cùng trả").
- Chip nhanh dưới ô "Chia với": **"Tất cả 12 người"** · **"Chỉ mình tôi"** (chi phí riêng) · **"Trừ tôi ra"**.
- Nút **"Thêm chi tiêu"** chỉ sáng khi đủ: số tiền > 0, có mô tả, đã chọn nhóm, đã chọn ít nhất 1 người chia.

### 2.2. Các chế độ chia

| Chế độ | Cách tính | Ví dụ: khoản 1.200.000 VND, 4 người (A, B, C, D) | Khi nào dùng |
|---|---|---|---|
| **Đều nhau** (mặc định — đã có trong ảnh thật) | Tổng / số người chia | Mỗi người 300.000 | Mặc định cho mọi khoản chung |
| **Số tiền chính xác** | Nhập tay từng người; tổng các ô phải bằng tổng khoản (app báo đỏ + chặn lưu nếu lệch) | A 500.000, B 300.000, C 250.000, D 150.000 | Ai ăn/tiêu nhiều trả nhiều |
| **Theo %** | Nhập % từng người; tổng phải = 100% (app tự chuẩn hóa phần dư vào người cuối) | A 40%, B 30%, C 20%, D 10% → 480.000 / 360.000 / 240.000 / 120.000 | Chia theo thỏa thuận tỷ lệ |
| **Theo cổ phần (shares)** | Mỗi người 1..n phần; mỗi phần = tổng / tổng số phần | A 2 phần, B/C/D 1 phần → mỗi phần 240.000 → A 480.000, còn lại 240.000 | Gia đình (trẻ em tính nửa phần = 0,5), nhóm có người đóng gấp đôi |
| **Theo món** (mới) | Gán từng món trong hóa đơn cho người (1 món có thể chia nhiều người); món chưa gán ai thì chia đều | Hóa đơn ăn: món A 400.000 cho A+B, món B 800.000 cho cả 4 → A 400.000, B 400.000, C 200.000, D 200.000 | Hóa đơn ăn chung nhiều món, mỗi người gọi món khác nhau |

Quy tắc chung: mọi chế độ đều quy về **số tiền từng người phải trả** (lưu dạng VND nguyên, không lưu %). Đổi chế độ sau khi đã nhập → giữ lại số tiền đã nhập nếu đổi được, không thì reset về "Đều nhau" và báo rõ.

### 2.3. Người trả: 1 người hoặc nhiều người cùng trả

| Kiểu | Cách làm | Ví dụ |
|---|---|---|
| **1 người trả** (mặc định) | Chọn 1 thành viên trong ô "Người trả" | kimdidau trả 1.090.000 tiền cơm → 11 người còn lại nợ kimdidau |
| **Nhiều người cùng trả** (mới) | Bật "Nhiều người cùng trả" → nhập số tiền từng người đã trả trước, tổng phải bằng tổng khoản | Khoản 1.200.000: A trả trước 700.000, B trả trước 500.000 → phần mỗi người phải gánh vẫn chia theo chế độ đã chọn, trừ đi phần đã trả trước |

### 2.4. Quét hóa đơn

- **V1 — mock trước (làm ngay):** bấm "Quét hóa đơn" → chọn chụp ảnh / thư viện → hiện loading 1–2 giây → trả về kết quả mock: số tiền, mô tả, nhóm chi phí gợi ý, độ tin cậy (ví dụ 87%) → điền sẵn vào form, người dùng xác nhận/sửa rồi mới lưu. Ghi rõ trong code là mock.
- **V2 — OCR thật:** dùng ML Kit Text Recognition on-device (miễn phí, không cần server): đọc số tiền (dòng có "Tổng", "Total", số lớn nhất có "đ"/"VND"), tên quán (dòng đầu), gợi ý nhóm chi phí theo từ khóa (quán ăn → Ăn uống, "taxi/grab" → Di chuyển). Độ tin cậy < 70% thì để trống số tiền, bắt người dùng nhập tay.

### 2.5. Hiển thị tiền VND — đúng như ảnh thật

| Quy tắc | Ví dụ |
|---|---|
| < 1.000.000 VND → hiển thị "N đ" (nghìn đồng), làm tròn tới nghìn khi hiển thị ngắn | 822.342 → **"822 N đ"**; 158.000 → **"158 N đ"**; 200.000 → **"200 N đ"** |
| ≥ 1.000.000 VND → hiển thị "Tr đ" (triệu đồng), 2 số thập phân | 1.090.000 → **"1,09 Tr đ"**; 9.868.104 → **"9,87 Tr đ"**; 2.680.104 → **"2,68 Tr đ"** |
| Số chính xác luôn hiện ở màn chi tiết | "822.342 VND" (đầy đủ, không rút gọn) |
| Nhập tiền | Bàn phím số, tự nhóm 3 chữ số khi gõ (`1.090.000`); mặc định VND; v1 chưa cho nhập ngoại tệ |
| Dấu thập phân kiểu Việt Nam | Dấu phẩy: `2,68 Tr đ` (không dùng dấu chấm kiểu Mỹ) |

Lưu ý: các số nhóm trong ảnh thật (2,68 Tr / 158 N / 2,9 Tr / 4,13 Tr) **đã làm tròn hiển thị** nên cộng lại chỉ ra 9.868.000, trong khi số "822.342 VND/người" cho thấy tổng gốc là 9.868.104 (822.342 × 12). Chênh 104 VND là do làm tròn hiển thị — **sổ cái luôn lưu số chính xác, chỉ hiển thị mới làm tròn** (xem mục 2.6 và 3).

### 2.6. Ví dụ tính tay đầy đủ — trip Huế 3N2D 2026 (số thật từ Hình 14.5–14.7)

Trip: Huế 3N2D 2026, 13.11 → 15.11.2026, **12 người** (kimdidau + 11 người), tổng hiển thị **9,87 Tr đ**, **822.342 VND/người**.

**Bước 1 — Sổ cái: 8 khoản chi (tổng = 9.868.104 VND)**

| # | Khoản chi | Nhóm | Người trả | Số tiền (VND) | Chia cho |
|---|---|---|---|---|---|
| E1 | Cơm niêu Chạn (trưa ngày 1) | Ăn uống | kimdidau | 1.090.000 | 12 người |
| E2 | Bánh bèo Hương (sáng ngày 2) | Ăn uống | An | 285.000 | 12 người |
| E3 | Chè Hẻm + ăn khuya (tối ngày 2) | Ăn uống | Bình | 1.305.104 | 12 người |
| E4 | Taxi sân bay → khách sạn | Di chuyển | Chi | 158.000 | 12 người |
| E5 | Vé Lăng Tự Đức (nhóm) | Hoạt động | Dũng | 1.130.000 | 12 người |
| E6 | Vé show + thuyền sông Hương | Hoạt động | Hà | 1.770.000 | 12 người |
| E7 | Thuê xe máy 3 ngày (nhóm) | Khác | Khánh | 2.600.000 | 12 người |
| E8 | Nước + đồ dùng chung | Khác | Linh | 1.530.000 | 12 người |
| | **Tổng** | | | **9.868.104** | |

Kiểm tra theo nhóm (khớp ảnh thật): Ăn uống E1+E2+E3 = 2.680.104 → hiển thị **2,68 Tr đ** ✓ · Di chuyển 158.000 → **158 N đ** ✓ · Hoạt động E5+E6 = 2.900.000 → **2,9 Tr đ** ✓ · Khác E7+E8 = 4.130.000 → **4,13 Tr đ** ✓. Tổng hiển thị 9,87 Tr đ ✓. (E3 có lẻ 104 VND vì hóa đơn thật có lẻ — chính số lẻ này làm tổng khớp đúng 822.342 × 12.)

**Bước 2 — Số dư từng người (đã trả − phần phải gánh 822.342)**

| Người | Đã trả | Phải gánh | Số dư | Trạng thái |
|---|---:|---:|---:|---|
| kimdidau | 1.090.000 | 822.342 | **+267.658** | Được nhận lại |
| Bình | 1.305.104 | 822.342 | **+482.762** | Được nhận lại |
| Dũng | 1.130.000 | 822.342 | **+307.658** | Được nhận lại |
| Hà | 1.770.000 | 822.342 | **+947.658** | Được nhận lại |
| Khánh | 2.600.000 | 822.342 | **+1.777.658** | Được nhận lại |
| Linh | 1.530.000 | 822.342 | **+707.658** | Được nhận lại |
| An | 285.000 | 822.342 | **−537.342** | Cần trả |
| Chi | 158.000 | 822.342 | **−664.342** | Cần trả |
| Minh | 0 | 822.342 | **−822.342** | Cần trả |
| Ngọc | 0 | 822.342 | **−822.342** | Cần trả |
| Phúc | 0 | 822.342 | **−822.342** | Cần trả |
| Quân | 0 | 822.342 | **−822.342** | Cần trả |

Kiểm tra: tổng số dư bên nhận = 267.658 + 482.762 + 307.658 + 947.658 + 1.777.658 + 707.658 = **4.491.052**; tổng bên nợ = 537.342 + 664.342 + 822.342 × 4 = **4.491.052** ✓ (khớp nhau, sổ cái cân bằng).

**Bước 3 — Quyết toán bằng thuật toán Splitwise greedy (người nợ nhiều nhất trả cho người được nhận nhiều nhất, lặp lại)**

| # | Người trả | → | Người nhận | Số tiền (VND) | Ghi chú |
|---|---|---|---|---|---|
| 1 | Minh | → | Khánh | 822.342 | Khánh còn được nhận 955.316 |
| 2 | Ngọc | → | Khánh | 822.342 | Khánh còn được nhận 132.974 |
| 3 | Phúc | → | Khánh | 132.974 | Khánh xong; Phúc còn nợ 689.368 |
| 4 | Phúc | → | Hà | 689.368 | Phúc xong; Hà còn được nhận 258.290 |
| 5 | Quân | → | Hà | 258.290 | Hà xong; Quân còn nợ 564.052 |
| 6 | Quân | → | Linh | 564.052 | Quân xong; Linh còn được nhận 143.606 |
| 7 | Chi | → | Linh | 143.606 | Linh xong; Chi còn nợ 520.736 |
| 8 | Chi | → | Bình | 482.762 | Bình xong; Chi còn nợ 37.974 |
| 9 | Chi | → | Dũng | 37.974 | Chi xong; Dũng còn được nhận 269.684 |
| 10 | An | → | Dũng | 269.684 | Dũng xong; An còn nợ 267.658 |
| 11 | An | → | kimdidau | 267.658 | An xong; kimdidau xong |

**Kết quả: 11 giao dịch** — bằng đúng số tối thiểu `n − 1` (12 người − 1) cho một nhóm liên thông. Không tối giản thì 6 người nợ × 6 người được nhận = tối đa 36 giao dịch; greedy giảm còn 11. Tổng tiền chuyển = 4.491.052 VND (khớp tổng số dư). Dùng bảng này làm **test case** cho agent Antigravity: chạy thuật toán trên sổ cái 8 khoản trên, kết quả phải ra đúng 11 giao dịch này (thứ tự có thể khác nếu sắp xếp khác, nhưng số tiền từng cặp phải khớp sau khi chuẩn hóa).

**Bước 4 — Làm tròn quyết toán tới 1.000 VND (quy tắc đề xuất)**

1. Làm tròn **số dư từng người** tới nghìn gần nhất trước khi chạy greedy.
2. Tính phần dư: tổng số dư đã làm tròn bên nhận − bên nợ. Ở ví dụ này: bên nhận làm tròn = 268.000 + 483.000 + 308.000 + 948.000 + 1.778.000 + 708.000 = 4.493.000; bên nợ làm tròn = 537.000 + 664.000 + 822.000 × 4 = 4.489.000; phần dư = **4.000**.
3. Trừ phần dư vào số dư đã làm tròn của **người được nhận nhiều nhất** (Khánh: 1.778.000 → 1.774.000) để 2 bên cân bằng.
4. Chạy greedy trên số dư đã làm tròn → 11 giao dịch toàn số tròn nghìn:

| # | Người trả | → | Người nhận | Số tiền (VND) |
|---|---|---|---|---|
| 1 | Minh | → | Khánh | 822.000 |
| 2 | Ngọc | → | Khánh | 822.000 |
| 3 | Phúc | → | Khánh | 130.000 |
| 4 | Phúc | → | Hà | 692.000 |
| 5 | Quân | → | Hà | 256.000 |
| 6 | Quân | → | Linh | 566.000 |
| 7 | Chi | → | Linh | 142.000 |
| 8 | Chi | → | Bình | 483.000 |
| 9 | Chi | → | Dũng | 39.000 |
| 10 | An | → | Dũng | 269.000 |
| 11 | An | → | kimdidau | 268.000 |

Kiểm chứng nhanh: Khánh nhận 822.000 + 822.000 + 130.000 = 1.774.000 ✓ · Hà nhận 692.000 + 256.000 = 948.000 ✓ · Linh nhận 566.000 + 142.000 = 708.000 ✓ · Bình 483.000 ✓ · Dũng 39.000 + 269.000 = 308.000 ✓ · kimdidau 268.000 ✓ · Phúc trả 130.000 + 692.000 = 822.000 ✓ · Quân 256.000 + 566.000 = 822.000 ✓ · Chi 142.000 + 483.000 + 39.000 = 664.000 ✓ · An 269.000 + 268.000 = 537.000 ✓. Tổng chuyển đã làm tròn = 4.489.000 VND (lệch 2.052 VND so với số chính xác 4.491.052 — phần lệch này hiển thị rõ trong màn Quyết toán: "Đã làm tròn tới nghìn — chênh lệch 2.052 VND so với số chính xác").

### 2.7. Màn hình Quyết toán

- Vị trí: tab **Chi tiêu** của trip (Hình 14.19) → nút **"Quyết toán"** (thiết kế mới); hoặc cuối danh sách chi phí.
- Nội dung: tổng chi trip (9,87 Tr đ) · mỗi người (822.342 VND) · danh sách "ai trả ai bao nhiêu" (bảng mục 2.6 bước 3/4) · tiến độ "Đã quyết toán X/11 giao dịch · Y VND".
- Mỗi giao dịch có nút **"Đánh dấu đã trả"** → chuyển trạng thái "Đã trả ✓" + ngày giờ + ai xác nhận. Chỉ người nhận mới được xác nhận đã nhận (tránh người trả tự đánh dấu khống) — người trả bấm "Tôi đã trả" thì giao dịch chuyển sang "Chờ xác nhận".
- **Trả từng phần:** bấm vào giao dịch → nhập "Đã trả X VND" → còn lại tự tính, giao dịch vẫn mở cho tới khi còn lại = 0.
- Khi tất cả xong → trạng thái trống "Đã quyết toán xong 🎉" + nút "Xuất bảng quyết toán" (ảnh/text để gửi nhóm chat).

---

## 3. Trường hợp biên

| Tình huống | Hành vi | Ghi chú |
|---|---|---|
| **Thành viên rời trip giữa chừng** | Các khoản đã chia trước lúc rời vẫn giữ nguyên — người rời vẫn nợ phần của mình cho các khoản đó. Các khoản mới sau lúc rời không chia cho họ nữa. Số dư của họ chuyển thành 1 khoản nợ cuối trong Quyết toán ("Quân rời trip — còn nợ 320.000 VND"). Nếu họ là người đã trả thừa, số dư được nhận lại của họ vẫn giữ. | Cần cột `leftAt` trên TripMember; mọi khoản chi ghi lại `memberIds` tại thời điểm tạo (snapshot), không tính lại theo danh sách hiện tại. |
| **Sửa / xóa chi phí sau khi đã chia** | Sửa số tiền, người trả, người chia → tính lại toàn bộ số dư; các giao dịch quyết toán đã "Đã trả" giữ nguyên, phần chênh lệch sinh ra giao dịch điều chỉnh mới. Hiện huy hiệu "Đã chỉnh sửa" + lịch sử (ai sửa, lúc nào, đổi gì). Xóa chi phí → hỏi xác nhận, ghi log; nếu khoản đó đã có tiền trả rồi thì số tiền đã trả chuyển thành tín dụng (credit) cho người trả. | Lưu `Expense` dạng bất biến theo phiên bản (mỗi lần sửa tạo bản mới + `editedBy`/`editedAt`); không sửa đè bản gốc. |
| **Làm tròn tới 1.000 VND** | Theo quy tắc mục 2.6 bước 4: làm tròn số dư từng người → trừ phần dư vào người được nhận nhiều nhất → greedy. Hiển thị rõ phần chênh lệch so với số chính xác. | Chỉ áp dụng khi bật toggle "Làm tròn quyết toán tới nghìn" (mặc định BẬT cho hiển thị, TẮT cho chuyển khoản thật — chuyển khoản dùng số chính xác). |
| **Chi phí chung vs chi phí riêng** | "Chia với = chỉ mình tôi" → chi phí riêng: không vào sổ chung, không vào Quyết toán, hiện trong mục "Chi phí riêng" riêng. Có thể chuyển riêng → chung sau (chọn lại người chia). | Mặc định form là "chỉ mình bạn" (đúng ảnh thật Hình 14.14). |
| **Đánh dấu đã trả từng phần** | Mỗi giao dịch quyết toán lưu `paidAmount` + `remaining`; cho phép trả nhiều lần; khi `remaining = 0` thì tự đóng giao dịch. | Hiển thị thanh tiến độ từng giao dịch (đã trả X / tổng Y). |
| **Thành viên chưa trả gì / chưa chi gì** | Số dư = −phần phải gánh (âm toàn bộ). Hiện trong Quyết toán bình thường; không có gì đặc biệt. | 4 người Minh/Ngọc/Phúc/Quân trong ví dụ mục 2.6 là trường hợp này. |
| **Khoản chi 0 người chia / số tiền 0** | Chặn lưu: phải chọn ít nhất 1 người chia; số tiền phải > 0. | Validate ở form (nút "Thêm chi tiêu" mờ như ảnh thật). |
| **Xóa trip khi còn nợ chưa quyết toán** | Cảnh báo "Còn X VND chưa quyết toán" → hỏi xác nhận 2 lần; nợ được lưu trữ (archive) kèm trip, không xóa hẳn khỏi lịch sử của thành viên. | Cần endpoint xóa trip đã có trong hợp đồng (`DELETE /trips/{id}`); thêm cờ `hasUnsettledDebts` trong response chi tiết trip. |
| **Trùng chi phí (bấm lưu 2 lần)** | Nút "Thêm chi tiêu" khóa sau lần bấm đầu (idempotency key theo `clientMutationId`); server từ chối trùng key trong 5 phút. | Đề xuất thêm `Idempotency-Key` cho POST personal-expenses. |
| **Đổi tiền tệ giữa chừng** | v1 chỉ VND — không cho đổi tiền tệ của trip sau khi đã có chi phí. v2: cho chọn tiền tệ khi tạo trip, tỷ giá cố định tại thời điểm tạo. | Ghi rõ trong cài đặt trip: "Tiền tệ: VND (không đổi được sau khi đã có chi phí)". |

---

## 4. Endpoint backend + thứ tự implement cho agent Antigravity

### 4.1. Bảng endpoint (trích từ hợp đồng API — xem `api-contract-draft.md` mục 2.3, 2.11–2.14, 2.31)

| Endpoint | Mục đích | Trạng thái |
|---|---|---|
| `GET /v1/api/trips/invitations/pending` | Lời mời vào trip đang chờ tôi trả lời | Có trong hợp đồng (SUY LUẬN) |
| `GET /v1/api/trips/access-requests/pending` | Yêu cầu xin vào trip của tôi đang chờ duyệt | Có trong hợp đồng (SUY LUẬN) |
| `POST /v1/api/trips/join-by-code` `{code}` | Tham gia trip bằng mã 6 ký tự | Có trong hợp đồng (SUY LUẬN) |
| `POST /v1/api/trips/{id}/invitations` | Gửi lời mời tới 1 người (username/email) | **CẦN THÊM — chưa thấy trong danh sách trích** |
| `POST /v1/api/trips/{id}/invitations/{invitationId}/accept` | Chấp nhận lời mời | **CẦN THÊM** |
| `POST /v1/api/trips/{id}/invitations/{invitationId}/decline` | Từ chối lời mời | **CẦN THÊM** |
| `POST /v1/api/trips/{id}/access-requests` | Gửi yêu cầu xin tham gia | **CẦN THÊM** |
| `POST /v1/api/trips/{id}/access-requests/{requestId}/approve` | Duyệt yêu cầu | **CẦN THÊM** |
| `POST /v1/api/trips/{id}/access-requests/{requestId}/reject` | Từ chối yêu cầu | **CẦN THÊM** |
| `POST /v1/api/trips/{id}/members/{userId}/role` `{role}` | Đổi vai trò thành viên | **CẦN THÊM** |
| `DELETE /v1/api/trips/{id}/members/{userId}` | Xóa thành viên khỏi trip | **CẦN THÊM** |
| `POST /v1/api/trips/{id}/leave` | Rời trip (kèm kiểm tra chuyển quyền chủ trip) | **CẦN THÊM** |
| `POST /v1/api/trips/{id}/invite-code/refresh` | Tạo mã mời mới (vô hiệu mã cũ) | **CẦN THÊM** |
| `GET /v1/api/personal-expenses?tripId=` | Danh sách chi phí của trip | Có trong hợp đồng (SUY LUẬN) |
| `POST /v1/api/personal-expenses` | Thêm 1 chi phí (kèm `splitWith[]`, `splitMode`, `payers[]`) | Có trong hợp đồng (SUY LUẬN) |
| `PATCH /v1/api/personal-expenses/{id}` | Sửa chi phí (tạo bản mới, lưu lịch sử) | Có trong hợp đồng (SUY LUẬN — chưa thấy path này trong danh sách trích) |
| `DELETE /v1/api/personal-expenses/{id}` | Xóa chi phí | Có trong hợp đồng (SUY LUẬN — chưa thấy path này trong danh sách trích) |
| `POST /v1/api/expenses/receipt-scan` (multipart ảnh) | Quét hóa đơn (v1 mock, v2 OCR) | Có trong hợp đồng (SUY LUẬN) |
| `GET /v1/api/expenses/receipt-scan/me` | Lịch sử quét hóa đơn | Có trong hợp đồng (SUY LUẬN) |
| `GET /v1/api/settlements?tripId=` | Quyết toán trip (danh sách khoản nợ đã tối giản) | MVP đã có 1 endpoint `/settlements` — giữ, bổ sung logic greedy + làm tròn mục 2.6 |
| `POST /v1/api/settlements` | Tính lại quyết toán / xác nhận đã trả (kèm `paidAmount` cho trả từng phần) | Có trong hợp đồng (SUY LUẬN) |
| `GET /v1/api/wallet?tripId=` | Ví: chi phí, nợ, tổng theo nhóm/tiền tệ | Có trong hợp đồng (SUY LUẬN) |
| `POST /v1/api/referrals/apply-code` · `GET /v1/api/referrals/status` | Mã giới thiệu (⚠️ khác mã tham gia trip — không dùng chung) | Có trong hợp đồng (SUY LUẬN) |
| Nhóm `notifications` | Đẩy thông báo lời mời / yêu cầu / nhắc quyết toán | Có trong hợp đồng — kiểm tra tên path khi bắt traffic |

Model liên quan (tên class từ đặc tả mục 6): `Trip`, `TripMember`, `TripInvitation`, `TripAccessRequest`, `Expense`, `ExpenseParticipant`, `ExpensePayer`, `ExpenseSplit`, `Settlement`, `SettlementDto`, `WalletDebt`, `BudgetOverview`, `BudgetOverviewDto`, `ReceiptScanResult`, `ReferralStatus`.

### 4.2. Thứ tự implement cho agent Antigravity

| Ưu tiên | Việc | Xong khi nào |
|---|---|---|
| **P0** | Luồng tham gia chạy được: `join-by-code` + 2 endpoint pending + màn hình "Tham gia chuyến đi" + màn hình xem trước trip | Nhập mã `HUE3K9` (test) vào được trip mẫu, thấy đúng tên/ngày/số người |
| **P1** | Chi phí CRUD + 3 chế độ chia cơ bản (đều nhau / số tiền chính xác / %) + 1 người trả + form đúng Hình 14.14 | Thêm được 8 khoản mẫu mục 2.6, số dư từng người khớp bảng bước 2 |
| **P2** | Quyết toán greedy + màn hình Quyết toán + đánh dấu đã trả (đủ + từng phần) | Chạy thuật toán trên 8 khoản mẫu ra đúng 11 giao dịch bảng bước 3; bản làm tròn ra đúng bảng bước 4 |
| **P3** | Vai trò + duyệt tham gia + mã mời/QR/deep link + rời trip + chuyển quyền chủ trip + màn hình Thành viên | Chủ trip đổi được vai trò, tạo mã mới vô hiệu mã cũ, thành viên rời trip thì số dư vẫn giữ |
| **P4** | Quét hóa đơn mock → OCR thật; thêm chế độ chia theo cổ phần + theo món; nhiều người cùng trả | Quét ảnh hóa đơn mẫu điền đúng số tiền + nhóm gợi ý; chia theo món ra đúng số từng người |
| **P5** | Trường hợp biên mục 3 (sửa/xóa sau khi chia, làm tròn, chi phí riêng, xóa trip còn nợ, chống trùng) + test tổng | Chạy đủ case mục 3, không case nào làm sổ cái lệch tổng |

### 4.3. Lưu ý cho agent Antigravity

- **Không dùng "+10 sao" cho check-in** — 10 sao là phí mở trip mới (đặc tả mục 11), không phải thưởng check-in (audit mục 7). Thưởng check-in tối đa 50 sao/ngày theo mức xác thực.
- **Không dùng "trừ 10 AI credits"** — đặc tả không nêu con số này (audit mục 15).
- **Không dùng tên endpoint `/saved-places/toggle`** — do MVP tự đặt, không có trong đặc tả (hợp đồng API mục 5).
- Mọi endpoint đánh dấu SUY LUẬN đều phải đối chiếu lại sau khi bắt traffic thật (xem `huong-dan-bat-traffic-api.md`); đặc biệt các endpoint **CẦN THÊM** ở bảng 4.1 có thể đã tồn tại dưới path khác trong server thật.
- Test case bắt buộc: sổ cái 8 khoản Huế 3N2D ở mục 2.6 — settlement phải ra đúng 11 giao dịch, tổng chuyển 4.491.052 VND (chính xác) / 4.489.000 VND (đã làm tròn).
