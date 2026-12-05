# Hướng dẫn bắt traffic API của app OnDetour thật

> Mục đích: tự bắt gói tin mạng của app OnDetour trên chính điện thoại của bạn, để tìm ra **base URL API thật** (nghi là `onestudy.id.vn`), **danh sách endpoint** (`/v1/api/...`), **mẫu JSON** (tên field + kiểu dữ liệu) và **định dạng header Authorization** — rồi nối app rebuild vào API thật.
>
> Hiện đã biết từ phân tích file APK: app có khoảng 180 endpoint dạng `/v1/api/...`, nhưng **chưa biết base URL**. Chỉ có 1 manh mối là host `onestudy.id.vn` xuất hiện trong deep link. Bắt traffic sẽ xác nhận host thật.

## 0. Chuẩn bị (làm trước cả 2 cách)

1. Điện thoại Android đã cài app OnDetour, đăng nhập sẵn tài khoản của bạn (hoặc sẵn sàng đăng nhập trong lúc bắt — xem checklist ở mục 3).
2. PC Windows + điện thoại **cùng 1 mạng Wi-Fi** (rất quan trọng với cả 2 cách).
3. Tắt bớt app khác trên điện thoại (Zalo, Facebook, YouTube...) để đỡ nhiễu — chỉ để OnDetour chạy.
4. Ghi lại giờ bắt đầu bắt (ví dụ 21:05) để sau này đối chiếu request theo giờ cho dễ.

---

## 1. Cách 1 (khuyên dùng — dễ nhất): HTTP Toolkit

HTTP Toolkit là phần mềm miễn phí, có sẵn trên Windows, tự lo phần kết nối và chứng chỉ cho bạn.

### Bước 1 — Cài trên PC
1. Trên PC, vào **httptoolkit.com**, tải bản cho Windows, cài đặt rồi mở lên.
2. Bạn sẽ thấy trang **Intercept** với các ô lựa chọn.

### Bước 2 — Kết nối điện thoại (quét mã QR)
1. Trên PC, bấm vào ô **Android device** (mục "Android device connected via QR").
2. Màn hình PC hiện 1 mã QR. Lấy điện thoại quét mã đó (bằng camera hoặc app quét mã).
3. Điện thoại mở ra trang CH Play của app **HTTP Toolkit** — bấm **Cài đặt**, cài xong thì mở app lên.
4. Trong app HTTP Toolkit trên điện thoại, bấm **Scan Code**, cho phép dùng camera, rồi quét lại mã QR trên màn hình PC.
5. Điện thoại hiện lần lượt các yêu cầu — bấm **Cho phép / OK** hết:
   - Cho phép HTTP Toolkit làm **VPN** (để chuyển traffic qua PC).
   - **Tin tưởng chứng chỉ CA** của HTTP Toolkit (chứng chỉ này để đọc được nội dung HTTPS).
6. Khi app trên điện thoại báo **Connected** là xong. (Lần sau chỉ cần mở lại app HTTP Toolkit trên điện thoại và quét lại mã QR trên PC là bắt tiếp được, không cần cài lại.)

> Cách khác (nếu bạn rành hơn): cắm cáp USB nối điện thoại với PC, bật **USB debugging** (Tùy chọn nhà phát triển) trên điện thoại, rồi trên PC chọn ô "Android device connected via ADB". Cách này tự động hơn, nhưng quét QR ở trên là đủ.

### Bước 3 — Bắt traffic
1. Trên PC, để HTTP Toolkit mở sẵn — bạn sẽ thấy danh sách request hiện ra theo thời gian thực.
2. Trên điện thoại, mở app **OnDetour** và thao tác theo checklist ở mục 3 bên dưới. **Làm chậm rãi**, mỗi thao tác cách nhau vài giây để request khỏi dính chùm khó đọc.
3. Xong thì quay lại PC, bấm nút **dừng** (Stop) trong HTTP Toolkit.

