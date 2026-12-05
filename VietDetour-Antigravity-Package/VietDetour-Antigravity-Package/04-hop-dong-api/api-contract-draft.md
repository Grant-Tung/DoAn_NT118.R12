# HỢP ĐỒNG API — OnDetour / GoRoute (BẢN NHÁP)

> **Trạng thái: BẢN NHÁP — toàn bộ nội dung dưới đây là SUY LUẬN, chưa kiểm chứng bằng traffic thật.**
> Mọi method, tên field JSON, envelope, cách phân trang và logic server trong file này đều được suy ra từ: tên endpoint trích từ `libapp.so`, tên 332 model Dart (chỉ có tên class từ `fromJson`), và mô tả tính năng trong đặc tả. **Không có gì trong file này được coi là đúng cho tới khi đối chiếu với traffic bắt từ app thật.** Khi đối chiếu xong, cập nhật từng mục: đổi nhãn `SUY LUẬN` → `ĐÃ KIỂM CHỨNG (ngày + nguồn capture)`.
>
> - Ngày viết: 05/12/2026.
> - Nguồn: đặc tả `VietDetour-Rebuild-Spec.docx` mục 5 (180 endpoint đã chuẩn hóa) + mục 6 (332 model) + `analysis-notes.md` + `antigravity-audit.md` (phần backend MVP) + `MEMORY.md` của agent Antigravity.
> - Đối tượng dùng: agent Antigravity nối backend cho đủ 180 endpoint (thay cho backend MVP hiện tại chỉ phủ ~11–14%).
> - File này chỉ là **tài liệu**, không chứa code và không chứa bất kỳ key/token nào.

## 0. Quy ước chung (toàn bộ là suy luận — xem mục 8 để biết cách đối chiếu)

- **Base URL: `{BASE_URL}` — CHƯA BIẾT, KHÔNG ĐƯỢC TỰ ĐIỀN.** Manh mối duy nhất từ static là host deep link `onestudy.id.vn`, nhưng kiểm tra ngày 05/12/2026 cho thấy host này còn sống (DNS phân giải được, TLS hợp lệ) mà cả `GET /` lẫn `GET /v1/api/` đều trả **404** — không có bằng chứng API nằm ở đó. Chỉ điền base URL thật sau khi bắt traffic từ app gốc (xem `huong-dan-bat-traffic-api.md`).
- **Tiền tố chung:** mọi endpoint đều bắt đầu bằng `/v1/api`.
- **Xác thực (suy luận từ client gốc):** header `Authorization: Bearer <access_token>` (JWT, lưu trong `flutter_secure_storage`). Hết hạn → gọi `POST /auth/refresh` rồi thử lại (client gốc có `token_refresher` + `retry_interceptor`). Nhóm `/public/*` suy luận là **không cần đăng nhập**.
- **Envelope (CHƯA BIẾT hình dạng thật):** client gốc có file `api_envelope` — mọi response suy luận là được bọc trong một envelope. Tên trường của envelope (ví dụ `data`, `meta`, `message`...) **chưa biết** — việc đầu tiên khi đối chiếu traffic là ghi lại đúng tên các trường này, rồi mới đối chiếu từng endpoint.
- **Phân trang (suy luận):** một số model có dạng Page (`AssistantThreadPage`, `AiCreditTransactionPage`, `SavedPostPage`) → suy luận API dùng phân trang. Dạng phân trang thật (page/size hay cursor, tên tham số) **chưa biết**.
- **Ngôn ngữ:** header `Accept-Language` (client gốc có `accept_language` interceptor). App có 12 locale (vi, en, th, ja, zh-TW, zh-CN, ru, hi, ko, fr, de, es).
- **Múi giờ:** thời gian suy luận trả về theo UTC (client gốc có `utc_datetime_response_interceptor`).
- **Tiền tệ:** mặc định VND; app hỗ trợ nhiều tiền tệ (VND, USD, EUR, GBP, JPY, KRW, THB, SGD, AUD, CAD, TWD, RUB, INR).
- **Offline (suy luận):** client gốc có `offline_json_cache`, `offline_idempotency`, `request_replay` — request tạo mới khi mất mạng được xếp hàng và phát lại khi có mạng. Suy luận: các POST tạo mới gửi kèm khóa idempotency (tên header thật **chưa biết**) để tránh tạo trùng khi phát lại.
- **Method HTTP trong file này: TOÀN BỘ LÀ SUY LUẬN theo quy ước REST** (GET đọc, POST tạo, PATCH sửa, DELETE xóa) vì đặc tả mục 5 chỉ trích được **đường dẫn**, không trích được method. Khi đối chiếu traffic phải ghi lại method thật của từng endpoint.
- **Dạng ID (`{id}`): chưa biết** (UUID hay số hay chuỗi) — trong file này ghi chung là `{id}`.
- **Các chuỗi bị cắt trong binary:** một số đường dẫn trích từ `libapp.so` bị cắt ký tự cuối (ví dụ `/v1/api/authr`, `/v1/api/saved-placesr`). Những chuỗi này **không phải endpoint riêng** — trong file này chúng được đánh dấu ⚠️ và không dùng để nối backend.
- **Đường dẫn trùng do dấu `/` cuối:** ví dụ `/v1/api/trips` và `/v1/api/trips/` là **cùng 1 endpoint** (đặc tả đã chuẩn hóa gộp lại, tổng 180 endpoint). Trong file này chỉ liệt kê dạng không có `/` cuối.

## 1. Bảng độ phủ — Backend MVP đã có gì, còn thiếu gì

Backend MVP của agent Antigravity (FastAPI + SQLite local, xem `MEMORY.md` của agent + `antigravity-audit.md` phần (c)) chỉ phủ **khoảng 20–25 / 180 endpoint (~11–14%)**, và shape JSON của nó là **do agent tự đặt** (tên field thật chưa từng khôi phục được). Bảng dưới đây đối chiếu từng nhóm trong đặc tả mục 5 với MVP.

| # | Nhóm | Endpoint theo đặc tả | Backend MVP đã có | Trạng thái |
|---|---|---|---|---|
| 1 | auth | 4 (google, logout, refresh + 1 chuỗi cắt) | google, logout, refresh | ⚠️ Có gần đủ nhóm |
| 2 | users | 10 | `/users/me`, `/users/top-active` | ⚠️ 2/10 |
| 3 | trips | 6 | `/trips/*` (mức nhóm, endpoint con chưa rõ) | ⚠️ Mức nhóm |
| 4 | places | 6 | `/places/search` | ⚠️ 1/6 |
| 5 | foods | 1 | `/foods` | ✅ Đủ nhóm |
| 6 | checkins | 13 | `/checkins` | ⚠️ 1/13 |
| 7 | feed | 5 | — | ❌ Chưa có |
| 8 | posts | 4 | `/posts/feed` | ⚠️ 1/4 |
| 9 | content-comments | 3 | có (mức nhóm) | ⚠️ Mức nhóm |
| 10 | reviews | 8 | — | ❌ Chưa có |
| 11 | expenses (quét hóa đơn) | 2 | — | ❌ Chưa có |
| 12 | personal-expenses | 2 | — | ❌ Chưa có |
| 13 | settlements | 1 | `/settlements` | ✅ Đủ nhóm |
| 14 | wallet | 3 | `/wallet` | ⚠️ 1/3 |
| 15 | ai-trips | 1 (+1 chuỗi cắt) | — | ❌ Chưa có |
| 16 | ai-trip-generations | 3 | `/ai-trip-generations/stream` | ⚠️ 1/3 |
| 17 | assistant | 6 | `/assistant/conversations/*` | ⚠️ Mức nhóm |
| 18 | activity-bookings | 3 | — | ❌ Chưa có |
| 19 | activity-orders | 1 | `/activity-orders` | ✅ Đủ nhóm |
| 20 | hotel-bookings | 2 | — | ❌ Chưa có |
| 21 | marketplace-cart | 3 | có (mức nhóm) | ⚠️ Mức nhóm |
| 22 | marketplace-chat | 3 | — | ❌ Chưa có |
| 23 | quests | 2 | — | ❌ Chưa có |
| 24 | quest-builder | 1 (+1 chuỗi cắt) | — | ❌ Chưa có |
| 25 | quest-runs | 1 | — | ❌ Chưa có |
| 26 | me (sao / AI credits / PRO / tracks) | 8 | — | ❌ Chưa có |
| 27 | passport | 5 | — | ❌ Chưa có |
| 28 | notifications | 5 | — | ❌ Chưa có |
| 29 | devices (push) | 1 | — | ❌ Chưa có |
| 30 | files (upload) | 4 | — | ❌ Chưa có |
| 31 | referrals | 2 (+1 chuỗi cắt) | — | ❌ Chưa có |
| 32 | book (travel book) | 2 | — | ❌ Chưa có |
| 33 | goong (proxy bản đồ VN) | 3 | — | ❌ Chưa có |
| 34 | weather | 1 | `/weather` | ✅ Đủ nhóm |
| 35 | search | 1 | — | ❌ Chưa có |
| 36 | routes | 1 | — | ❌ Chưa có |
| 37 | partner | 11 | — | ❌ Chưa có |
| 38 | partner-onboarding | 3 | — | ❌ Chưa có |
| 39 | saved-places | 4 (+1 chuỗi cắt) | `/saved-places/toggle` ⚠️ tên này **không có trong đặc tả** (xem mục 8) | ⚠️ Sai tên |
| 40 | saved-posts | 2 | — | ❌ Chưa có |
| 41 | saved-categories | 2 | — | ❌ Chưa có |
| 42 | events | 3 | — | ❌ Chưa có |
| 43 | meetups | 4 | — | ❌ Chưa có |
| 44 | city-stories | 2 | — | ❌ Chưa có |
| 45 | following (moments) | 2 | — | ❌ Chưa có |
| 46 | consents | 2 | — | ❌ Chưa có |
| 47 | contributions | 6 | — | ❌ Chưa có |
| 48 | place-edit-suggestions | 2 | — | ❌ Chưa có |
| 49 | social-location | 3 | — | ❌ Chưa có |
| 50 | reports | 1 | — | ❌ Chưa có |
| 51 | public | 17 | `/public/marketplace-activities` | ⚠️ 1/17 |
| 52 | location-images | 2 | — | ❌ Chưa có |
| 53 | ws (WebSocket realtime) | 1 | — | ❌ Chưa có |