### Bước 4 — Tìm host và endpoint
1. Trên PC, trong ô **tìm kiếm/lọc** của HTTP Toolkit, gõ `onestudy` để lọc ra các request tới host nghi vấn.
   - Nếu thấy request tới host `onestudy.id.vn` (hoặc host nào khác mà app gọi nhiều nhất) thì đó chính là host API thật.
   - Ghi lại host đó. Các host khác (Mapbox, Google...) là bản đồ/dịch vụ phụ, không cần.
2. Bấm vào từng request để xem chi tiết:
   - **Method + đường dẫn**: ví dụ `GET /v1/api/trips`, `POST /v1/api/auth/login`.
   - **Request headers**: xem có header `Authorization` không, dạng của nó là gì (thường là `Bearer ...`).
   - **Response body**: bấm tab Body/JSON để xem nội dung JSON trả về.
3. Ghi lại danh sách endpoint theo mẫu ở mục 4 bên dưới. **Chỉ ghi tên field + kiểu dữ liệu, không copy nguyên giá trị token (xem mục CẢNH BÁO).**

### Bước 5 — Xuất file (để lưu lại)
- Trong HTTP Toolkit, chọn các request của host API → **Export → HAR** để lưu thành 1 file `.har` trên PC.
- Nếu không xuất được HAR thì **chụp ảnh màn hình** từng request quan trọng cũng được.

---

## 2. Cách 2 (dự phòng): PCAPdroid trên điện thoại + mitmproxy trên PC

Dùng khi Cách 1 không đọc được nội dung. Cách này nhiều bước hơn, làm cẩn thận từng bước.