**Kết luận nhanh:** 17/53 nhóm có ít nhất 1 endpoint ở MVP, **36/53 nhóm chưa có gì**. Các mảng lớn chưa có: toàn bộ realtime/WebSocket, push notification, upload file, Goong, Passport, Quest, Partner, Referrals, Reviews, Travel book, chi phí/quét hóa đơn, tìm kiếm tổng, `/me` (sao / AI credits / PRO / tracks). Muốn thành app thật thì đây mới là phần việc lớn còn lại — xem thứ tự ưu tiên ở mục 9.

## 2. Hợp đồng theo nhóm endpoint

> **Đọc trước:** mỗi nhóm dưới đây mở đầu bằng nhãn **SUY LUẬN** — toàn bộ method, request/response shape trong nhóm đó đều chưa kiểm chứng. Cột "Backend MVP" cho biết backend MVP hiện tại đã có gì để agent biết phần nào phải viết lại.
>
> **Lưu ý về "marketplace":** không có prefix `/marketplace` riêng trong đặc tả. Luồng marketplace ghép từ nhiều nhóm: `/public/marketplace-activities` (xem hoạt động công khai) + `/activity-bookings` (tìm/đặt hoạt động) + `/activity-orders` (đơn đặt) + `/hotel-bookings` (đặt khách sạn) + `/marketplace-cart` (giỏ hàng) + `/marketplace-chat` (chat đối tác). Xem các nhóm 18–22 và 51.
>
> **Lưu ý về "offline":** không có nhóm endpoint offline riêng — đồng bộ offline dùng lại các endpoint thường + cơ chế replay/idempotency ở client (mục 0).

### 2.1. Nhóm auth — Đăng nhập, đăng xuất, làm mới token

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** đã có google, logout, refresh (mức nhóm `/auth/*`).
**Model liên quan:** `User`, `UserDto`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| POST | `/v1/api/auth/google` | Đăng nhập bằng tài khoản Google | `{idToken}` — token Google lấy từ Google Sign-In (suy luận) | `{accessToken, refreshToken, user: UserDto}` (suy luận) |
| POST | `/v1/api/auth/logout` | Đăng xuất, hủy refresh token phía server | `{}` (suy luận) | `{ok}` (suy luận) |
| POST | `/v1/api/auth/refresh` | Làm mới access token khi hết hạn (Dio interceptor tự gọi) | `{refreshToken}` (suy luận) | `{accessToken, refreshToken?}` (suy luận) |

- ⚠️ `/v1/api/authr` — chuỗi bị cắt trong binary, **không phải endpoint riêng**.
- ⚠️ **Không có endpoint đăng nhập bằng email trong đặc tả.** Màn hình đăng nhập email của agent Antigravity chưa có căn cứ (đặc tả chỉ có `/auth/google`; asset APK chỉ có `google.png` và `apple.png`). Khi đối chiếu traffic, kiểm tra xem app thật có gọi endpoint đăng nhập nào khác không; nếu có thì bổ sung vào đây, nếu không thì bỏ form email.
- ⚠️ Đăng nhập Apple: có plugin `sign_in_with_apple` trong APK nhưng **không thấy endpoint `/auth/apple`** trong danh sách trích được — có thể Apple Sign-In đi qua cùng một endpoint khác hoặc qua Firebase Auth rồi đổi lấy JWT. Chưa biết — ghi lại khi bắt traffic.