### Bước 1 — Cài mitmproxy trên PC
1. Trên PC, vào **mitmproxy.org**, tải bản cài cho Windows, cài đặt xong.
2. Mở **Command Prompt** (gõ `cmd` ở Start), chạy lệnh:
   ```
   mitmweb
   ```
   (Lần đầu chạy nó sẽ tự tạo chứng chỉ CA trong thư mục `C:\Users\<tên bạn>\.mitmproxy\`, file `mitmproxy-ca-cert.pem`.)
3. Trình duyệt trên PC tự mở trang **http://127.0.0.1:8081** — đây là màn hình xem traffic của mitmproxy. Để nguyên cửa sổ này.
4. Tìm **địa chỉ IP Wi-Fi của PC**: trong Command Prompt gõ `ipconfig`, tìm dòng **IPv4 Address** ở mục Wi-Fi (ví dụ `192.168.1.10`). Ghi lại số này.

### Bước 2 — Cài chứng chỉ CA của mitmproxy lên điện thoại
1. Gửi file `mitmproxy-ca-cert.pem` (ở thư mục `.mitmproxy` trên PC) sang điện thoại qua Zalo/Drive/cáp USB.
2. Trên điện thoại, mở file chứng chỉ đó → điện thoại hỏi cài đặt chứng chỉ → đặt tên là `mitmproxy` → chọn dùng cho **VPN và ứng dụng** → bấm **OK**.
   - (Đường dẫn có thể khác tùy máy: Cài đặt → Bảo mật → Cài đặt chứng chỉ → Chứng chỉ CA.)
3. Nếu điện thoại không cho mở file trực tiếp: vào Wi-Fi đang dùng → Sửa mạng → Proxy **Thủ công** → nhập IP PC (bước 1.4) + cổng `8080` → Lưu → mở trình duyệt trên điện thoại vào **http://mitm.it** → tải chứng chỉ về rồi cài như bước 2.

### Bước 3 — Cài PCAPdroid và bắt đầu bắt
1. Trên điện thoại, vào CH Play cài **PCAPdroid** (miễn phí, không cần root).
2. Mở PCAPdroid, bấm nút **bắt đầu capture** (nút tròn ở giữa), chọn **chỉ app OnDetour** để nó chỉ ghi traffic của app này.
3. Vào Wi-Fi đang dùng → Sửa mạng → Proxy **Thủ công** → nhập IP PC + cổng `8080` → Lưu. (Bước này để traffic đi qua mitmproxy trên PC thì mới đọc được nội dung HTTPS.)
4. Trên điện thoại, mở app **OnDetour** và thao tác theo checklist ở mục 3.
5. Trong lúc bắt, xem request/response đã giải mã trong trang **mitmweb** trên PC (http://127.0.0.1:8081) — lọc theo host `onestudy.id.vn`.

> Ghi chú: PCAPdroid còn có chế độ giải mã TLS tích hợp sẵn (chạy mitmproxy ngay trên điện thoại, không cần PC). Nếu cách trên không đọc được, thử: trong PCAPdroid vào Cài đặt (bánh răng) → bật **TLS decryption** trong mục Traffic inspection → làm theo wizard (nó tự tải addon PCAPdroid-mitm và hướng dẫn cài chứng chỉ CA).

### Bước 4 — Dừng và xuất file
1. Thao tác xong thì vào PCAPdroid bấm **dừng capture**.
2. Trong PCAPdroid, xuất file `.pcap` (menu → Export PCAP) để lưu lại; trong mitmweb trên PC bấm **File → Save** để lưu các flow đã bắt.
3. Tắt proxy Wi-Fi về lại **Không có** (đừng để proxy chạy mãi).

---

## 3. Checklist thao tác trong app thật khi đang bắt

Làm đủ các thao tác này, mỗi thao tác cách nhau vài giây — mỗi thao tác sẽ sinh ra 1 nhóm endpoint khác nhau:

| # | Thao tác | Endpoint thu được (dự kiến) |
|---|----------|------------------------------|
| 1 | Đăng xuất rồi **đăng nhập lại** (nếu được; nếu không thì mở app lên là được) | `/v1/api/auth/login`, `/v1/api/auth/refresh` |
| 2 | Mở **Feed** (tab Dành cho bạn), kéo xuống 1 chút | `/v1/api/feed/...`, `/v1/api/posts/...` |
| 3 | Mở **chi tiết 1 trip** (ví dụ trip Huế 3N2D) | `/v1/api/trips/{id}` |
| 4 | Mở **chi tiết 1 địa điểm** (ví dụ Hồ Hoàn Kiếm) | `/v1/api/places/{id}` |
| 5 | Bấm nút **+** → **Check-in** → chọn 1 địa điểm gần bạn | `/v1/api/checkins/...` |
| 6 | Bấm nút **+** → **Thêm chi tiêu** → nhập 1 khoản chi nhỏ (rồi có thể xóa sau) | `/v1/api/expenses/...` |
| 7 | Mở **Chat** → mở chat với Pengoo, gửi 1 câu hỏi | `/v1/api/ws` (WebSocket) hoặc `/v1/api/chat/...` |
| 8 | Mở tab **Bạn bè** và **Thông báo** | `/v1/api/friends/...`, `/v1/api/notifications/...` |
| 9 | Mở **tab Profile** → Cài đặt | `/v1/api/users/...` |

---

## 4. Xuất kết quả và gửi lại cho Muse

Gửi lại **chỉ 3 thứ này** (không gửi file capture nguyên vẹn — xem mục CẢNH BÁO):

**1. Host API thật:**
```
Host: onestudy.id.vn  (hoặc host nào bạn thấy — ghi đúng như trong tool)
```

**2. Danh sách endpoint** (method + đường dẫn, ghi hết những gì bắt được):
```
GET  /v1/api/trips
GET  /v1/api/trips/{id}
POST /v1/api/auth/login
POST /v1/api/checkins
...
```

**3. Một mẫu response cho mỗi nhóm endpoint quan trọng** (trips, places, feed, check-in, expenses, chat, auth) — **chỉ ghi tên field + kiểu dữ liệu**, giá trị thật thay bằng ví dụ chung hoặc `***`:
```json
// GET /v1/api/trips/{id} — mẫu response (đã che giá trị nhạy cảm)
{
  "id": "string",
  "title": "string",
  "start_date": "string (ngày)",
  "days": [
    { "day": 1, "places": [ { "name": "string", "lat": 0.0, "lng": 0.0 } ] }
  ]
}
```

Kèm theo 1 dòng cho biết **định dạng header Authorization** mà app dùng, ví dụ:
```
Authorization: Bearer <token JWT>   (chỉ ghi dạng này, KHÔNG paste token thật)
```

---

## ⚠️ CẢNH BÁO BẢO MẬT — ĐỌC KỸ, KHÔNG ĐƯỢC BỎ QUA

1. **KHÔNG BAO GIỜ gửi/paste token Authorization, JWT, `access_token`, `refresh_token` hay bất kỳ mã bí mật nào cho bất kỳ ai — kể cả Muse hay bất kỳ AI nào khác.** Chỉ gửi host, đường dẫn, tên field + kiểu dữ liệu như mẫu ở mục 4.
2. **Cách che (redact) trước khi gửi:** khi copy JSON từ tool ra, tìm các field `Authorization`, `access_token`, `refresh_token`, `token`, `password` và **thay toàn bộ giá trị của chúng bằng `***`**. Ví dụ: `"Authorization": "Bearer ***"`. Cũng che tên, số điện thoại, email, link ảnh đại diện của bạn (thay bằng `***`) nếu chúng xuất hiện trong mẫu JSON.
3. **Không lưu file capture (`.har`, `.pcap`) chứa token lên chỗ công khai** (Drive chia sẻ công khai, GitHub, nhóm chat...). Chỉ giữ file đó trên chính PC của bạn, và **xóa đi sau khi đã trích xong** host + endpoint + mẫu JSON ở mục 4.
4. Chỉ bắt traffic **tài khoản và điện thoại của chính bạn**. Không bắt traffic của người khác, không chia sẻ file capture cho người khác.
5. **Nếu lỡ gửi token đi đâu đó** (paste nhầm vào chat, upload nhầm file): đăng xuất khỏi app OnDetour ngay, đăng nhập lại để token cũ hết hiệu lực, và đổi mật khẩu tài khoản đó.
6. Chỉ dùng các tool này cho app OnDetour trên máy của bạn, phục vụ việc học/build lại app. Không dùng để xem trộm dữ liệu của người khác.

---

## 5. Nếu không đọc được nội dung (chỉ thấy lỗi) thì sao?

- Nếu trong tool chỉ thấy request báo **lỗi TLS / CONNECT failed / certificate error** mà không thấy nội dung JSON: khả năng cao app **không tin chứng chỉ do người dùng tự cài** (Android 7 trở lên mặc định như vậy) hoặc app dùng **certificate pinning**. Đây là giới hạn kỹ thuật, **không phải bạn làm sai bước nào**.
- Khi đó: **dừng lại, đừng cố bypass pinning**. Chụp ảnh màn hình lỗi và báo lại cho Muse — còn cách khác (dùng bản app đã patch bằng reFlutter trên máy đã root/giả lập) nhưng phức tạp hơn nhiều, sẽ tính sau.
- Kiểm tra lại các lỗi thường gặp trước khi kết luận: điện thoại + PC có cùng Wi-Fi không, tường lửa Windows có chặn HTTP Toolkit/mitmproxy không, chứng chỉ CA đã cài và được tin tưởng chưa, đã bấm "Connected"/bắt đầu capture chưa.

## 6. Dọn dẹp sau khi xong

1. Tắt bắt capture, tắt VPN/proxy (Wi-Fi → Proxy → Không có).
2. Nếu muốn, gỡ chứng chỉ CA đã cài: Cài đặt → Bảo mật → Chứng chỉ tin cậy → tab **Người dùng** → xóa chứng chỉ `HTTP Toolkit` / `mitmproxy`.
3. Xóa file `.har` / `.pcap` trên PC sau khi đã trích xong thông tin ở mục 4.