### 2.2. Nhóm users — Người dùng, hồ sơ, tìm kiếm, chặn

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chỉ có `/users/me` và `/users/top-active` (2/10).
**Model liên quan:** `User`, `UserDto`, `UserProfile`, `UserInfo`, `DiscoverUser`, `TopActiveUser`, `UserBlock`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/users` | Danh sách người dùng (path gốc trong đặc tả chỉ có dạng `/users/` — suy luận đây là endpoint lấy danh sách chung) | query lọc/phân trang (suy luận) | `[User]` (suy luận) |
| GET | `/v1/api/users/me` | Lấy hồ sơ của tôi | — | `User` / `UserProfile` (suy luận: id, tên, username, avatar, bio, thống kê trips/reviews/check-ins/followers) |
| PATCH | `/v1/api/users/me` | Cập nhật hồ sơ của tôi (tên, bio...) | `{name?, bio?, ...}` (suy luận) | `UserProfile` (suy luận) |
| POST | `/v1/api/users/me/avatar` | Đổi avatar (upload ảnh) | multipart `file` (suy luận) | `User` với avatar mới (suy luận) |
| PATCH | `/v1/api/users/me/birth-year` | Cập nhật năm sinh | `{birthYear}` (suy luận) | `UserProfile` (suy luận) |
| GET | `/v1/api/users/me/settings` | Lấy cài đặt của tôi (ngôn ngữ, tiền tệ, theme, thông báo, quyền riêng tư) | — | `UserSettings` (suy luận) |
| PATCH | `/v1/api/users/me/settings` | Lưu cài đặt của tôi | `{language?, currency?, theme?, notifications?, ...}` (suy luận) | `UserSettings` (suy luận) |
| GET | `/v1/api/users/search` | Tìm người dùng theo tên/username | query `q` (suy luận) | `[DiscoverUser]` (suy luận) |
| GET | `/v1/api/users/discover` | Gợi ý người dùng để theo dõi | — | `[DiscoverUser]` (suy luận) |
| GET | `/v1/api/users/top-active` | Top tích cực tuần này (bảng xếp hạng check-in) | — | `[TopActiveUser]` (suy luận: user + số check-in trong tuần) |
| GET | `/v1/api/users/{id}` | Lấy hồ sơ người dùng khác theo id | — | `UserProfile` (suy luận) |
| POST | `/v1/api/users/blocks` | Chặn một người dùng | `{userId}` (suy luận) | `{ok}` (suy luận) |
| DELETE | `/v1/api/users/blocks/{id}` | Bỏ chặn (suy luận — chưa thấy dạng path này trong danh sách trích) | — | `{ok}` (suy luận) |

- ⚠️ `/v1/api/users/searchr` và `/v1/api/users/blocksr` — chuỗi bị cắt, **không phải endpoint riêng**.

### 2.3. Nhóm trips — Chuyến đi, lời mời, tham gia bằng mã

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** có ở mức nhóm (`/trips/*`), endpoint con chưa rõ.
**Model liên quan:** `Trip`, `TripDto`, `TripDestination`, `TripDestinationDto`, `TripMember`, `TripInvitation`, `TripAccessRequest`, `TripStats`, `TripStatsDto`, `TripLedger`, `TripMemory`, `PublicTrip`, `PublicTripDestination`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/trips` | Danh sách trip của tôi (sắp tới / đang đi / đã xong) | query lọc theo trạng thái (suy luận) | `[Trip]` / Page (suy luận) |
| POST | `/v1/api/trips` | Tạo trip mới (**tốn 10 sao** — theo đặc tả mục 11) | `{destinations[], startDate, endDate, budget?, currency?, ...}` (suy luận) | `Trip` (suy luận) |
| GET | `/v1/api/trips/{id}` | Chi tiết 1 trip | — | `Trip` + `TripDestination[]` + `TripMember[]` + `TripStats` + `TripLedger` + `TripMemory` (suy luận) |
| PATCH | `/v1/api/trips/{id}` | Sửa trip (ngày, điểm đến, ngân sách...) | `{...}` (suy luận) | `Trip` (suy luận) |
| DELETE | `/v1/api/trips/{id}` | Xóa / lưu trữ trip (quota tạo trip miễn phí là lifetime — trip đã xóa vẫn tính) | — | `{ok}` (suy luận) |
| GET | `/v1/api/trips/following` | Trip của người tôi đang theo dõi | — | `[Trip]` (suy luận) |
| GET | `/v1/api/trips/invitations/pending` | Lời mời vào trip đang chờ tôi trả lời | — | `[TripInvitation]` (suy luận) |
| GET | `/v1/api/trips/access-requests/pending` | Yêu cầu xin tham gia trip của tôi đang chờ duyệt | — | `[TripAccessRequest]` (suy luận) |
| POST | `/v1/api/trips/join-by-code` | Tham gia trip bằng mã mời | `{code}` (suy luận) | `Trip` (suy luận) |

- Lưu ý: luồng mời thành viên / phân quyền owner-editor-viewer / mã mời / QR thuộc module `collaboration` trong code gốc, nhưng **không thấy endpoint riêng** cho accept/decline lời mời trong danh sách trích được — có thể nằm trong `/trips/{id}/...` hoặc dùng chính 2 endpoint pending trên. Ghi lại khi bắt traffic.

### 2.4. Nhóm places — Địa điểm, tìm kiếm, trending, map tiles

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chỉ có `/places/search` (1/6).
**Model liên quan:** `ContributedPlaceModel`, `ExistingPlaceSummary`, `SocialLocationPlaceCandidate`, `QuestPlaceHit`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/places` | Danh sách địa điểm (lọc theo danh mục / thành phố) | query `category?, city?` (suy luận) | `[Place]` (suy luận: id, tên, "Tên gốc", địa chỉ, rating, số lượt đánh giá, chip danh mục) |
| GET | `/v1/api/places/{id}` | Chi tiết 1 địa điểm | — | `Place` (suy luận: + mô tả, thư viện ảnh, "Có trong N lịch trình", tour & hoạt động kèm giá VND) |
| GET | `/v1/api/places/search` | Tìm địa điểm theo từ khóa | query `q` (suy luận) | `[Place]` (suy luận) |
| GET | `/v1/api/places/search/sub-type-counts` | Đếm kết quả theo từng loại con khi tìm kiếm (để hiện số lượng trên chip lọc) | query `q` (suy luận) | `{subType, count}[]` (suy luận) |
| GET | `/v1/api/places/trending` | Địa điểm đang hot | — | `[Place]` (suy luận) |
| GET | `/v1/api/places/map-tiles` | Dữ liệu pin/lớp phủ cho bản đồ theo vùng đang xem | query vùng bản đồ (bbox/lat/lon/zoom — suy luận) | `[Place]` gọn nhẹ theo vùng (suy luận) |

### 2.5. Nhóm foods — Món ăn

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** đã có `/foods` (đủ nhóm).
**Model liên quan:** `FoodItem` (theo tên trong code agent Antigravity; đặc tả mục 6 không liệt kê riêng model món ăn — suy luận model có tên dạng `Food`/`FoodItem`).

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/foods` | Danh sách món ăn / đặc sản theo thành phố | query `city?` (suy luận) | `[FoodItem]` (suy luận: tên món, nguyên liệu, cách ăn, biến thể theo vùng, địa điểm gợi ý) |

### 2.6. Nhóm checkins — Check-in, feed, video, xã đã đến

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chỉ có `/checkins` (1/13).
**Model liên quan:** `Checkin`, `CheckinPhoto`, `CheckinContext`, `CheckinTarget`, `CheckinLikeResult`, `CheckinLinkedReview`, `CheckinOfflineDraft`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| POST | `/v1/api/checkins` | Tạo check-in mới | `{placeId, photos[], caption?, ratings{overall, food, price, space, service}, visibility (public/private), tripId?, activityId?}` (suy luận) | `Checkin` + sao thưởng (suy luận — **tối đa 50 sao/ngày**; ảnh chụp trong app + vị trí xác thực được nhiều sao nhất; ảnh thư viện ít hơn) |
| GET | `/v1/api/checkins` | Danh sách check-in | query lọc (suy luận) | `[Checkin]` (suy luận) |
| GET | `/v1/api/checkins/mine` | Check-in của tôi | — | `[Checkin]` (suy luận) |
| GET | `/v1/api/checkins/feed` | Feed check-in | — | `[Checkin]` (suy luận) |
| GET | `/v1/api/checkins/following` | Check-in của người tôi theo dõi | — | `[Checkin]` (suy luận) |
| GET | `/v1/api/checkins/context` | Ngữ cảnh check-in (địa điểm + gợi ý xung quanh khi đang check-in) | query `placeId?/lat?/lon?` (suy luận) | `CheckinContext` (suy luận) |
| GET | `/v1/api/checkins/events/{id}` | Check-in thuộc 1 sự kiện | — | `[Checkin]` (suy luận) |
| GET | `/v1/api/checkins/locations/{id}` | Check-in tại 1 vị trí | — | `[Checkin]` (suy luận) |
| GET | `/v1/api/checkins/places/{id}` | Check-in tại 1 địa điểm | — | `[Checkin]` (suy luận) |
| GET | `/v1/api/checkins/trips/{id}` | Check-in trong 1 trip | — | `[Checkin]` (suy luận) |
| GET | `/v1/api/checkins/users/{id}` | Check-in của 1 người dùng | — | `[Checkin]` (suy luận) |
| GET | `/v1/api/checkins/videos` | Check-in dạng video (quyền PRO — suy luận, vì video trong memory là quyền PRO theo đặc tả mục 11) | — | `[Checkin]` (suy luận) |
| GET | `/v1/api/checkins/visited-wards` | Danh sách xã/phường đã đến (phục vụ Passport) | — | `[VisitedWard]` (suy luận) |

- ⚠️ **Không dùng con số "+10 sao" cho mỗi lần check-in** — 10 sao là **phí mở trip mới**, không phải thưởng check-in (xem audit mục 7). Số sao thưởng thật theo mức xác thực — chưa biết công thức, phải đối chiếu traffic.

### 2.7. Nhóm feed — Feed cho bạn, sự kiện, feedback, impressions

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `FeedForYouPage`, `FeedSearchPage`, `FeedSearchCounts`, `FeedHide`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/feed/for-your` | Feed "Dành cho bạn" (xếp hạng do server quyết — thuật toán chưa biết) | query phân trang (suy luận) | `FeedForYouPage` (suy luận: danh sách bài/check-in + con trỏ trang) |
| GET | `/v1/api/feed/events` | Sự kiện xuất hiện trong feed | — | `[Event]` (suy luận) |
| POST | `/v1/api/feed/feedback` | Gửi phản hồi về feed (ẩn bài / ẩn tác giả / không quan tâm...) | `{contentId, action}` (suy luận) | `{ok}` (suy luận) |
| POST | `/v1/api/feed/impressions` | Ghi nhận đã xem một mục trong feed (phục vụ xếp hạng) | `{contentIds[]}` (suy luận) | `{ok}` (suy luận) |

### 2.8. Nhóm posts — Bài đăng, feed, following

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chỉ có `/posts/feed` (1/4).
**Model liên quan:** `PublicNote`, `PublicMemoryImage`, `SavedPost`, `FeedHide`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/posts` | Danh sách bài đăng | query lọc (suy luận) | `[Post]` (suy luận) |
| POST | `/v1/api/posts` | Đăng bài mới (đi qua nút "Viết bài" trên Profile — theo ảnh thật Hình 14.16, **không** qua menu nút +) | `{text?, photos[]/videos[], placeId?, tripId?}` (suy luận) | `Post` (suy luận) |
| GET | `/v1/api/posts/feed` | Feed bài đăng | — | `[Post]` (suy luận) |
| GET | `/v1/api/posts/following` | Bài đăng của người tôi theo dõi | — | `[Post]` (suy luận) |

- ⚠️ `/v1/api/posts/policyr` — chuỗi bị cắt, **không phải endpoint riêng** (có thể là `/posts/policy` — chính sách đăng bài — chưa biết).

### 2.9. Nhóm content-comments — Bình luận nội dung

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** có ở mức nhóm, endpoint con chưa rõ.
**Model liên quan:** (đặc tả mục 6 không liệt kê riêng model bình luận — suy luận model có tên dạng `ContentComment`).

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/content-comments` | Lấy bình luận của 1 nội dung (bài đăng / check-in / trip...) | query `contentId, contentType` (suy luận) | `[Comment]` (suy luận) |
| POST | `/v1/api/content-comments` | Viết bình luận | `{contentId, contentType, text}` (suy luận) | `Comment` (suy luận) |
| GET | `/v1/api/content-comments/count` | Đếm số bình luận của 1 nội dung | query `contentId, contentType` (suy luận) | `{count}` (suy luận) |

### 2.10. Nhóm reviews — Đánh giá địa điểm / hoạt động

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `Review`, `UserReview`, `ReviewScore`, `ReviewPartnerResponse`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| POST | `/v1/api/reviews` | Viết đánh giá mới | `{targetType (place/activity), targetId, scores{overall, food?, price?, space?, service?}, text?, photos[]?}` (suy luận) | `Review` (suy luận) |
| GET | `/v1/api/reviews` | Danh sách đánh giá | query lọc (suy luận) | `[Review]` (suy luận) |
| GET | `/v1/api/reviews/places/{id}` | Đánh giá của 1 địa điểm | — | `[Review]` (suy luận) |
| GET | `/v1/api/reviews/activity-bookings/{id}` | Đánh giá của 1 lần đặt hoạt động | — | `[Review]` (suy luận) |
| GET | `/v1/api/reviews/eligibility` | Kiểm tra tôi có đủ điều kiện đánh giá không (đã đặt / đã đến?) | query `targetId, targetType` (suy luận) | `{eligible, reason?}` (suy luận) |
| GET | `/v1/api/reviews/feed` | Feed đánh giá | — | `[Review]` (suy luận) |
| GET | `/v1/api/reviews/users/me` | Đánh giá tôi đã viết | — | `[UserReview]` (suy luận) |
| GET | `/v1/api/reviews/users/me/profile` | Đánh giá hiển thị trên hồ sơ của tôi | — | `[UserReview]` (suy luận) |

- ⚠️ `/v1/api/reviews/feedr` — chuỗi bị cắt, **không phải endpoint riêng**.
- Lưu ý: đặc tả mục 11 ghi review đạt 5 lượt "hữu ích" được thưởng sao — endpoint "hữu ích" (helpful) chưa thấy trong danh sách trích được; ghi lại khi bắt traffic.

### 2.11. Nhóm expenses — Quét hóa đơn

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `ReceiptScanResult`, `ReceiptScanAccess`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| POST | `/v1/api/expenses/receipt-scan` | Quét hóa đơn bằng ảnh (OCR) để tự điền chi phí | multipart `file` (ảnh hóa đơn) (suy luận) | `ReceiptScanResult` (suy luận: số tiền, mô tả, nhóm chi phí gợi ý, độ tin cậy) |
| GET | `/v1/api/expenses/receipt-scan/me` | Lịch sử quét hóa đơn của tôi | — | `[ReceiptScanResult]` (suy luận) |

### 2.12. Nhóm personal-expenses — Chi phí cá nhân / chi phí trip

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `Expense`, `ExpenseParticipant`, `ExpensePayer`, `ExpenseSplit`, `BudgetOverview`, `BudgetOverviewDto`, `PublicExpense`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/personal-expenses` | Danh sách chi phí (lọc theo trip) | query `tripId?` (suy luận) | `[Expense]` (suy luận) |
| POST | `/v1/api/personal-expenses` | Thêm 1 chi phí | `{amount, currency, description, category (6 nhóm: Ăn uống / Di chuyển / Lưu trú / Hoạt động / Mua sắm / Khác), date, splitWith[] (chia như Splitwise), receiptId?}` (suy luận) | `Expense` (suy luận) |
| PATCH | `/v1/api/personal-expenses/{id}` | Sửa 1 chi phí (suy luận — chưa thấy path này trong danh sách trích) | `{...}` (suy luận) | `Expense` (suy luận) |
| DELETE | `/v1/api/personal-expenses/{id}` | Xóa 1 chi phí (suy luận — chưa thấy path này trong danh sách trích) | — | `{ok}` (suy luận) |

- Lưu ý: bảng phân bổ ngân sách 4 nhóm (Ăn uống / Di chuyển / Hoạt động / Khác) trong ảnh thật nằm ở đầu tab Lịch trình — suy luận số liệu này lấy từ `BudgetOverview`/`BudgetOverviewDto` (tổng + phân bổ theo nhóm + tiền/người). Endpoint nào trả `BudgetOverview` chưa xác định được từ tên path — có thể là `GET /personal-expenses` kèm tổng hợp, hoặc một endpoint con chưa trích được. Ghi lại khi bắt traffic.

### 2.13. Nhóm settlements — Quyết toán chia tiền

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** đã có `/settlements` (đủ nhóm — nhưng logic Splitwise là do agent tự cài đặt, chưa kiểm chứng với server thật).
**Model liên quan:** `Settlement`, `SettlementDto`, `WalletDebt`, `ExpenseSplit`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/settlements` | Lấy quyết toán của 1 trip (ai nợ ai bao nhiêu sau khi đơn giản hóa nợ) | query `tripId` (suy luận) | `[Settlement]` / `SettlementDto` (suy luận: danh sách khoản nợ đã tối giản) |
| POST | `/v1/api/settlements` | Tạo / tính lại quyết toán, hoặc xác nhận đã trả nợ | `{tripId, ...}` (suy luận) | `Settlement` (suy luận) |

- ⚠️ Thuật toán đơn giản hóa nợ (Splitwise simplify) là **logic server, chưa biết chi tiết** — backend MVP tự cài đặt theo suy luận. Khi có traffic thật, đối chiếu xem server trả về đúng dạng khoản nợ tối giản hay còn trường khác.

### 2.14. Nhóm wallet — Ví

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chỉ có `/wallet` (1/3).
**Model liên quan:** `WalletData`, `WalletExpense`, `WalletExpenseSplit`, `WalletPerson`, `WalletDebt`, `WalletCategorySummary`, `WalletCurrencySummary`, `WalletConverted`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/wallet` | Lấy ví của tôi (chi phí, nợ, tổng theo nhóm/tiền tệ) | query `tripId?` (suy luận) | `WalletData` (suy luận: expenses, debts, categorySummary, currencySummary) |
| GET | `/v1/api/wallet/converted` | Ví quy đổi sang 1 tiền tệ khác | query `currency` (suy luận) | `WalletConverted` (suy luận) |
| GET | `/v1/api/wallet/reminders` | Danh sách nhắc nợ (ai còn nợ tôi / tôi còn nợ ai) | — | `[WalletDebt]` (suy luận) |

### 2.15. Nhóm ai-trips — Kiểm tra đủ điều kiện dùng AI trip

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `AiTripEligibility`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/ai-trips/eligibility` | Kiểm tra có đủ điều kiện dùng tính năng tạo trip bằng AI không (còn AI credits? có phải PRO?) | — | `AiTripEligibility` (suy luận: eligible, lý do nếu không đủ, số credits cần) |

- ⚠️ `/v1/api/ai-trips/eligibilityr` — chuỗi bị cắt, **không phải endpoint riêng**.

### 2.16. Nhóm ai-trip-generations — AI tạo lịch trình (stream)

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chỉ có `/ai-trip-generations/stream` (1/3).
**Model liên quan:** `AiTripJob`, `AiTripProgressEvent`, `AiCreditWallet`, `AiCreditTransaction`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/ai-trip-generations/active` | Lấy job AI đang chạy (nếu user thoát app giữa chừng) | — | `AiTripJob` (suy luận: id job, trạng thái, tiến độ) |
| GET | `/v1/api/ai-trip-generations/stream` | Stream tiến trình AI tạo lịch trình theo từng ngày (suy luận: SSE — server-sent events) | query `jobId` hoặc body yêu cầu tạo lịch trình (suy luận) | stream `AiTripProgressEvent` (suy luận: từng ngày lịch trình trả dần, cuối cùng trả trip hoàn chỉnh để lưu) |
| POST | `/v1/api/ai-trip-generations` | Tạo job AI mới (suy luận — chưa thấy path này trong danh sách trích; có thể việc tạo job đi qua chính `/stream`) | `{destinations[], dates, budget?, preferences?}` (suy luận) | `AiTripJob` (suy luận) |

- ⚠️ `/v1/api/ai-trip-generations/r` — chuỗi bị cắt, **không phải endpoint riêng** (có thể là `/resume`, `/retry` hay `/result` — chưa biết).
- ⚠️ **Không dùng con số "trừ 10 AI credits"** — đặc tả chỉ ghi tạo trip bằng AI "tốn AI credits", không nêu con số. Backend MVP ghi "trừ 10 credits" là số tự đặt, chưa có căn cứ.

### 2.17. Nhóm assistant — Trợ lý AI Pengoo: hội thoại, hồ sơ, đề xuất

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** có ở mức nhóm (`/assistant/conversations/*`).
**Model liên quan:** `AssistantThread`, `AssistantThreadPage`, `AssistantTurn`, `AssistantStep`, `AssistantProposal`, `ChatAssistantInfo`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/assistant/conversations` | Danh sách hội thoại với trợ lý AI | query phân trang (suy luận) | `[AssistantThread]` / `AssistantThreadPage` (suy luận) |
| POST | `/v1/api/assistant/conversations` | Tạo hội thoại mới với trợ lý AI | `{message?, context?}` (suy luận) | `AssistantThread` (suy luận) |
| GET | `/v1/api/assistant/conversations/{id}` | Lấy 1 hội thoại (các lượt hỏi-đáp) | — | `AssistantThread` với `AssistantTurn[]` (suy luận) |
| POST | `/v1/api/assistant/conversations/{id}/messages` | Gửi 1 tin nhắn trong hội thoại (suy luận — chưa thấy path này trong danh sách trích) | `{text}` (suy luận) | `AssistantTurn` (suy luận) |
| GET | `/v1/api/assistant/conversation` | Hội thoại AI (dạng số ít — có thể là lấy hội thoại hiện tại; trùng lặp với `/conversations`? Chưa biết — ghi lại khi bắt traffic) | — | `AssistantThread` (suy luận) |
| GET | `/v1/api/assistant/profile` | Hồ sơ / tùy chọn cá nhân hóa của trợ lý AI | — | `ChatAssistantInfo` (suy luận) |
| GET | `/v1/api/assistant/proposals` | Đề xuất của trợ lý (thẻ gợi ý: quán ăn, lịch trình...) — suy luận từ model `AssistantProposal` | — | `[AssistantProposal]` (suy luận) |

- ⚠️ `/v1/api/assistant/mer` và `/v1/api/assistant/proposals/r` — chuỗi bị cắt, **không phải endpoint riêng**.

### 2.18. Nhóm activity-bookings — Đặt hoạt động, tìm kiếm theo địa điểm

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `Activity`, `ActivityDto`, `ActivityBooking`, `ActivityWhatToExpect`, `BookingChangeRequest`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/activity-bookings/` | Danh sách đặt hoạt động của tôi | — | `[ActivityBooking]` (suy luận) |
| GET | `/v1/api/activity-bookings/search` | Tìm hoạt động để đặt (tour, vé...) | query `q` (suy luận) | `[Activity]` (suy luận) |
| GET | `/v1/api/activity-bookings/search/by-place` | Tìm hoạt động theo 1 địa điểm (mục "Tour & Hoạt động" trong chi tiết địa điểm — Hình 14.24) | query `placeId` (suy luận) | `[Activity]` (suy luận: tên, giá VND, rating, số lượt đánh giá) |

- Lưu ý: đặt hoạt động có thể mở link Klook ngoài (đặc tả mục 10.2) thay vì thanh toán trong app — khi bắt traffic, ghi lại xem luồng đặt đi qua endpoint nào (có thể qua `/activity-orders` ở nhóm 2.19).

### 2.19. Nhóm activity-orders — Đơn đặt hoạt động

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** đã có `/activity-orders` (đủ nhóm).
**Model liên quan:** `ActivityBooking` (đơn đặt).

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/activity-orders` | Danh sách đơn đặt hoạt động của tôi | — | `[ActivityBooking]` (suy luận: hoạt động, ngày, số lượng, tổng tiền, trạng thái) |
| POST | `/v1/api/activity-orders` | Tạo đơn đặt hoạt động mới | `{activityId, date, quantity, ...}` (suy luận) | `ActivityBooking` (suy luận) |

### 2.20. Nhóm hotel-bookings — Đặt khách sạn

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** (đặc tả mục 6 không liệt kê riêng model booking khách sạn — suy luận model có tên dạng `HotelBooking`).

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/hotel-bookings` | Danh sách đặt khách sạn của tôi | — | `[HotelBooking]` (suy luận) |
| POST | `/v1/api/hotel-bookings` | Đặt khách sạn mới | `{hotelId, checkIn, checkOut, rooms?, guests?}` (suy luận) | `HotelBooking` (suy luận) |

### 2.21. Nhóm marketplace-cart — Giỏ hàng marketplace

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** có ở mức nhóm, endpoint con chưa rõ.
**Model liên quan:** (đặc tả mục 6 không liệt kê riêng model giỏ hàng — suy luận model có tên dạng `MarketplaceCart`/`CartItem`).

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/marketplace-cart` | Lấy giỏ hàng của tôi | — | `Cart` (suy luận: items[] gồm hoạt động/khách sạn + số lượng + tổng tiền) |
| POST | `/v1/api/marketplace-cart/items` | Thêm 1 món vào giỏ | `{itemId, itemType (activity/hotel), quantity?}` (suy luận) | `Cart` (suy luận) |
| DELETE | `/v1/api/marketplace-cart/items/{id}` | Xóa 1 món khỏi giỏ | — | `Cart` (suy luận) |

### 2.22. Nhóm marketplace-chat — Chat với đối tác (marketplace)

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `ChatConversation`, `ChatMessage`, `ChatParticipant`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/marketplace-chat` | Tổng quan chat marketplace | — | (suy luận) |
| GET | `/v1/api/marketplace-chat/conversations` | Danh sách hội thoại với đối tác | — | `[ChatConversation]` (suy luận) |
| GET | `/v1/api/marketplace-chat/conversations/unread-count` | Số tin nhắn chưa đọc trong chat marketplace | — | `{count}` (suy luận) |

### 2.23. Nhóm quests — Quest công khai

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `QuestPublicDetail`, `QuestPublicSummary`, `QuestSummary`, `QuestPack`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/quests` | Danh sách quest công khai | query lọc theo khu vực/độ khó (suy luận) | `[QuestPublicSummary]` (suy luận) |
| GET | `/v1/api/quests/{id}` | Chi tiết 1 quest công khai | — | `QuestPublicDetail` (suy luận: checkpoint, câu hỏi, gợi ý, độ khó, phần thưởng) |

### 2.24. Nhóm quest-builder — Trình dựng quest

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `QuestDraft` (+Checkpoint/Choice/Clue/Question/Stop/Version), `QuestPack` (+Checkpoint/Choice/Clue/Question/Stop/Settings), `QuestEntitlement`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/quest-builder/quests` | Danh sách quest tôi đã dựng (bản nháp + đã phát hành) | — | `[QuestDraft]` (suy luận) |
| POST | `/v1/api/quest-builder/quests` | Tạo / lưu quest (bản nháp: checkpoint, câu hỏi, gợi ý, lựa chọn, độ khó) | `QuestDraft` (suy luận) | `QuestDraft` (suy luận) |
| GET | `/v1/api/quest-builder/quests/{id}` | Lấy 1 quest đã dựng (suy luận — chưa thấy path này trong danh sách trích) | — | `QuestDraft` (suy luận) |
| PATCH | `/v1/api/quest-builder/quests/{id}` | Sửa 1 quest đã dựng (suy luận) | `QuestDraft` (suy luận) | `QuestDraft` (suy luận) |

- ⚠️ `/v1/api/quest-builder/questsr` — chuỗi bị cắt, **không phải endpoint riêng**.

### 2.25. Nhóm quest-runs — Lượt chơi quest

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `QuestRunState`, `QuestLocalRun`, `QuestLocalAnswer`, `QuestLocalCheckpoint`, `QuestLocalClue`, `QuestLocalStopVisit`, `QuestStopVisitResult`, `QuestHistoryEntry`, `RunChoice`, `RunQuestion`, `QuestProximity`, `QuestArMarker`, `QuestArObject`, `QuestArClip`, `QuestArTapResult`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/quest-runs/` | Danh sách lượt chơi quest (của tôi / theo quest) | query `questId?` (suy luận) | `[QuestRunState]` (suy luận) |
| POST | `/v1/api/quest-runs/` | Bắt đầu 1 lượt chơi quest mới | `{questId}` (suy luận) | `QuestRunState` (suy luận) |
| POST | `/v1/api/quest-runs/{id}/checkpoints` | Ghi nhận đã tới 1 checkpoint / trả lời 1 câu hỏi (suy luận — chưa thấy path này trong danh sách trích; luồng chơi gồm gợi ý nóng/lạnh, quét QR/barcode, AR) | `{checkpointId, answer?}` (suy luận) | `QuestRunState` (suy luận) |

### 2.26. Nhóm me — Thông tin của tôi: sao, AI credits, subscription, tracks, quest runs, privacy zones

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì (toàn bộ nhóm này chưa có).
**Model liên quan:** `StarWallet`, `StarTransaction`, `StarExchangeTerms`, `AiCreditWallet`, `AiCreditTransaction`, `AiCreditTransactionPage`, `SubscriptionSummary`, `TrackDay`, `TrackDaySummary`, `TrackSegment`, `TrackVisit`, `TrackRecap`, `TrackChunkUploadResult`, `TrackRecorderStartRequest`, `TrackSettings`, `TrackShareRoute`, `TrackProvince`, `TrackDeletionResult`, `TrackerConfig`, `TrackerNotificationStrings`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/me/stars` | Ví sao của tôi (số dư + lịch sử) | — | `StarWallet` (suy luận: balance + transactions) |
| POST | `/v1/api/me/stars/exchange` | Đổi sao lấy quyền lợi (có giới hạn đổi — theo đặc tả mục 11) | `{rewardId?, amount?}` (suy luận — chưa biết tham số thật) | `StarWallet` / `StarExchangeTerms` (suy luận) |
| GET | `/v1/api/me/ai-credits` | Ví AI credits của tôi | — | `AiCreditWallet` (suy luận: balance) |
| GET | `/v1/api/me/ai-credits/transactions` | Lịch sử giao dịch AI credits | query phân trang (suy luận) | `[AiCreditTransaction]` / `AiCreditTransactionPage` (suy luận) |
| GET | `/v1/api/me/subscription` | Gói PRO của tôi | — | `SubscriptionSummary` (suy luận: proUntil, proNoExpiry, proDaysLeft) |
| GET | `/v1/api/me/tracks` | Các track GPS tôi đã ghi (theo ngày) | — | `[TrackDay]` (suy luận: ngày, quãng đường, địa điểm đã ghé) |
| POST | `/v1/api/me/tracks` | Upload track GPS (suy luận: upload theo đoạn — model `TrackChunkUploadResult`, `TrackRecorderStartRequest`) | `{day, segments[], visits[]}` hoặc từng chunk (suy luận) | `TrackChunkUploadResult` (suy luận) |
| GET | `/v1/api/me/quest-runs` | Lượt chơi quest của tôi | — | `[QuestRunState]` (suy luận) |
| GET | `/v1/api/me/privacy-zones` | Vùng riêng tư của tôi (khu vực ẩn vị trí khi ghi track) | — | `[PrivacyZone]` (suy luận — tên model chưa xác định, suy ra từ tên endpoint) |
| POST | `/v1/api/me/privacy-zones` | Thêm 1 vùng riêng tư (suy luận) | `{name, area}` (suy luận) | `PrivacyZone` (suy luận) |

- ⚠️ Số **500** ở ô thứ 4 trong màn Cài đặt (Hình 14.12, icon tia sáng): đặc tả ghi "chưa xác định chắc chắn là gì" — có thể là AI credits (`/me/ai-credits`) nhưng **chưa xác nhận**. Đừng ghi nhãn "AI Credits" như fact cho tới khi đối chiếu traffic với `/me/ai-credits`.

### 2.27. Nhóm passport — Hộ chiếu: timeline, bản đồ, người dùng

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `VisitedWard`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/passport` | Hộ chiếu của tôi (tỉnh/địa điểm đã đến, stamps) | — | `Passport` (suy luận: visitedWards, provinces, stamps) |
| GET | `/v1/api/passport/timeline` | Timeline hộ chiếu (theo thời gian đã đến từng nơi) | — | `[VisitedWard]` theo thời gian (suy luận) |
| GET | `/v1/api/passport/map` | Bản đồ hộ chiếu (điểm đã đến trên bản đồ) | — | dữ liệu bản đồ hộ chiếu (suy luận) |
| GET | `/v1/api/passport/locations-map` | Bản đồ vị trí đã đến | — | dữ liệu vị trí đã đến (suy luận) |
| GET | `/v1/api/passport/users/{id}` | Hộ chiếu công khai của người dùng khác | — | `Passport` (suy luận) |

- ⚠️ `/v1/api/passport/mapr` — chuỗi bị cắt, **không phải endpoint riêng**.
- Lưu ý: "Passport 18/34 tỉnh" trong log của agent Antigravity lấy từ ảnh marketing (Hồ sơ của user khác, Hình 13.3), **không phải UI thật** — đừng dùng số 18/34 làm dữ liệu mẫu cho hợp đồng này.

### 2.28. Nhóm notifications — Thông báo, thiết bị, đọc tất cả, số chưa đọc

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `AppNotification`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/notifications` | Danh sách thông báo (tab Tất cả / Lời mời / Yêu cầu — theo Hình 14.26) | query `type?` (suy luận) | `[AppNotification]` (suy luận) |
| GET | `/v1/api/notifications/unread-count` | Số thông báo chưa đọc | — | `{count}` (suy luận) |
| POST | `/v1/api/notifications/read-all` | Đánh dấu đã đọc tất cả | `{}` (suy luận) | `{ok}` (suy luận) |
| GET | `/v1/api/notifications/devices` | Thiết bị đã đăng ký nhận thông báo | — | `[Device]` (suy luận) |
| POST | `/v1/api/notifications/{id}/read` | Đánh dấu đã đọc 1 thông báo (suy luận — chưa thấy path này trong danh sách trích) | — | `{ok}` (suy luận) |

### 2.29. Nhóm devices — Đăng ký thiết bị nhận push

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** (đặc tả mục 6 không liệt kê riêng model thiết bị — suy luận model có tên dạng `Device`).

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| POST | `/v1/api/devices/` | Đăng ký thiết bị nhận push (gửi FCM token lên server) | `{fcmToken, platform}` (suy luận) | `Device` (suy luận) |
| DELETE | `/v1/api/devices/{id}` | Hủy đăng ký 1 thiết bị (suy luận) | — | `{ok}` (suy luận) |

- Lưu ý: app dùng FCM channel `goroute_default` (theo manifest). Khi bắt traffic, ghi lại xem token FCM được gửi lên lúc nào (đăng nhập? mở app?).

### 2.30. Nhóm files — Upload file, upload nhiều, upload audio

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** (không có model file riêng trong đặc tả mục 6 — suy luận response trả về URL file).

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| POST | `/v1/api/files/upload` | Upload 1 file/ảnh (đăng bài, check-in, avatar...) | multipart `file` (suy luận) | `{url, fileId?}` (suy luận) |
| POST | `/v1/api/files/upload-multiple` | Upload nhiều file cùng lúc | multipart `files[]` (suy luận) | `[{url, fileId?}]` (suy luận) |
| POST | `/v1/api/files/upload-audio` | Upload file ghi âm | multipart `file` (audio) (suy luận) | `{url, fileId?}` (suy luận) |

- ⚠️ `/v1/api/files/uploadr` — chuỗi bị cắt, **không phải endpoint riêng**.

### 2.31. Nhóm referrals — Mã giới thiệu

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `ReferralStatus`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| POST | `/v1/api/referrals/apply-code` | Nhập mã giới thiệu của người khác (màn Cài đặt hiện "còn 3 ngày" — theo Hình 14.12) | `{code}` (suy luận) | `ReferralStatus` (suy luận: thành công + sao thưởng nếu có) |
| GET | `/v1/api/referrals/status` | Trạng thái giới thiệu của tôi (mã của tôi, ai đã nhập, hạn dùng) | — | `ReferralStatus` (suy luận) |

- ⚠️ `/v1/api/referrals/apply-coder` — chuỗi bị cắt, **không phải endpoint riêng**.

### 2.32. Nhóm book — Travel book (sách ảnh du lịch)

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `TravelBook`, `TravelBookPage`, `BookSlot`, `BookSkeletonDefinition`, `BookSlotDefinition`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/book/pages/{id}` | Lấy 1 trang của travel book | — | `TravelBookPage` (suy luận: layout + các slot ảnh/chữ) |
| GET | `/v1/api/book` | Lấy travel book của tôi (suy luận — chưa thấy path này trong danh sách trích) | — | `TravelBook` (suy luận: thống kê ngày/địa điểm/thành phố/chi tiêu) |
| POST | `/v1/api/book/pages` | Tạo 1 trang sách mới (suy luận — chưa thấy path này trong danh sách trích) | `{layout, slots[]}` (suy luận) | `TravelBookPage` (suy luận) |

- Lưu ý: xuất PDF sách du lịch dùng thư viện `dart_pdf` ở client (theo analysis-notes) — suy luận việc xuất PDF làm ở client từ dữ liệu trang, không qua endpoint riêng. Ghi lại khi bắt traffic nếu thấy endpoint xuất PDF.

### 2.33. Nhóm goong — Proxy Goong: autocomplete, geocode, chi tiết địa điểm

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** (không có model Goong riêng trong đặc tả mục 6 — suy luận response theo dạng dữ liệu Goong: place_id, tên, địa chỉ, tọa độ).

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/goong/autocomplete` | Gợi ý địa điểm Việt Nam khi gõ tìm kiếm (proxy qua backend — API key Goong nằm ở server, app không gọi Goong trực tiếp) | query `input` (suy luận) | `[GoongPrediction]` (suy luận: place_id, tên, địa chỉ) |
| GET | `/v1/api/goong/geocode` | Mã hóa địa chỉ thành tọa độ | query `address` (suy luận) | `{lat, lng}` (suy luận) |
| GET | `/v1/api/goong/place-detail` | Chi tiết 1 địa điểm Goong | query `placeId` (suy luận) | `GoongPlace` (suy luận: tên, địa chỉ, tọa độ, loại) |

### 2.34. Nhóm weather — Thời tiết

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** đã có `/weather` (đủ nhóm).
**Model liên quan:** `CityWeather`, `CityWeatherDay`, `CityWeatherAlert`, `CityAirQuality`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/weather` | Thời tiết theo thành phố / tọa độ (nhiệt độ, cảm giác như, độ ẩm, gió, mưa, mây, áp suất, chất lượng không khí) | query `city?` hoặc `lat, lon` (suy luận) | `CityWeather` (suy luận: hiện tại + `CityWeatherDay[]` theo ngày + `CityWeatherAlert[]` + `CityAirQuality`) |

### 2.35. Nhóm search — Tìm kiếm tổng

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `FeedSearchPage`, `FeedSearchCounts` (gợi ý kết quả tìm kiếm gom theo nhóm).

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/search` | Tìm kiếm tổng hợp (địa điểm, trip, người dùng, món ăn... gom trong 1 response) | query `q` (suy luận) | `{places[], trips[], users[], foods[], counts: FeedSearchCounts}` (suy luận) |

### 2.36. Nhóm routes — Lộ trình theo ngày

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** (không có model route riêng trong đặc tả mục 6 — suy luận response gồm thứ tự điểm dừng + đường đi trên bản đồ).

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/routes/day` | Lộ trình của 1 ngày trong trip (thứ tự điểm dừng + đường nối trên bản đồ) | query `tripId, day` (suy luận) | `Route` (suy luận: danh sách điểm dừng theo thứ tự + polyline) |

### 2.37. Nhóm partner — Đối tác: hoạt động, khách sạn, tổ chức, địa điểm, đánh giá, hội thoại

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `ReviewPartnerResponse` (đánh giá về đối tác); các model partner khác chưa liệt kê riêng trong đặc tả mục 6.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/partner` | Thông tin đối tác của tôi (tài khoản partner) | — | `Partner` (suy luận) |
| GET | `/v1/api/partner/activities` | Hoạt động do tôi (đối tác) đăng | — | `[Activity]` (suy luận) |
| POST | `/v1/api/partner/activities` | Đối tác tạo hoạt động mới (suy luận) | `Activity` (suy luận) | `Activity` (suy luận) |
| POST | `/v1/api/partner/activities/media` | Upload ảnh/video cho hoạt động của đối tác | multipart `file` (suy luận) | `{url}` (suy luận) |
| POST | `/v1/api/partner/activities/orders/redeem` | Đối tác xác nhận khách đã dùng đơn (redeem) | `{orderId}` (suy luận) | `{ok}` (suy luận) |
| GET | `/v1/api/partner/conversations` | Hội thoại của đối tác với khách | — | `[ChatConversation]` (suy luận) |
| GET | `/v1/api/partner/conversations/templates` | Mẫu tin nhắn nhanh của đối tác | — | `[Template]` (suy luận) |
| GET | `/v1/api/partner/hotels` | Khách sạn do tôi (đối tác) quản lý | — | `[Hotel]` (suy luận) |
| POST | `/v1/api/partner/hotels/media` | Upload ảnh/video cho khách sạn của đối tác | multipart `file` (suy luận) | `{url}` (suy luận) |
| GET | `/v1/api/partner/organizations` | Tổ chức của đối tác | — | `[Organization]` (suy luận) |
| GET | `/v1/api/partner/places` | Địa điểm do tôi (đối tác) quản lý | — | `[Place]` (suy luận) |
| GET | `/v1/api/partner/reviews` | Đánh giá về đối tác / về hoạt động của đối tác | — | `[ReviewPartnerResponse]` (suy luận) |

- ⚠️ `/v1/api/partner/hotels/mediar` — chuỗi bị cắt, **không phải endpoint riêng**.

### 2.38. Nhóm partner-onboarding — Đăng ký đối tác, bản nháp

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** (đặc tả mục 6 ghi "partner onboarding drafts" nhưng không liệt kê tên model — suy luận model có tên dạng `PartnerOnboardingDraft`).

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| POST | `/v1/api/partner-onboarding` | Gửi đăng ký làm đối tác | `{organization, ...}` (suy luận) | `{status}` (suy luận) |
| GET | `/v1/api/partner-onboarding/me` | Trạng thái đăng ký đối tác của tôi | — | `{status}` (suy luận) |
| GET | `/v1/api/partner-onboarding/drafts` | Danh sách bản nháp đăng ký đối tác | — | `[PartnerOnboardingDraft]` (suy luận) |
| POST | `/v1/api/partner-onboarding/drafts` | Lưu bản nháp đăng ký đối tác (suy luận) | `{...}` (suy luận) | `PartnerOnboardingDraft` (suy luận) |

### 2.39. Nhóm saved-places — Địa điểm đã lưu

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chỉ có `/saved-places/toggle` — ⚠️ **tên này KHÔNG CÓ trong đặc tả, phải đổi** (xem mục 8).
**Model liên quan:** `SavedItem`, `SavedCategory`, `SavedCategoryDetail`, `SavedItemsOverview`, `SavedPlaceCategory`, `RecentSavedPlace`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/saved-places/overview` | Tổng quan mục đã lưu (theo danh mục) | — | `SavedItemsOverview` (suy luận) |
| GET | `/v1/api/saved-places/recent` | Địa điểm mới lưu gần đây | — | `[RecentSavedPlace]` (suy luận) |
| POST | `/v1/api/saved-places/remove` | Bỏ lưu 1 địa điểm | `{placeId}` (suy luận) | `{ok}` (suy luận) |
| POST | `/v1/api/saved-places` | Lưu 1 địa điểm (suy luận — chưa thấy path này trong danh sách trích; có thể việc lưu đi qua `/saved-places/overview` hoặc một endpoint con chưa trích được) | `{placeId, categoryId?, note?}` (suy luận) | `SavedItem` (suy luận) |
| GET | `/v1/api/saved-places/places/{id}` | Chi tiết 1 mục địa điểm đã lưu (suy luận từ chuỗi cắt `/saved-places/places/r` — chưa chắc chắn) | — | `SavedItem` (suy luận) |

- ⚠️ `/v1/api/saved-places/places/r` và `/v1/api/saved-placesr` — chuỗi bị cắt, **không phải endpoint riêng**. Riêng `/saved-places/places/r` có thể là đầu của `/saved-places/places/{id}` — ghi lại khi bắt traffic.
- ⚠️ **Backend MVP dùng tên `/saved-places/toggle` — tên này không có trong đặc tả.** Khi viết lại, đổi sang dùng đúng các endpoint trên (lưu/bỏ lưu theo `/saved-places` + `/saved-places/remove`), và sửa cả `RemoteExploreRepository` phía Flutter cho khớp (xem audit mục 16).

### 2.40. Nhóm saved-posts — Bài đăng đã lưu

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `SavedPost`, `SavedPostPage`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/saved-posts` | Danh sách bài đăng đã lưu | query phân trang (suy luận) | `[SavedPost]` / `SavedPostPage` (suy luận) |
| POST | `/v1/api/saved-posts` | Lưu 1 bài đăng (suy luận) | `{postId}` (suy luận) | `SavedPost` (suy luận) |
| DELETE | `/v1/api/saved-posts/{id}` | Bỏ lưu 1 bài đăng (suy luận) | — | `{ok}` (suy luận) |

- ⚠️ `/v1/api/saved-posts/r` — chuỗi bị cắt, **không phải endpoint riêng**.

### 2.41. Nhóm saved-categories — Danh mục đã lưu

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `SavedCategory`, `SavedCategoryDetail`, `SavedPlaceCategory`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/saved-categories` | Danh sách danh mục đã lưu của tôi (vd: "Muốn đến", "Đã đến"...) | — | `[SavedCategory]` (suy luận) |
| POST | `/v1/api/saved-categories` | Tạo danh mục đã lưu mới (suy luận) | `{name}` (suy luận) | `SavedCategory` (suy luận) |

### 2.42. Nhóm events — Sự kiện

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `EventAttendee`, `EventTimeInterval` (đặc tả mục 6 không liệt kê riêng model Event — suy luận model có tên `Event`).

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/events` | Danh sách sự kiện (theo thành phố/thời gian) | query lọc (suy luận) | `[Event]` (suy luận: tên, thời gian `EventTimeInterval`, địa điểm, người tham gia) |
| GET | `/v1/api/events/{id}` | Chi tiết 1 sự kiện (suy luận) | — | `Event` + `[EventAttendee]` (suy luận) |
| GET | `/v1/api/events/mine` | Sự kiện của tôi (đã tạo / đã tham gia) | — | `[Event]` (suy luận) |
| POST | `/v1/api/events` | Tạo sự kiện mới (suy luận) | `{...}` (suy luận) | `Event` (suy luận) |

### 2.43. Nhóm meetups — Gặp gỡ

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** (đặc tả mục 6 không liệt kê riêng model meetup — suy luận model có tên dạng `Meetup`).

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/meetups` | Danh sách gặp gỡ / hẹn nhau quanh vị trí | — | `[Meetup]` (suy luận) |
| GET | `/v1/api/meetups/context` | Ngữ cảnh gặp gỡ (gợi ý quanh vị trí/thời gian hiện tại — suy luận) | query `lat?, lon?` (suy luận) | (suy luận) |
| GET | `/v1/api/meetups/mine` | Gặp gỡ của tôi | — | `[Meetup]` (suy luận) |
| POST | `/v1/api/meetups` | Tạo 1 buổi gặp gỡ (suy luận) | `{...}` (suy luận) | `Meetup` (suy luận) |

- ⚠️ `/v1/api/meetups/miner` — chuỗi bị cắt, **không phải endpoint riêng**.

### 2.44. Nhóm city-stories — Stories theo thành phố

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `CityStoryFeed`, `CityStoryGroup`, `CityStoryItem`, `CityStoryLikeResult`, `CityStoryPlaceSummary`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/city-stories` | Danh sách stories (path gốc trong đặc tả chỉ có dạng `/city-stories/` — suy luận đây là endpoint lấy danh sách chung theo thành phố) | query `city?` (suy luận) | `[CityStoryItem]` (suy luận) |
| GET | `/v1/api/city-stories/feed` | Feed stories theo thành phố đang xem | query `city` (suy luận) | `CityStoryFeed` (suy luận: các `CityStoryGroup` theo thành phố) |
| GET | `/v1/api/city-stories/{id}` | 1 story (nhóm story của 1 thành phố / 1 địa điểm) | — | `CityStoryGroup` / `CityStoryItem` (suy luận) |
| POST | `/v1/api/city-stories/{id}/like` | Thích 1 story (suy luận từ model `CityStoryLikeResult` — chưa thấy path này trong danh sách trích) | — | `CityStoryLikeResult` (suy luận) |

### 2.45. Nhóm following — Moments của người theo dõi

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `FollowingMoments`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/following/moments` | Moments (khoảnh khắc) của người tôi theo dõi | — | `FollowingMoments` (suy luận) |
| POST | `/v1/api/following/moments/read` | Đánh dấu đã xem moments | `{}` (suy luận) | `{ok}` (suy luận) |

### 2.46. Nhóm consents — Đồng ý (điều khoản / quyền riêng tư)

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `ConsentState`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/consents` | Danh sách điều khoản cần đồng ý (điều khoản sử dụng, quyền riêng tư...) | — | `[Consent]` (suy luận) |
| POST | `/v1/api/consents` | Gửi xác nhận đã đồng ý | `{consentId, accepted}` (suy luận) | `ConsentState` (suy luận) |
| GET | `/v1/api/consents/me` | Trạng thái đồng ý của tôi | — | `ConsentState` (suy luận) |

### 2.47. Nhóm contributions — Đóng góp địa điểm

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `ContributionModel`, `ContributedPlaceModel`, `ContributorSummaryModel`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| POST | `/v1/api/contributions` | Đóng góp địa điểm mới (dán link Google Maps) | `{mapsUrl, ...}` (suy luận) | `ContributionModel` (suy luận) |
| GET | `/v1/api/contributions` | Danh sách đóng góp (chờ duyệt / đã duyệt) | — | `[ContributionModel]` (suy luận) |
| GET | `/v1/api/contributions/check` | Kiểm tra trước khi đóng góp (link đã tồn tại? địa điểm đã có?) | query `mapsUrl` (suy luận) | `{exists?, placeId?}` (suy luận) |
| GET | `/v1/api/contributions/me` | Đóng góp của tôi | — | `[ContributionModel]` (suy luận) |
| GET | `/v1/api/contributions/me/places` | Địa điểm tôi đã đóng góp | — | `[ContributedPlaceModel]` (suy luận) |
| GET | `/v1/api/contributions/places/{id}` | Đóng góp gắn với 1 địa điểm | — | `[ContributionModel]` (suy luận) |

- Lưu ý: đóng góp được duyệt được thưởng sao (theo đặc tả mục 11) — endpoint nào trả thưởng / trạng thái duyệt chưa xác định; ghi lại khi bắt traffic.

### 2.48. Nhóm place-edit-suggestions — Đề xuất sửa địa điểm

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `PlaceEdit` (theo tên trong đặc tả mục 6 — "PlaceEdit (suggestions)").

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| POST | `/v1/api/place-edit-suggestions/` | Gửi đề xuất sửa thông tin 1 địa điểm | `{placeId, field, suggestedValue, ...}` (suy luận) | `PlaceEdit` (suy luận) |
| GET | `/v1/api/place-edit-suggestions/me` | Đề xuất sửa của tôi | — | `[PlaceEdit]` (suy luận) |

### 2.49. Nhóm social-location — Job xử lý link mạng xã hội

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `SocialLocationPlaceCandidate` (địa điểm ứng viên trích từ link mạng xã hội).

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| POST | `/v1/api/social-location/jobs/` | Tạo job xử lý 1 link mạng xã hội (dán link TikTok/Instagram... → trích địa điểm để tạo lịch trình / lưu địa điểm) | `{url}` (suy luận) | `Job` (suy luận: id job, trạng thái) |
| GET | `/v1/api/social-location/jobs/me` | Job xử lý link của tôi (trạng thái + kết quả) | — | `[Job]` (suy luận: + `SocialLocationPlaceCandidate[]` khi xong) |

- ⚠️ `/v1/api/social-location/jobsr` — chuỗi bị cắt, **không phải endpoint riêng**.

### 2.50. Nhóm reports — Báo cáo vi phạm

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** (đặc tả mục 6 không liệt kê riêng model báo cáo — suy luận model có tên dạng `Report`).

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| POST | `/v1/api/reports` | Báo cáo vi phạm (bài đăng / người dùng / địa điểm / bình luận...) | `{targetType, targetId, reason}` (suy luận) | `{ok}` (suy luận) |

### 2.51. Nhóm public — API công khai (không cần đăng nhập — suy luận)

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chỉ có `/public/marketplace-activities` (1/17).
**Model liên quan:** `AppConfig`, `PublicTrip`, `PublicTripDestination`, `PublicExpense`, `PublicNote`, `PublicMemoryImage`.

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/public/configs` | Cấu hình app từ server (feature flag, phiên bản tối thiểu, thông báo chung...) | — | `AppConfig` (suy luận) |
| GET | `/v1/api/public/events` | Sự kiện công khai | — | `[Event]` (suy luận) |
| GET | `/v1/api/public/events/{id}` | Chi tiết 1 sự kiện công khai | — | `Event` (suy luận) |
| GET | `/v1/api/public/geo` | Dữ liệu địa lý tổng quan | — | (suy luận) |
| GET | `/v1/api/public/geo/provinces/{id}` | Thông tin 1 tỉnh theo id | — | `Province` (suy luận) |
| GET | `/v1/api/public/geo/wards/at` | Xã/phường tại 1 tọa độ (dùng cho xác thực vị trí check-in) | query `lat, lon` (suy luận) | `Ward` (suy luận) |
| GET | `/v1/api/public/hotels` | Khách sạn công khai | — | `[Hotel]` (suy luận) |
| GET | `/v1/api/public/hotels/{id}` | Chi tiết 1 khách sạn công khai | — | `Hotel` (suy luận) |
| GET | `/v1/api/public/marketplace-activities` | Hoạt động marketplace công khai | — | `[Activity]` (suy luận) |
| GET | `/v1/api/public/marketplace-activities/{id}` | Chi tiết 1 hoạt động marketplace | — | `Activity` (suy luận) |
| GET | `/v1/api/public/marketplace-activities/packages/{id}` | Gói của 1 hoạt động marketplace | — | `Package` (suy luận) |
| GET | `/v1/api/public/music-tracks` | Danh sách nhạc (dùng cho video / memory) | — | `[MusicTrack]` (suy luận) |
| GET | `/v1/api/public/trips/{id}` | Trip công khai (màn hình trip được chia sẻ — Hình 14.4) | — | `PublicTrip` (suy luận: ngày, điểm đến, số người, tiền/người, thống kê tim/bình luận/lượt dùng/lượt xem, chip phân loại 7 nhóm) |
| GET | `/v1/api/public/trips/search` | Tìm trip công khai | query `q` (suy luận) | `[PublicTrip]` (suy luận) |
| GET | `/v1/api/public/users/{id}` | Hồ sơ công khai của người dùng khác | — | `UserProfile` (suy luận) |

- ⚠️ `/v1/api/public/geo/provincesr` — chuỗi bị cắt, **không phải endpoint riêng**.
- ⚠️ Nhóm `/public` suy luận là không cần đăng nhập (từ tên "public") — nhưng phải xác nhận bằng traffic: nếu server vẫn đòi Bearer token thì sửa lại nhãn này.

### 2.52. Nhóm location-images — Ảnh địa điểm

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** (không có model ảnh địa điểm riêng trong đặc tả mục 6 — suy luận response là danh sách URL ảnh).

| Method (suy luận) | Path | Mục đích | Request (suy luận) | Response (suy luận) |
|---|---|---|---|---|
| GET | `/v1/api/location-images` | Ảnh của 1 địa điểm (thư viện ảnh trong chi tiết địa điểm) | query `placeId` (suy luận) | `[{url, ...}]` (suy luận) |
| POST | `/v1/api/location-images` | Thêm ảnh cho 1 địa điểm (suy luận — có thể đi qua `/files/upload` rồi gắn vào địa điểm) | multipart `file` + `placeId` (suy luận) | `{url}` (suy luận) |

### 2.53. Nhóm ws — WebSocket realtime

**Trạng thái: SUY LUẬN — chưa kiểm chứng bằng traffic thật, phải đối chiếu sau khi bắt traffic.**
**Backend MVP:** chưa có gì.
**Model liên quan:** `TripRealtimeEvent`, `UserRealtimeEvent`, `ChatInboxUpdate`, `ChatOutboxEntry`.

| Kênh | Path | Mục đích | Ghi chú (suy luận) |
|---|---|---|---|
| WebSocket | `/v1/api/ws` | Kênh realtime: cập nhật trip theo thời gian thực (thành viên sửa lịch trình, check-in mới...), cập nhật inbox chat, thông báo | Client gốc có `trip_realtime_client` + `trip_realtime_router`. Cách truyền token lúc bắt tay (query param hay header) **chưa biết**. Các loại event suy luận từ tên model: `TripRealtimeEvent` (thay đổi trong trip), `UserRealtimeEvent` (sự kiện về người dùng), `ChatInboxUpdate` (tin nhắn mới). Format message (JSON dạng nào, tên trường `type`/`event`...) **chưa biết** — phải bắt traffic WebSocket thật mới xác định được. |

---

## 3. Chưa biết — KHÔNG ĐƯỢC ĐOÁN

Những mục dưới đây **chưa có dữ liệu** — agent nối backend **không được tự bịa** mà phải để trống / đánh dấu TODO và đối chiếu sau khi bắt traffic (xem mục 4). Nếu buộc phải có giá trị tạm để chạy demo, ghi rõ là **giá trị tạm tự đặt, không phải của app gốc** trong code và trong MEMORY.md.

1. **Base URL API thật.** Chỉ biết host deep link `onestudy.id.vn`; probe ngày 05/12/2026: host sống nhưng `GET /` và `GET /v1/api/` đều trả 404. Không hardcode base URL nào khác.
2. **Method HTTP thật** của từng endpoint (file này suy luận theo REST).
3. **Tên field JSON chính xác** của 332 model (chỉ có tên class từ `fromJson`). Đặc biệt: tên field của `Trip`, `Place`, `Checkin`, `Expense`, `User`, `AssistantProposal`, `AiTripJob`.
4. **Hình dạng envelope response thật** (tên trường bọc ngoài `data`, trường phân trang, trường báo lỗi).
5. **Cách phân trang thật** (page/size hay cursor, tên tham số, tên trường con trỏ).
6. **Cách truyền token cho WebSocket** `/v1/api/ws` và format message realtime.
7. **Logic server:**
   - Công thức tính sao check-in theo mức xác thực (chỉ biết: tối đa 50 sao/ngày; mở trip mới tốn 10 sao).
   - Thuật toán xếp hạng feed "Dành cho bạn" (`/feed/for-your`) và thứ tự hiển thị.
   - Gợi ý của trợ lý AI Pengoo và AI trip (thuật toán + dữ liệu đầu vào).
   - Giá marketplace / PRO / AI credits; SKU in-app purchase.
   - Thuật toán đơn giản hóa nợ Splitwise chi tiết.
   - Thời gian hết hạn access/refresh token; giới hạn đổi sao (`StarExchangeTerms`).
   - Điều kiện đủ để đánh giá (`/reviews/eligibility` trả về gì).
8. **Các chuỗi bị cắt trong binary** (không phải endpoint — đã đánh dấu ⚠️ trong từng nhóm): `/authr`, `/saved-placesr`, `/users/searchr`, `/users/blocksr`, `/reviews/feedr`, `/posts/policyr`, `/passport/mapr`, `/meetups/miner`, `/files/uploadr`, `/auth/refreshr`, `/ai-trips/eligibilityr`, `/quest-builder/questsr`, `/assistant/mer`, `/assistant/proposals/r`, `/saved-posts/r`, `/public/geo/provincesr`, `/partner/hotels/mediar`, `/saved-places/places/r`, `/social-location/jobsr`, `/referrals/apply-coder`, `/ai-trip-generations/r`.
9. **Hai con số không có căn cứ — không dùng:** "+10 sao" cho mỗi lần check-in (10 sao là phí mở trip mới) và "trừ 10 AI credits" cho mỗi lần tạo AI trip.
10. **Đăng nhập bằng email** — không có endpoint trong đặc tả; chỉ có `/auth/google` (và có thể Apple qua Firebase Auth).
11. **Endpoint `/saved-places/toggle`** — tên do backend MVP tự đặt, không có trong đặc tả; phải đổi sang đúng tên theo đặc tả (nhóm 2.39).
12. **Số 500 ở ô thứ 4 màn Cài đặt** (icon tia sáng, Hình 14.12) — chưa xác định chắc chắn là AI credits hay điểm gì khác.
13. **Tên field của envelope lỗi** (error body) và mã lỗi riêng của server.

---

## 4. Quy trình đối chiếu sau khi bắt traffic (làm theo thứ tự)

Làm theo hướng dẫn bắt traffic trong `huong-dan-bat-traffic-api.md` (HTTP Toolkit, chỉ bắt trên điện thoại + tài khoản của chính mình; **không gửi token/JWT nào cho bất kỳ ai**). Sau khi có file capture, đối chiếu file hợp đồng này theo checklist:

1. **Ghi base URL thật** (host + có tiền tố nào khác ngoài `/v1/api` không) và điền vào mục 0, thay `{BASE_URL}`.
2. **Ghi envelope thật:** tên trường bọc ngoài, tên trường phân trang, tên trường báo lỗi — cập nhật mục 0.
3. **Với từng endpoint trong mục 2:** ghi method thật; nếu method suy luận sai thì sửa; nếu path thật khác path trong file (ví dụ có thêm hậu tố) thì sửa; ghi tên field JSON thật vào cột Response (thay cho shape suy luận); đổi nhãn nhóm từ `SUY LUẬN` → `ĐÃ KIỂM CHỨNG (ngày + nguồn capture)`.
4. **Endpoint nào trong file này không xuất hiện trong traffic** (ví dụ endpoint chỉ gọi trong luồng chưa thao tác tới) thì giữ nhãn `SUY LUẬN` và ghi chú "chưa gặp trong traffic đợt này".
5. **Endpoint nào xuất hiện trong traffic mà không có trong file này** thì bổ sung vào đúng nhóm (đây là cách phát hiện endpoint bị sót do chuỗi trích không đủ).
6. **Đối chiếu các mục "chưa biết" ở mục 3:** gạch bỏ từng mục khi đã có dữ liệu thật (đặc biệt: công thức sao, giá credits, envelope, phân trang).
7. **Viết lại client Flutter** (`Remote*Repository` + DTO) theo shape thật — không giữ shape do backend MVP tự đặt. Bỏ endpoint tự đặt tên (`/saved-places/toggle`), bỏ các con số tự đặt (+10 sao check-in, trừ 10 AI credits).
8. **Cập nhật MEMORY.md** của project sau mỗi đợt đối chiếu: endpoint nào đã kiểm chứng, endpoint nào còn suy luận, base URL đã xác nhận hay chưa.

---

## 5. Thứ tự ưu tiên nối backend (đề xuất)

Nối theo thứ tự này để app chạy được sớm nhất với dữ liệu thật, các nhóm sau bổ sung dần:

1. **P0 — Nền tảng:** auth → users/me → public/configs → devices (push) → files/upload.
2. **P1 — Khám phá:** places/search + places/{id} → foods → weather → goong/* → location-images.
3. **P2 — Xã hội:** feed/for-your → posts/feed + posts → content-comments → checkins (+ visited-wards) → following/moments → city-stories.
4. **P3 — Trip:** trips (+ invitations/join-by-code) → personal-expenses → settlements → wallet → routes/day → public/trips (trip chia sẻ).
5. **P4 — AI:** assistant/conversations → ai-trips/eligibility → ai-trip-generations/stream → me/ai-credits (+ transactions).
6. **P5 — Thương mại:** public/marketplace-activities → activity-bookings/search → activity-orders → marketplace-cart → marketplace-chat → hotel-bookings.
7. **P6 — Hồ sơ & hệ thống:** me/stars (+ exchange) → me/subscription → passport → notifications (+ read-all/unread-count) → referrals → saved-* (places/posts/categories).
8. **P7 — Nâng cao:** quests + quest-builder + quest-runs → events + meetups → reviews → contributions + place-edit-suggestions → social-location/jobs → book/pages → reports → consents → search (tổng).
9. **P8 — Đối tác & realtime (cuối cùng):** partner + partner-onboarding → ws (WebSocket realtime).

> Sau khi nối xong P0–P3 và đối chiếu traffic, app đã chạy được với dữ liệu thật cho các luồng chính (đăng nhập, khám phá, feed, trip, chi phí). Các nhóm P4–P8 bổ sung dần theo đúng hợp đồng này.
