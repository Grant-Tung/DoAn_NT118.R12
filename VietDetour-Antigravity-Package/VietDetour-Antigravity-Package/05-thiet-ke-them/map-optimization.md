# Đặc tả tối ưu bản đồ và địa điểm — OnDetour / GoRoute

Ngày viết: 05/12/2026. Ngôn ngữ: tiếng Việt. Chỉ là tài liệu — không sửa code project nào.

**Căn cứ đã đọc:**
- Đặc tả `VietDetour-Rebuild-Spec.docx` mục 13–14 (đặc biệt Hình 13.4 bản đồ bạn bè; Hình 14.9 Home/Map Hà Nội; Hình 14.10 Khám phá; Hình 14.21–14.22 check-in; Hình 14.23–14.25 chi tiết địa điểm Hồ Hoàn Kiếm).
- `antigravity-audit.md` (phần bản đồ: agent đã dùng `flutter_map 8.4.0` + OpenStreetMap; style "Địa hình" không có căn cứ; `place_detail_screen.dart` thiếu nhiều thành phần; check-in dùng ảnh mock).
- `api-contract-draft.md` nhóm 2.4 places, 2.33 goong, 2.35 search, 2.36 routes, 2.39 saved-places.
- Dữ liệu địa điểm OSM: lấy từ task places-data (chạy song song) — tài liệu này KHÔNG tự kéo lại dữ liệu, chỉ định nghĩa hợp đồng dữ liệu mà bản đồ cần (mục 4.1). Lúc viết tài liệu này chưa có file seed nào được bàn giao (đã kiểm tra `~/workspace/vietdetour/` — chưa có file places-data).

**Số liệu giá/chính sách trong tài liệu này đều đã kiểm chứng bằng browser.search/browser.open ngày 05/12/2026** (nguồn ghi ở mục 7). Số nào chưa kiểm chứng được sẽ ghi rõ "chưa kiểm chứng".

---

## 0. Khuyến nghị cuối cùng (đọc 1 phút là đủ)

| Việc | Dùng cái nào | Chi phí | Cần key? |
|---|---|---|---|
| Hiển thị bản đồ | `flutter_map` + tile OpenStreetMap (đang dùng — giữ nguyên) | Miễn phí | Không |
| Tìm kiếm địa điểm VN (gõ là gợi ý) | Goong Autocomplete qua proxy backend `/v1/api/goong/autocomplete` | Free credit $100 lúc đăng ký; mặc định 1.000 req/ngày | Có — Goong REST key, **để ở server, không nhúng vào app** |
| Chỉ đường / vẽ lộ trình theo ngày | Goong Directions qua proxy backend; chưa có key thì vẽ đường thẳng + khoảng cách haversine tạm | Nằm trong free credit Goong | Có — cùng key Goong trên |
| Geocode / reverse geocode lẻ | Goong Geocode qua proxy; dự phòng Nominatim public (tối đa 1 req/giây, chỉ tác vụ lẻ) | Miễn phí trong hạn mức | Goong: có. Nominatim: không |
| Dữ liệu địa điểm (tên, sao, review, giá tour) | Seed OSM từ task places-data + Goong Place Detail bổ sung | Miễn phí (ODbL) + Goong credit | Không (seed) / Có (Goong) |
| Bản đồ đẹp như app gốc (style sáng Mapbox) | Khi có key Goong: `mapbox_maps_flutter` + Goong style; chưa có key: giữ OSM | Goong free credit; Mapbox SDK cần token riêng để tải | Có |
| Google Maps | **Không dùng** cho bản này (xem lý do ở mục 1.3) | — | — |

**Nguyên tắc xuyên suốt:** bản đồ hiển thị và dữ liệu địa điểm phải chạy được **hoàn toàn miễn phí, không cần key** ở giai đoạn hiện tại (OSM + seed local). Goong chỉ bật thêm khi người dùng đã tạo key — code phải chạy tốt cả khi chưa có key (fallback OSM), không được crash hay hiện bản đồ trống.

---

## 1. Hiện trạng — agent Antigravity đã làm gì, còn thiếu gì

Theo `antigravity-MEMORY.md` và audit:

**Đã làm đúng:**
- `map_screen.dart`: `flutter_map 8.4.0` + `latlong2 0.10.1`, tile OpenStreetMap, chuyển Bản đồ / Danh sách, pin địa điểm hồng + avatar bạn bè, chip lọc, card chi tiết khi bấm pin.
- `home_screen.dart`: chọn thành phố "Hà Nội", ô "Tìm địa điểm", chip Đề xuất / Bạn bè / Sự kiện, bottom sheet "Khuya rồi, ăn gì đây?" (Ăn đêm / Đi uống / Hỏi Pengoo), "Điểm đến quanh Hà Nội".
- `place_detail_screen.dart` đã có (nhưng log không mô tả nội dung — audit mục 12 cho thấy thiếu nhiều thành phần, xem mục 4.2).
- `checkin_screen.dart`: luồng 2 bước đúng (Hình 14.21–14.22), chỉ sai phần thưởng sao (+10 sao là sai — xem audit mục 7).

**Còn thiếu / sai — đây chính là việc của tài liệu này:**
1. **Chưa gom marker (clustering):** khi zoom xa (xem cả thành phố / cả nước như Hình 13.4 bản đồ bạn bè), hàng trăm pin chồng lên nhau, vừa rối vừa chậm. Chưa có package clustering.
2. **Chưa cache tile đúng cách — và có hiểu lầm cần sửa:** brief gốc ghi "cache tile offline (flutter_map_caching), preload tile". Hai lỗi trong câu đó:
   - **Tên package sai:** không có package nào tên `flutter_map_caching`. Tên đúng là **`flutter_map_tile_caching`** (viết tắt FMTC). Package nhẹ thay thế là `flutter_map_cache`.
   - **Tile OSM cấm tải trước/offline:** chính sách Tile Usage Policy của OSMF (đã đọc toàn văn ngày 05/12/2026) cấm rõ "bulk downloading" và cấm tính năng "Download để dùng offline" trên `tile.openstreetmap.org`. Cache khi người dùng đang xem (tối thiểu 7 ngày) là **bắt buộc**, nhưng tải trước cả vùng / tải để dùng offline là **bị cấm và có thể bị chặn không báo trước**. Xem chi tiết mục 2.2.
3. **Tìm kiếm chưa tối ưu:** chưa rõ có debounce + hủy request cũ không; nếu autocomplete đang gọi Nominatim public thì **vi phạm policy** (Nominatim cấm client-side autocomplete — xem mục 2.4).
4. **Style "Địa hình" không có căn cứ:** audit mục 18 — app thật dùng style sáng (Mapbox light style, đặc tả mục 13.4). Nút chuyển style Tiêu chuẩn / Địa hình cần bỏ hoặc làm lại theo mục 2.5.
5. **Goong chưa nối:** backend MVP chưa có nhóm `/goong` nào (0 endpoint). Toàn bộ tìm kiếm/chỉ đường VN đang dựa vào OSM/Nominatim hoặc mock.
6. **Chi tiết địa điểm thiếu thành phần:** "Tên gốc", "Có trong 154 lịch trình", Tour & Hoạt động kèm giá VND, nút "Check-in" viền đứt, bottom sheet "Lưu hoặc thêm" — xem checklist mục 4.2.
7. **Chưa có endpoint `/places/map-tiles`:** bản đồ đang load pin kiểu gì chưa rõ; đúng ra chỉ load pin trong vùng đang xem (bbox) — xem mục 2.6.

---

## 2. So sánh lựa chọn bản đồ cho app Việt Nam

### 2.1. Bảng so sánh (số liệu kiểm chứng ngày 05/12/2026)

| Tiêu chí | OpenStreetMap qua `flutter_map` (đang dùng) | Goong (Việt Nam) | Google Maps (`google_maps_flutter`) | Mapbox (`mapbox_maps_flutter`) |
|---|---|---|---|---|
| Hiển thị bản đồ | Raster tile OSM, style sáng mặc định | Vector style riêng (Goong style), giống Mapbox | Native SDK, dữ liệu Google | Vector style, app gốc dùng cái này |
| Giá hiển thị bản đồ | **Miễn phí** (tuân thủ Tile Usage Policy) | Map tiles key: ~1.000 map loads/tháng mặc định; sau credit $100 thì Map Loads $3,00/1.000 | Native mobile SDK: **map loads không giới hạn** theo bảng giá Google (kiểm chứng 10/2026), nhưng **bắt buộc bật billing** | Miễn phí 50.000 web loads/tháng, **25.000 mobile MAU/tháng**; trên đó $4/1.000 MAU; **bắt buộc thẻ tín dụng** để kích hoạt free tier |
| Tìm kiếm địa điểm VN | Nominatim: yếu tiếng Việt, **cấm autocomplete**, tối đa 1 req/giây | **Autocomplete tốt nhất cho VN** (địa chỉ, tên quán, tên đường VN): $1,40/1.000 sau credit | Places Autocomplete ~$2,83/1.000 session (theo bảng so sánh trên goong.io) | Search Box: 1.000 session miễn phí/tháng rồi $12,50/1.000 — đắt |
| Chỉ đường | Không có sẵn (cần OSRM tự host hoặc API khác) | Directions $2,50/1.000 sau credit | Directions $5,00/1.000 (theo bảng goong.io) | Directions miễn phí 100.000 req/tháng, trên đó $2/1.000 |
| Geocode / reverse | Nominatim (giới hạn chặt) | Forward $3,50/1.000; Reverse $1,50/1.000 sau credit | Geocoding $5,00/1.000 | Temporary geocoding miễn phí 100.000 req/tháng |
| Dữ liệu Việt Nam | OSM: đường, địa danh VN khá đầy đủ; tên quán/địa điểm du lịch phụ thuộc cộng đồng đóng góp | **Tốt nhất cho VN**: địa chỉ, hẻm, tên đường, POI VN; bản đồ hiển thị đúng biển đảo VN | Tốt toàn cầu nhưng **không hiển thị Hoàng Sa / Trường Sa** (lý do nhóm VNM chuyển sang Goong — theo bài dev.to) | Dữ liệu OSM-derived, tương tự OSM |
| Hiển thị biển đảo VN | Đúng (OSM vẽ Hoàng Sa/Trường Sa) | Đúng | **Không hiển thị** | Đúng |
| Key / tài khoản | Không cần | Cần 2 loại key: Map tiles key + REST API key (tạo tại goong.io, có $100 credit khi đăng ký) | Cần Google Cloud project + API key + bật billing | Cần tài khoản Mapbox + access token; **KHÔNG dùng lại `MAPBOX_ACCESS_TOKEN` trong APK** (key của app gốc) |
| Flutter SDK | `flutter_map` (pure Dart, chạy đủ 6 nền tảng) | **Không có SDK Flutter chính thức** — dùng `mapbox_maps_flutter` + Goong style URL, hoặc gọi REST `rsapi.goong.io` | `google_maps_flutter` (chính thức, Android/iOS/web) | `mapbox_maps_flutter` 3.0.0 (chính thức) |
| Giới hạn mặc định | Tile policy OSMF (xem mục 2.2) | REST key: **1.000 req/ngày, 5 req/giây**; Map tiles key: ~1.000 loads/tháng; vượt thì HTTP 429 | Theo quota Google Cloud | Theo MAU / loads |
| License dữ liệu | ODbL (share-alike) + ghi attribution `© OpenStreetMap contributors` | Thương mại (theo điều khoản Goong) | Thương mại | Thương mại |

### 2.2. OpenStreetMap — dùng sao cho đúng luật (đọc kỹ, agent hay sai chỗ này)

Chính sách Tile Usage Policy của OSMF (đọc toàn văn tại `operations.osmfoundation.org/policies/tiles/`, kiểm chứng 05/12/2026):

**Bắt buộc:**
- Dùng đúng URL `https://tile.openstreetmap.org/{z}/{x}/{y}.png` (HTTPS, không dùng HTTP).
- Hiện attribution rõ ràng trên bản đồ, thường ở góc dưới phải: `© OpenStreetMap contributors`. **Không giấu attribution dưới UI, sau nút toggle hay ngoài màn hình.**
- Gửi `User-Agent` riêng, nêu tên app (ví dụ `OnDetour/1.0 (+https://ondetour.example; contact: dev@example.com)`). **Không dùng User-Agent mặc định của thư viện** (okhttp, Dart HttpClient...) — traffic dùng UA mặc định **sẽ bị chặn không báo trước**.
- Cache tile theo HTTP header, hoặc tối thiểu **7 ngày** nếu cache không đọc được header. Không gửi `Cache-Control: no-cache` / `Pragma: no-cache`.
- Không hard-code URL tile — phải đổi được qua config mà không cần phát hành bản mới (dùng `MapConfig.tileUrlTemplate`).

**Cấm:**
- **Bulk download ("scrape") tile** và **mọi tính năng "tải bản đồ để dùng offline"** trên `tile.openstreetmap.org` (tải trước cả vùng, tải nhiều mức zoom "phòng khi cần", quét bbox rộng ở zoom ≥ 14, bot quét bản đồ). Vi phạm sẽ bị chặn không báo trước, vi phạm nhiều lần có thể bị chặn dài hạn ở mức mạng.
- Dùng URL HTTP, giả mạo User-Agent của app khác, chặn header Referer.

**Hệ quả cho app này:**
- **Không làm nút "Tải bản đồ offline" với tile OSM.** Nếu sau này thật sự cần offline, chỉ được làm khi chuyển sang nguồn tile cho phép offline: tự host tile server, hoặc nhà cung cấp thương mại cho phép (kiểm chứng điều khoản trước), hoặc vector tile từ nhà cung cấp cho phép đóng gói offline.
- Cache "khi xem" (tile đã xem thì lưu lại ≥ 7 ngày, lần sau mở lại không tải lại) là **đúng và bắt buộc** — đây là cache hợp lệ, khác với tải trước.
- **Preload chỉ trong giới hạn:** chỉ tải tile của viewport hiện tại + 1 vòng đệm xung quanh (look-ahead ngắn kiểu trình duyệt). **Không preload cả thành phố / nhiều mức zoom "phòng khi cần"** — đó là bulk download.

### 2.3. Goong — lựa chọn cho mọi thứ "Việt Nam" (tìm kiếm, chỉ đường, geocode)

Goong (goong.io) là nhà cung cấp bản đồ Việt Nam, thay thế Google APIs. Đã kiểm chứng từ `docs.goong.io/rest/api-key/` và `goong.io/pricing-plans/`:

**2 loại key (tạo tại trang tài khoản Goong):**
- **Map tiles key** — chỉ dùng để hiển thị bản đồ (map view). Giới hạn mặc định ~1.000 map loads/tháng.
- **REST API key** — dùng cho mọi REST API (Autocomplete, Geocode, Directions, Place Detail, Distance Matrix...). Giới hạn mặc định **1.000 request/ngày, 5 request/giây**; vượt thì trả `HTTP 429 Too Many Requests`.

**Giá (đăng ký mới được tặng $100 credit; sau khi hết credit thì trả theo lượt dùng, bậc dưới 100.000 req/tháng):**

| Dịch vụ | Giá / 1.000 request (sau credit) |
|---|---|
| Map Loads | $3,00 |
| Directions | $2,50 |
| Autocomplete | $1,40 |
| PlaceDetail / SingleSearch + PlaceDetail | $7,00 |
| Reverse Geocoding | $1,50 |
| Distance Matrix | $2,50 |
| Forward Geocoding | $3,50 |
| Static Map | $1,00 |

Gói trả trước (nếu dùng nhiều): Lite < 2.000.000đ (30.000 req/tháng), Basic > 2.000.000đ (100.000 req/tháng), Pro > 5.000.000đ (200.000 req/tháng), Business > 10.000.000đ (400.000 req/tháng).

**Dịch vụ Goong dùng cho app này (REST tại `rsapi.goong.io`):**
- `GET /Place/AutoComplete` — gợi ý địa điểm khi gõ (cái app cần nhất).
- `GET /Geocode` — địa chỉ → tọa độ; `GET /Geocode?latlng=...` — reverse geocode.
- `GET /Direction` — chỉ đường (xe máy / ô tô / đi bộ — kiểm chứng tham số `vehicle` trong docs khi nối).
- `GET /Place/Detail` — chi tiết 1 địa điểm theo `place_id`.
- `GET /DistanceMatrix` — ma trận khoảng cách/thời gian giữa nhiều điểm (dùng để tính tổng quãng đường trip, sắp xếp thứ tự điểm dừng).

**Goong trong Flutter — không có SDK chính thức, 2 cách làm:**
1. **Bản đồ hiển thị:** dùng `mapbox_maps_flutter` + style URL của Goong (`https://tiles.goong.io/assets/goong_map_web.json`) + Map tiles key. Lưu ý: cách này cần cấu hình token để tải Mapbox SDK (theo bài hướng dẫn trên dev.to) — tốn công tích hợp, chỉ làm khi thật sự cần style Goong.
2. **REST API:** gọi thẳng `rsapi.goong.io` bằng Dio — đơn giản, không cần SDK nào. **Đây là cách khuyến nghị:** giữ `flutter_map` + OSM để hiển thị, chỉ dùng Goong REST cho tìm kiếm/chỉ đường/geocode.

**Quy tắc key Goong (bắt buộc):** key Goong **chỉ nằm ở backend** (proxy `/v1/api/goong/*` — đã có trong hợp đồng API mục 2.33). App Flutter **không bao giờ** gọi `rsapi.goong.io` trực tiếp và không nhúng key vào code / `--dart-define` công khai. Key do người dùng tự tạo tại goong.io, tự nạp vào biến môi trường của server.

### 2.4. Google Maps — không dùng cho bản này

- Native mobile SDK (`google_maps_flutter`) thì map loads không giới hạn theo bảng giá Google, nhưng **bắt buộc bật billing** (cần thẻ + Google Cloud project), Places API tính phí theo lượt ($2,83/1.000 session autocomplete).
- **Không hiển thị Hoàng Sa / Trường Sa** — app du lịch Việt Nam không chấp nhận được.
- Kết luận: không dùng. Chỉ cân nhắc lại nếu sau này app mở rộng ra quốc tế và cần dữ liệu Places toàn cầu.

### 2.5. Mapbox — app gốc dùng, bản rebuild chỉ dùng khi có key mới

- App gốc dùng Mapbox (trong APK có `libmapbox-maps.so`, `MAPBOX_ACCESS_TOKEN` trong `.env`). **Key đó là của app gốc — tuyệt đối không dùng lại.**
- Free tier Mapbox (kiểm chứng tại mapbox.com/pricing, 05/12/2026): 50.000 web map loads/tháng, **25.000 mobile MAU/tháng**, 100.000 temporary geocoding + 100.000 Directions/tháng; trên đó $5/1.000 web loads, $4/1.000 mobile MAU. **Cần thẻ tín dụng để kích hoạt free tier.**
- Chỉ dùng Mapbox khi người dùng tự tạo tài khoản + key mới, và chỉ để hiển thị bản đồ (style sáng giống app gốc) hoặc để chạy Goong style qua `mapbox_maps_flutter`.

### 2.6. Khuyến nghị cuối cùng theo từng việc

| Việc | Quyết định |
|---|---|
| Hiển thị bản đồ (mặc định, không key) | `flutter_map` + OSM raster, đúng Tile Usage Policy (mục 2.2). Style sáng mặc định — giống app gốc. |
| Hiển thị bản đồ (khi có key Goong) | `mapbox_maps_flutter` + Goong style URL; fallback về OSM nếu key lỗi/hết hạn. Giai đoạn 2, không chặn giai đoạn 1. |
| Tìm kiếm địa điểm (gõ là gợi ý) | Goong Autocomplete qua proxy backend. Chưa có key: dùng `/places/search` trên seed OSM (tìm trong dữ liệu local, không gọi Nominatim autocomplete). |
| Chỉ đường / lộ trình ngày | Goong Directions qua proxy. Chưa có key: vẽ đường thẳng nối các điểm + khoảng cách haversine, ghi rõ trên UI là "khoảng cách đường chim bay" (không giả vờ là đường đi thật). |
| Geocode / reverse lẻ | Goong Geocode qua proxy; dự phòng Nominatim public với đúng policy (xem mục 3.4). |
| Dữ liệu địa điểm | Seed OSM (task places-data) làm nguồn chính; Goong Place Detail bổ sung khi có key. |
| Chế độ tối | Xem mục 3.5 — không dùng style "Địa hình". |

---

## 3. Tối ưu hiệu năng

### 3.1. Gom marker — `flutter_map_marker_cluster`

**Vấn đề:** Hình 13.4 (bản đồ bạn bè cả Đông Nam Á) và Hình 14.9 (bản đồ Hà Nội) đều có nhiều pin cùng lúc. Không gom thì vừa rối mắt vừa chậm (mỗi marker là 1 widget).

**Package:** `flutter_map_marker_cluster` **^8.2.2** (tương thích `flutter_map` ^8.0.0 — agent đang dùng 8.4.0 nên khớp; Dart 3 compatible; cập nhật 23/09/2025). Đây là bản port của Leaflet.markercluster.

**Cách làm:**
- Tách 3 layer riêng, gom độc lập: (1) pin địa điểm (pin hồng), (2) avatar bạn bè (avatar tròn), (3) vị trí hiện tại (chấm xanh — không gom, luôn hiện riêng).
- Cluster hiển thị số lượng bên trong, màu nền hồng `#FF3B6B` (đúng accent app), chữ trắng; bấm vào cluster thì zoom vào để tách.
- `maxClusterRadius` ~45–50 (mặc định), `disableClusteringAtZoom` = 16 (zoom ≥ 16 thì hiện từng pin).
- Khi số pin trong viewport < 50 thì có thể tắt gom tạm để đỡ giật — đo thực tế rồi quyết, ghi "Đã tự quyết".
- Mẫu code xem mục 5.3.

### 3.2. Cache tile — tên package đúng + giới hạn pháp lý

**Tên package đúng (sửa lại brief cũ):**
- **`flutter_map_tile_caching`** (FMTC): cache đầy đủ + tải vùng để dùng offline. Maintenance status "Average" (theo Flutter Gems) — cân nhắc kỹ trước khi dùng; nếu chỉ cần cache đĩa thì package nhẹ hơn là đủ.
- **`flutter_map_cache` ^2.1.0**: plugin cache gọn nhẹ cho tile layer (cập nhật 11/04/2026, hỗ trợ `flutter_map` >= 6.0.0 < 9.0.0). **Khuyến nghị dùng cái này cho giai đoạn 1** (ít rủi ro bảo trì hơn FMTC).
- Cách thủ công không thêm package: `CachedTileProvider` dùng `cached_network_image` (đã có sẵn trong nhiều project) — xem mẫu code mục 5.3.

**Quy tắc cache (theo Tile Usage Policy OSMF — mục 2.2):**
- Cache tile **đã xem** tối thiểu 7 ngày (tôn trọng header `Cache-Control`/`Expires`/`ETag` của server; dùng conditional request `If-None-Match` / `If-Modified-Since` khi tile hết hạn).
- **Cấm:** nút "Tải bản đồ offline", tải trước cả vùng, tải nhiều mức zoom dự phòng, quét bbox rộng. **Không được dùng FMTC để download region từ `tile.openstreetmap.org`.**
- Nếu sau này cần offline thật: chuyển tile source sang nguồn cho phép (tự host tile server, hoặc nhà cung cấp thương mại cho phép offline, hoặc vector tile) rồi mới bật tính năng download region — và ghi rõ nguồn tile trong cài đặt.

**Cấu hình cache gợi ý:** dung lượng tối đa ~200–500 MB (đủ cho vài thành phố hay đi), chính sách xóa cũ nhất khi đầy (LRU), xóa cache trong Cài đặt (mục "Nâng cao" — Hình 14.12 đã có mục này).

### 3.3. Preload tile — chỉ trong giới hạn cho phép

- `flutter_map` mặc định đã tải tile ngoài viewport 1 chút (`keepBuffer`). Giữ mặc định, không tăng quá 1 vòng đệm.
- **Không preload cả thành phố, không preload nhiều mức zoom.** Muốn bản đồ mượt khi kéo: tăng `keepBuffer` lên 1–2 tile + dùng cache đĩa (mục 3.2) để lần sau mở lại không tải lại.
- Khi chuyển thành phố (chọn Hà Nội → Đà Nẵng): chỉ tải tile của viewport mới, không tải trước các thành phố khác.

### 3.4. Tìm kiếm — debounce + hủy request cũ + đúng policy Nominatim

**Debounce + hủy request:**
- Debounce **300–500 ms** sau khi người dùng dừng gõ mới gọi API; tối thiểu **2 ký tự** mới tìm; mỗi lần gõ mới thì hủy request cũ (Dio `CancelToken`).
- Kết quả tìm kiếm cache theo từ khóa trong phiên (map `query → kết quả`), TTL ~10 phút.
- Gợi ý hiển thị tối đa 8–10 kết quả, kèm loại (Nhà hàng / Điểm tham quan / Khách sạn...) và khoảng cách.

**Nominatim public — chỉ dùng cho tác vụ lẻ, đúng policy (đã kiểm chứng tại `operations.osmfoundation.org/policies/nominatim/`):**
- Tối đa **1 request/giây cho toàn bộ app** (cộng dồn mọi người dùng, không phải mỗi người 1 req/giây). Triển khai rate limiter tập trung ở backend proxy, không để client tự đếm.
- `User-Agent` riêng nêu tên app + cách liên hệ; **không dùng User-Agent mặc định của thư viện** (sẽ bị 403).
- Hiện attribution `© OpenStreetMap contributors`; dữ liệu theo giấy phép ODbL (share-alike).
- **Cấm:** client-side autocomplete (gõ là gợi ý trực tiếp từ Nominatim), bulk geocode, quét hệ thống (reverse geocode cả lưới tọa độ, liệt kê mã bưu điện), resell kết quả. Script chạy > 1 ngày hoặc chạy định kỳ: tối đa 4 req/phút.
- **Hệ quả:** autocomplete trong app **không được** gọi Nominatim. Autocomplete phải đi qua Goong (proxy backend) hoặc tìm trong seed OSM local. Nominatim chỉ dùng cho: reverse geocode 1 tọa độ khi check-in, geocode 1 địa chỉ người dùng nhập đầy đủ.

### 3.5. Chế độ tối / sáng cho bản đồ

- **Bỏ nút chuyển style "Tiêu chuẩn / Địa hình"** — audit mục 18: không có căn cứ trong ảnh thật hay đặc tả; app thật dùng style sáng.
- Vấn đề: tile raster OSM chỉ có style sáng. Các cách làm chế độ tối:
  1. **Khuyến nghị:** theme tối thì bản đồ dùng tile tối của CARTO (`dark_all` — `https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png`). **Phải kiểm chứng điều khoản sử dụng CARTO trước khi dùng** (ghi attribution CARTO + OSM). Nếu điều khoản không cho phép thì không dùng.
  2. Dự phòng: giữ bản đồ sáng cả khi theme tối (bản đồ là ảnh, không đổi theo theme) — giống nhiều app du lịch; ghi "Đã tự quyết".
  3. Không khuyến nghị: dùng `ColorFiltered` đảo màu tile OSM — làm xấu màu (nước thành đen, đường thành neon), sai màu pin.
- Khi có key Goong/Mapbox (giai đoạn 2): dùng style vector tối của Goong/Mapbox cho theme tối — đây là cách đúng nhất, nhưng chờ có key.

### 3.6. Giới hạn vùng xem + chỉ load pin trong khung hình

- `MapOptions`: `minZoom` 5 (xem cả nước), `maxZoom` 18 (xem từng quán), `initialZoom` 13–14 cho thành phố, 6 cho xem cả nước (Hình 13.4).
- Giới hạn pan trong bbox Việt Nam (vĩ độ ~8,5–23,5; kinh độ ~102–110) để người dùng không kéo ra biển vô tận; khi chọn thành phố thì giới hạn hẹp hơn theo bbox thành phố.
- **Chỉ load pin trong bbox đang xem:** mỗi lần camera dừng (debounce 300 ms sau khi kéo/zoom) thì gọi `/v1/api/places/map-tiles` với bbox + zoom; server chỉ trả pin trong vùng đó (tối đa ~200 pin/lần). Không load toàn bộ địa điểm cả nước về client.
- Tách `MarkerLayer` (pin) khỏi `TileLayer` để pin không render lại khi tile đang tải.

### 3.7. Vị trí hiện tại + quyền vị trí

- Dùng `flutter_map_location_marker` (cập nhật 30/06/2026) để hiện chấm xanh + vòng tròn độ chính xác + hướng (heading) khi có quyền.
- Flow đúng Hình 14.21: chưa bật vị trí thì hiện "Chưa bật vị trí. Bật trong Cài đặt để xem các địa điểm gần bạn." + nút mở cài đặt; không tự xin quyền liên tục, chỉ xin khi người dùng bấm "Vị trí hiện tại" hoặc mở check-in.
- Khi GPS yếu/không có tín hiệu: dùng vị trí cuối cùng đã lưu (cache) + ghi rõ "vị trí cách đây X phút"; không hiện vị trí giả.

---

## 4. Tối ưu địa điểm

### 4.1. Nguồn dữ liệu — hợp đồng với task places-data

**Nguồn chính: seed OSM từ task places-data.** Task này bàn giao file seed (JSON) cho các thành phố du lịch Việt Nam. Tài liệu này không tự kéo dữ liệu — nó định nghĩa **hợp đồng trường dữ liệu** mà bản đồ + chi tiết địa điểm cần, để task places-data điền cho khớp:

| Trường | Kiểu | Bắt buộc | Ghi chú |
|---|---|---|---|
| `id` | string | Có | ID ổn định, dùng làm `placeId` cho mọi API |
| `name` | string | Có | Tên hiển thị (VD "Hồ Hoàn Kiếm") |
| `originalName` | string | Nên có | "Tên gốc" — Hình 14.23 hiện dòng này riêng |
| `lat`, `lng` | double | Có | Tọa độ WGS84 |
| `category` | string | Có | Nhóm: Nhà hàng / Điểm tham quan / Tâm linh / Thiên nhiên / Mua sắm / Khách sạn / Giải trí / Cafe / Đồ uống (khớp chip lọc Hình 14.4 + 14.9) |
| `subType` | string | Nên có | Loại con (VD: Nhà hàng → "Bún chả"; dùng cho `/places/search/sub-type-counts`) |
| `rating` | double | Nên có | Thang 5 sao (VD 4.7) |
| `reviewCount` | int | Nên có | Số lượt đánh giá trong ngoặc (VD 12.641) |
| `address` | string | Có | Địa chỉ đầy đủ |
| `shortAddress` | string | Nên có | Địa chỉ ngắn hiện trên card (VD "Phường Lâm Viên – Đà Lạt") |
| `city` | string | Có | Thành phố (Hà Nội, Đà Nẵng, Huế...) — để lọc theo thành phố |
| `imageUrls` | string[] | Nên có | Ảnh gallery (URL, không nhúng base64) |
| `description` | string | Nên có | Mô tả (app thật hiện mô tả tiếng Anh — Hình 14.23) |
| `inItineraries` | int | Nên có | "Có trong N lịch trình" (VD 154) — nếu không có thì ẩn dòng này, không bịa số |
| `priceHint` | string? | Không | Gợi ý giá (VD "200 N đ") — chỉ điền khi có nguồn, không bịa |
| `tours` | object[] | Không | Tour & Hoạt động kèm giá VND (xem mục 4.2) — lấy từ partner/marketplace, không bịa |
| `osmType`, `osmId` | string/int | Nên có | Để đối chiếu lại với OSM khi cần cập nhật seed |

**Nguồn bổ sung:**
- **Goong Place Detail** (`/v1/api/goong/place-detail`): tên, địa chỉ, tọa độ, loại — dùng khi người dùng tìm địa điểm chưa có trong seed (địa điểm mới, hẻm nhỏ).
- **Đóng góp của người dùng** (`/place-edit-suggestions`, `/contributions`): địa điểm do người dùng thêm/sửa — phải qua kiểm duyệt trước khi hiện cho mọi người (tránh spam/sai vị trí).
- **Không bịa dữ liệu:** trường nào không có thì ẩn khỏi UI, không tự điền số (sao, số review, "Có trong N lịch trình", giá tour). Đây là lỗi audit đã gặp (số 500, "+10 sao", "trừ 10 credits").

### 4.2. Chi tiết địa điểm — checklist theo Hình 14.23–14.25 (Hồ Hoàn Kiếm)

Màn hình `place_detail_screen.dart` phải có đủ các thành phần sau (audit mục 12 — log agent không ghi rõ nên phải đối chiếu code):

**Phần 1 — đầu trang (Hình 14.23):**
- [ ] Dòng "Tên gốc: Hồ Hoàn Kiếm" (dùng `originalName`).
- [ ] Tên + địa chỉ (Hoan Kiem, Ha Noi, Vietnam).
- [ ] ★4.7 (12.641) — sao + số review trong ngoặc.
- [ ] Chip danh mục "Thiên nhiên" (màu theo danh mục).
- [ ] Link "Có trong 154 lịch trình >" — bấm vào mở danh sách các trip có địa điểm này.
- [ ] Thư viện ảnh (vuốt ngang) + nút "Xem chi tiết >".
- [ ] Mô tả (tiếng Anh trong ảnh thật) + nút "Xem thêm" (mở rộng/collapse).
- [ ] 2 mục thu gọn: "Bản đồ" (mở mini-map với pin) và "Bài viết" (bài đăng về địa điểm này).

**Phần 2 — tour + đánh giá (Hình 14.24):**
- [ ] Mục "Tour & Hoạt động": card tour có tên, giá VND, sao + số review (VD: Thang Long Water Puppet Show Ticket 119.802 VND ★4.5 (3.300); Hanoi Sightseeing Double-Decker Bus Ticket 135.600 VND ★4.3 (2.500)). Tour lấy từ partner/marketplace — không có thì ẩn cả mục.
- [ ] Nút "Check-in" **viền đứt** (dashed border) — mở luồng check-in tại địa điểm này.
- [ ] Bài đánh giá: avatar + tên + ngày giờ, 5 sao, dòng "Không gian ★5", nội dung, lưới ảnh đánh giá.
- [ ] Thống kê tim/bình luận của bài đánh giá (VD ♥5 / 0 bình luận).

**Phần 3 — lưu / thêm (Hình 14.25):**
- [ ] Bottom sheet "Lưu hoặc thêm": ô ghi chú "Vì sao bạn lưu nơi này? Món nên thử, ai giới thiệu...", 2 lựa chọn **"Thêm vào chuyến đi"** / **"Lưu lại"**.
- [ ] Nút + hồng góc dưới phải (mở bottom sheet trên).
- [ ] 3 nút trên cùng: chia sẻ, mở Google Maps (mở app Google Maps ngoài — ghi rõ là mở app ngoài, không phải bản đồ trong app), ⋮ (menu thêm: báo cáo, sao chép link...).

### 4.3. Ghim bạn bè trên bản đồ

- **Hình 13.4 (bản đồ bạn bè):** avatar tròn của bạn bè ghim theo vị trí (Việt Nam – Lào – Thái Lan – Campuchia), chip lọc Cafe / Beach / Hidden gem, tab For you / Saved / Friends / Events.
- **Hình 14.22 (check-in bước 2):** bản đồ Việt Nam với avatar bạn bè (MA xanh, LS xanh lá) + chip "Thêm góc khác".
- **Cách làm:**
  - Avatar bạn bè là layer riêng (gom cluster riêng, không gom chung với pin địa điểm). Bấm avatar → bottom sheet nhỏ: tên, check-in gần nhất (địa điểm + giờ), nút "Xem hồ sơ" / "Nhắn tin".
  - Chỉ hiện vị trí của bạn bè **đang bật chia sẻ vị trí**; có cài đặt tắt chia sẻ (trong Cài đặt → mục riêng tư). Không hiện vị trí người lạ.
  - Vị trí bạn bè cập nhật tối đa mỗi 5 phút (không realtime từng giây — tốn pin + tốn request); khi mở bản đồ mới refresh.
  - Endpoint liên quan (hợp đồng API): `/social-location` (vị trí bạn bè), `/users/top-active` (top tích cực tuần — đã có ở MVP).
  - **Quyền riêng tư:** vị trí bạn bè là dữ liệu nhạy cảm — chỉ bạn bè mới thấy, không lưu lịch sử vị trí quá 24h ở client, không gửi vị trí của mình lên server khi chưa bật chia sẻ.

### 4.4. Check-in theo vị trí (Hình 14.21–14.22)

- **Bước 1:** ảnh thu nhỏ bản đồ + ô tìm "Tìm quán, địa danh, địa chỉ..." + chip **"Vị trí hiện tại"** / **"Ghim bản đồ"** + mục "Gần đây" (trống khi chưa bật vị trí — hiện đúng thông báo như ảnh thật).
- **Bước 2:** thẻ "Chọn địa điểm" + bản đồ Việt Nam với avatar bạn bè + chip "Thêm góc khác" + ô caption "Nói gì đó về ảnh n..." + nút camera (hồng) / thư viện + nút "Tiếp tục →".
- **Ghim bản đồ:** khi chọn "Ghim bản đồ", cho kéo thả pin (`flutter_map_dragmarker`) để chỉnh vị trí chính xác; hiện bán kính chính xác của GPS (VD "±15 m").
- **Xác thực vị trí:** check-in được thưởng sao theo mức xác thực (ảnh chụp trong app + GPS xác thực = cao nhất; ảnh từ thư viện = thấp hơn), tối đa **50 sao/ngày** (đặc tả mục 4.6). **Không hiện "+10 sao"** (audit mục 7 — 10 sao là phí mở trip mới, không phải thưởng check-in). Không ghi con số thưởng cố định nào khi chưa có dữ liệu thật — hiện "thưởng sao theo mức xác thực" + số sao đã nhận hôm nay (VD "32/50 sao hôm nay").
- **Bán kính xác thực:** khoảng cách tối đa giữa GPS lúc check-in và tọa độ địa điểm để được tính là "xác thực" — con số này chưa có trong đặc tả (suy luận 100–200 m là hợp lý, nhưng **phải ghi "Đã tự quyết"** và chờ đối chiếu traffic thật).

### 4.5. Tìm kiếm địa điểm — luồng đúng

1. Người dùng gõ ≥ 2 ký tự → debounce 300 ms → gọi `/v1/api/goong/autocomplete?input=...` (proxy backend; key Goong ở server).
2. Chưa có key Goong → tìm trong seed OSM local qua `/v1/api/places/search?q=...` (tìm theo tên + thành phố đang chọn).
3. **Không gọi Nominatim cho autocomplete** (cấm theo policy — mục 3.4).
4. Kết quả gom theo nhóm (địa điểm / món ăn / trip / người dùng) + số lượng từng nhóm (`/places/search/sub-type-counts`, `/search` — hợp đồng API 2.35).
5. Bấm kết quả → mở chi tiết địa điểm (mục 4.2) hoặc di chuyển bản đồ tới pin đó.

### 4.6. Lộ trình theo ngày — vẽ đường trên bản đồ

- Endpoint `/v1/api/routes/day?tripId=...&day=...` trả thứ tự điểm dừng + polyline (hợp đồng API 2.36 — SUY LUẬN, chưa kiểm chứng).
- Vẽ `PolylineLayer` màu hồng `#FF3B6B`, nét liền, độ rộng 4; điểm dừng đánh số thứ tự (1 → 2 → 3) bằng marker tròn có số — khớp bước 1 Tạo lịch trình (Hình 14.15).
- Mỗi chặng hiện khoảng cách (VD 1,4 km — như timeline Hình 13.1) + thời gian di chuyển ước tính (chỉ hiện khi có dữ liệu Goong Distance Matrix; không có thì chỉ hiện khoảng cách đường chim bay + ghi chú).
- Chưa có key Goong: nối các điểm bằng đường thẳng + khoảng cách haversine, **ghi rõ trên UI là khoảng cách ước tính**, không giả vờ là đường đi thật.

---

## 5. Danh sách thay đổi cụ thể cho agent Antigravity

### 5.1. Bảng thay đổi (file nào, sửa gì, vì sao, ưu tiên, miễn phí hay cần key)

| # | File | Sửa gì | Vì sao / căn cứ | Ưu tiên | Chi phí |
|---|---|---|---|---|---|
| 1 | `pubspec.yaml` | Thêm `flutter_map_marker_cluster: ^8.2.2`, `flutter_map_cache: ^2.1.0`, `flutter_map_location_marker`, `flutter_map_dragmarker` | Gom pin, cache đĩa, vị trí hiện tại, ghim kéo thả — mục 3.1, 3.2, 3.7, 4.4 | P0 | Miễn phí |
| 2 | `pubspec.yaml` | **Không thêm** package tên `flutter_map_caching` — tên này không tồn tại | Tránh lỗi `flutter pub get` | P0 | — |
| 3 | `lib/core/config/map_config.dart` (mới) | Tạo file config: `tileUrlTemplate`, `userAgent`, `goongEnabled` (bool), `maxZoom/minZoom`, bbox VN, `cacheMaxSizeMB` | Tile URL phải đổi được không cần phát hành bản mới (Tile Policy mục 2.2); bật/tắt Goong theo key | P0 | Miễn phí |
| 4 | `lib/features/map/map_screen.dart` | Thêm `MarkerClusterLayerWidget` 2 layer riêng (pin địa điểm / avatar bạn bè); `disableClusteringAtZoom: 16` | Hình 13.4 + mục 3.1 — hết rối khi zoom xa | P0 | Miễn phí |
| 5 | `lib/features/map/map_screen.dart` | Gắn `userAgentPackageName: 'app.ondetour'` + attribution `© OpenStreetMap contributors` góc dưới phải; tile URL lấy từ `MapConfig` | Tile Policy bắt buộc — mục 2.2 | P0 | Miễn phí |
| 6 | `lib/features/map/map_screen.dart` | **Bỏ** nút chuyển style "Tiêu chuẩn / Địa hình" | Không có căn cứ (audit mục 18); app thật dùng style sáng | P0 | Miễn phí |
| 7 | `lib/features/map/map_screen.dart` | Gắn tile cache (`flutter_map_cache`) + TTL ≥ 7 ngày; **không** thêm nút "Tải bản đồ offline" | Cache là bắt buộc theo policy; offline với tile OSM là cấm — mục 3.2 | P0 | Miễn phí |
| 8 | `lib/features/map/map_screen.dart` | Chỉ load pin trong bbox đang xem qua `/places/map-tiles` (debounce 300 ms sau khi camera dừng); tối đa ~200 pin/lần | Đỡ tải + đỡ render — mục 3.6 | P0 | Miễn phí |
| 9 | `lib/features/map/map_screen.dart` | Ô tìm kiếm: debounce 300–500 ms, tối thiểu 2 ký tự, hủy request cũ (Dio CancelToken); gọi Goong autocomplete qua proxy, fallback `/places/search` | Mục 3.4 + 4.5 — không gọi Nominatim autocomplete | P0 | Miễn phí (chưa key); Goong khi có key |
| 10 | `lib/features/map/map_screen.dart` | Giới hạn pan trong bbox VN + `minZoom: 5`, `maxZoom: 18`; theme tối thì đổi tile layer (CARTO dark — kiểm chứng điều khoản trước; nếu không được thì giữ bản đồ sáng) | Mục 3.5 + 3.6 | P1 | Miễn phí (CARTO cần kiểm chứng) |
| 11 | `lib/features/places/place_detail_screen.dart` | Bổ sung đủ checklist mục 4.2: "Tên gốc", "Có trong N lịch trình >", Tour & Hoạt động kèm giá VND, nút "Check-in" viền đứt, bottom sheet "Lưu hoặc thêm" (2 lựa chọn), 3 nút trên cùng | Hình 14.23–14.25; audit mục 12 | P0 | Miễn phí |
| 12 | `lib/features/checkin/checkin_screen.dart` | Thêm ghim kéo thả (`flutter_map_dragmarker`) cho "Ghim bản đồ"; hiện bán kính chính xác GPS; **bỏ "+10 sao"**; hiện "X/50 sao hôm nay" | Hình 14.21–14.22; audit mục 7; mục 4.4 | P0 | Miễn phí |
| 13 | `lib/features/map/friend_map_layer.dart` (mới) | Layer avatar bạn bè riêng: bấm avatar → bottom sheet (tên, check-in gần nhất); chỉ hiện bạn đang bật chia sẻ vị trí; refresh tối đa 5 phút/lần | Hình 13.4 + 14.22; mục 4.3 | P1 | Miễn phí |
| 14 | `lib/features/trip/trip_detail_screen.dart` | Vẽ lộ trình ngày: `PolylineLayer` hồng + marker đánh số 1→2→3 + khoảng cách từng chặng (lấy từ `/routes/day`; chưa có thì đường thẳng + haversine + ghi "ước tính") | Hình 13.1 + mục 4.6 | P1 | Miễn phí (chưa key); Goong khi có key |
| 15 | `backend/app/routers/goong.py` (mới) | Proxy Goong: `GET /v1/api/goong/autocomplete`, `/geocode`, `/place-detail`, `/direction`, `/distance-matrix` — key Goong đọc từ biến môi trường server, rate limit 5 req/giây + cache kết quả | Hợp đồng API 2.33; key không được vào app — mục 2.3 | P1 | Cần key Goong (người dùng tự tạo) |
| 16 | `backend/app/routers/places.py` | Thêm `GET /v1/api/places/map-tiles?bbox=...&zoom=...` (trả pin gọn trong vùng) + `GET /v1/api/places/search` dùng seed OSM (đã có 1/6) | Hợp đồng API 2.4; mục 3.6 | P1 | Miễn phí |
| 17 | `lib/core/network/dio_client.dart` | Thêm `User-Agent: OnDetour/1.0` cho mọi request tới OSM/Nominatim (không dùng UA mặc định); rate limiter Nominatim 1 req/giây ở backend proxy | Policy Nominatim + Tile Policy — mục 2.2, 3.4 | P0 | Miễn phí |
| 18 | `lib/features/map/map_screen.dart` | Vị trí hiện tại: `flutter_map_location_marker` (chấm xanh + vòng chính xác); chưa có quyền thì hiện đúng thông báo như Hình 14.21 + nút mở cài đặt | Mục 3.7 | P1 | Miễn phí |

### 5.2. Thứ tự làm

- **P0 (làm ngay, toàn miễn phí):** #1–#9, #11, #12, #17 — gom pin, attribution + User-Agent, bỏ style "Địa hình", cache đúng luật, load pin theo bbox, debounce tìm kiếm, đủ checklist chi tiết địa điểm, sửa check-in.
- **P1 (sau P0):** #10, #13, #14, #16, #18 — tile tối, avatar bạn bè, vẽ lộ trình, endpoint map-tiles, vị trí hiện tại.
- **P2 (khi người dùng đã tạo key Goong):** #15 — proxy Goong + bật autocomplete/chỉ đường Goong; app phải chạy tốt cả khi chưa có key (fallback OSM).

### 5.3. Code Dart mẫu (đưa vào tài liệu để agent copy — kiểm tra lại tên API theo version package trước khi build)

**a) Map config — tile URL đổi được, User-Agent riêng:**

```dart
// lib/core/config/map_config.dart
class MapConfig {
  // Tile OSM chính thức — đổi được qua --dart-define, không hard-code sâu trong UI.
  static const tileUrlTemplate = String.fromEnvironment(
    'TILE_URL_TEMPLATE',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );
  // BẮT BUỘC theo Tile Usage Policy: User-Agent nêu tên app. Không dùng mặc định.
  static const userAgent = 'OnDetour/1.0 (contact: dev@ondetour.example)';
  static const attribution = '© OpenStreetMap contributors';
  static const minZoom = 5.0;
  static const maxZoom = 18.0;
  // Bbox Việt Nam (lat/lng) — giới hạn pan.
  static const vnSouthWest = LatLng(8.5, 102.0);
  static const vnNorthEast = LatLng(23.5, 110.0);
  // Goong: true chỉ khi server đã có key (do backend báo qua /public/configs).
  static bool goongEnabled = false;
}
```

**b) Gom marker — 2 layer riêng (pin địa điểm / avatar bạn bè):**

```dart
// Trong map_screen.dart — FlutterMap(children: [...])
MarkerClusterLayerWidget(
  options: MarkerClusterLayerOptions(
    maxClusterRadius: 50,
    disableClusteringAtZoom: 16,
    size: const Size(48, 48),
    markers: placeMarkers, // List<Marker>: pin hồng, mỗi pin có key = placeId
    builder: (context, markers) => Container(
      decoration: const BoxDecoration(
        color: Color(0xFFFF3B6B), // accent hồng của app
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        markers.length.toString(),
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
      ),
    ),
  ),
),
MarkerClusterLayerWidget(
  options: MarkerClusterLayerOptions(
    maxClusterRadius: 60,
    disableClusteringAtZoom: 17,
    size: const Size(44, 44),
    markers: friendMarkers, // avatar tròn bạn bè — layer riêng, không gom chung pin
    builder: (context, markers) => CircleAvatar(
      backgroundColor: const Color(0xFF10A3FE),
      child: Text('+${markers.length}',
          style: const TextStyle(color: Colors.white)),
    ),
  ),
),
```

**c) Cache tile đúng luật (dùng `flutter_map_cache` — nhẹ, đủ cho giai đoạn 1):**

```dart
// Trong map_screen.dart — TileLayer dùng tileProvider có cache đĩa.
// LƯU Ý: cache này chỉ lưu tile ĐÃ XEM (TTL >= 7 ngày theo Tile Policy).
// KHÔNG dùng để tải trước cả vùng / tải offline — tile OSM cấm việc đó (mục 3.2).
TileLayer(
  urlTemplate: MapConfig.tileUrlTemplate,
  userAgentPackageName: 'app.ondetour',
  tileProvider: CachedTileProvider(), // flutter_map_cache
  maxZoom: MapConfig.maxZoom,
  keepBuffer: 1, // chỉ đệm 1 vòng tile ngoài viewport — không preload cả vùng
),
```

**d) Tìm kiếm debounce + hủy request cũ (không gọi Nominatim autocomplete):**

```dart
// Trong map search controller — debounce 400ms, hủy request cũ.
Timer? _debounce;
CancelToken? _cancelToken;

void onSearchChanged(String query) {
  _debounce?.cancel();
  _cancelToken?.cancel('new query');
  if (query.trim().length < 2) {
    clearSuggestions();
    return;
  }
  _debounce = Timer(const Duration(milliseconds: 400), () async {
    _cancelToken = CancelToken();
    try {
      // Ưu tiên Goong qua proxy backend (key ở server). Chưa có key thì
      // backend tự fallback sang /places/search trên seed OSM.
      final res = await dio.get(
        '/v1/api/goong/autocomplete',
        queryParameters: {'input': query},
        cancelToken: _cancelToken,
      );
      showSuggestions(res.data as List);
    } on DioException catch (e) {
      if (e.type != DioExceptionType.cancel) rethrow;
    }
  });
}
```

**e) Vẽ lộ trình ngày — polyline hồng + điểm dừng đánh số:**

```dart
// Trong trip_detail_screen.dart — tab Lịch trình, chế độ xem bản đồ.
// Polyline lấy từ /v1/api/routes/day (SUY LUẬN — chưa kiểm chứng).
// Chưa có polyline thật: nối thẳng các điểm + khoảng cách haversine,
// và ghi rõ trên UI là "khoảng cách ước tính".
PolylineLayer(
  polylines: [
    Polyline(
      points: dayStops.map((s) => LatLng(s.lat, s.lng)).toList(),
      color: const Color(0xFFFF3B6B),
      strokeWidth: 4,
    ),
  ],
),
MarkerLayer(
  markers: [
    for (var i = 0; i < dayStops.length; i++)
      Marker(
        point: LatLng(dayStops[i].lat, dayStops[i].lng),
        width: 32, height: 32,
        child: Container(
          decoration: const BoxDecoration(
            color: Color(0xFFFF3B6B), shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Text('${i + 1}',
              style: const TextStyle(color: Colors.white,
                  fontWeight: FontWeight.bold)),
        ),
      ),
  ],
),
```

**f) Proxy Goong ở backend (key chỉ ở server — mẫu FastAPI):**

```python
# backend/app/routers/goong.py (mẫu — agent viết lại cho khớp cấu trúc backend MVP)
import os
import httpx
from fastapi import APIRouter, Query, HTTPException

router = APIRouter(prefix="/v1/api/goong", tags=["goong"])
GOONG_API_KEY = os.environ["GOONG_API_KEY"]  # KHÔNG hard-code key trong code
GOONG_RSAPI = "https://rsapi.goong.io"

@router.get("/autocomplete")
async def goong_autocomplete(input: str = Query(..., min_length=2)):
    # Rate limit 5 req/giây + cache theo từ khóa (triển khai ở middleware).
    # App Flutter KHÔNG BAO GIỜ gọi rsapi.goong.io trực tiếp.
    async with httpx.AsyncClient(timeout=5.0) as client:
        r = await client.get(
            f"{GOONG_RSAPI}/Place/AutoComplete",
            params={"api_key": GOONG_API_KEY, "input": input},
        )
    if r.status_code == 429:
        raise HTTPException(429, "Goong hết hạn mức (1.000 req/ngày) — thử lại sau")
    return r.json()
```

---

## 6. Checklist nghiệm thu (đối chiếu ảnh thật)

- [ ] Mở Home (Hình 14.9): bản đồ Hà Nội hiện pin, attribution OSM ở góc dưới phải, chip Đề xuất / Bạn bè / Sự kiện, bottom sheet "Khuya rồi, ăn gì đây?".
- [ ] Zoom ra xem cả nước: pin gom thành cụm có số lượng, bấm cụm thì tách ra; avatar bạn bè gom riêng.
- [ ] Tắt mạng, mở lại app, mở bản đồ đã xem trước đó: tile hiện từ cache (không trắng xóa).
- [ ] Gõ "hồ gươm" vào ô tìm kiếm: gợi ý hiện sau ~400 ms, tối đa 8–10 kết quả, không spam request (kiểm tra log: 1 request cho 1 lần gõ).
- [ ] Mở chi tiết Hồ Hoàn Kiếm: đủ checklist mục 4.2 (Tên gốc, "Có trong 154 lịch trình", Tour & Hoạt động kèm giá, nút Check-in viền đứt, bottom sheet "Lưu hoặc thêm").
- [ ] Check-in: bấm "Ghim bản đồ" thì kéo được pin; không còn dòng "+10 sao"; hiện "X/50 sao hôm nay".
- [ ] Bật theme tối: bản đồ chuyển tile tối (hoặc giữ sáng theo quyết định đã ghi), không còn nút "Địa hình".
- [ ] Mở bản đồ bạn bè (Hình 13.4): avatar bạn bè hiện đúng vị trí, bấm avatar xem được check-in gần nhất.
- [ ] `flutter analyze` sạch; không có key nào trong code (`grep` GOONG_API_KEY / MAPBOX_ACCESS_TOKEN trong `lib/` = 0 kết quả).

---

## 7. Nguồn kiểm chứng (truy cập ngày 05/12/2026)

- Goong API key + giới hạn mặc định: https://docs.goong.io/rest/api-key/ — 2 loại key; REST 1.000 req/ngày, 5 req/giây; Map tiles ~1.000 loads/tháng; vượt thì HTTP 429.
- Goong pricing: https://goong.io/pricing-plans/ — $100 credit khi đăng ký; Map Loads $3,00 / Directions $2,50 / Autocomplete $1,40 / PlaceDetail $7,00 / Reverse Geocoding $1,50 / Distance Matrix $2,50 / Forward Geocoding $3,50 (USD/1.000 req, bậc dưới 100.000 req/tháng); gói trả trước Lite/Basic/Pro/Business.
- Goong map trong Flutter (dùng Mapbox + Goong style, không có SDK Flutter chính thức): https://dev.to/tranthanhvu/using-goong-maps-in-a-flutter-project-1gnh
- Goong style URL: https://tiles.goong.io/assets/goong_map_web.json (theo docs.goong.io).
- Nominatim Usage Policy: https://operations.osmfoundation.org/policies/nominatim/ — tối đa 1 req/giây cho toàn app; User-Agent riêng; attribution; ODbL; cấm client-side autocomplete và bulk; script > 1 ngày: 4 req/phút.
- OSM Tile Usage Policy (đọc toàn văn): https://operations.osmfoundation.org/policies/tiles/ — URL `https://tile.openstreetmap.org/{z}/{x}/{y}.png`; attribution; User-Agent riêng; cache ≥ 7 ngày; **cấm bulk download và cấm tính năng offline**; không SLA, có thể bị chặn không báo trước.
- Mapbox pricing: https://www.mapbox.com/pricing — miễn phí 50.000 web loads/tháng, 25.000 mobile MAU/tháng, 100.000 temporary geocoding + 100.000 Directions/tháng; cần thẻ tín dụng để kích hoạt free tier.
- Google Maps vs Goong (giá Places, vấn đề Hoàng Sa/Trường Sa): bảng so sánh trên https://goong.io/pricing-plans/ và bài dev.to ở trên.
- `flutter_map_marker_cluster` ^8.2.2 (tương thích `flutter_map` ^8.0.0): https://pub.dev/packages/flutter_map_marker_cluster
- `flutter_map_tile_caching` (FMTC) và `flutter_map_cache` ^2.1.0: https://pub.dev/packages/flutter_map_tile_caching , https://pub.dev/packages/flutter_map_cache
- So sánh `google_maps_flutter` vs `flutter_map` 2026 (version, giá): https://fluttergo.ai/blog/flutter-maps-2026/
- Đặc tả + audit + hợp đồng API (file local): `VietDetour-Rebuild-Spec.docx` mục 13–14; `antigravity-audit.md`; `api-contract-draft.md` (nhóm 2.4, 2.33, 2.35, 2.36, 2.39).

---

## 8. Những gì KHÔNG làm trong đặc tả này (ghi rõ để khỏi hiểu lầm)

- Không tự kéo dữ liệu OSM — dữ liệu địa điểm do task places-data bàn giao theo hợp đồng mục 4.1.
- Không khẳng định URL raster tile của Goong — Goong map là vector style qua Goong JS/Mapbox, không tìm thấy URL raster `{z}/{x}/{y}` chính thức trong docs; nếu agent muốn dùng Goong tile qua `flutter_map` thì phải tự kiểm chứng trong docs Goong trước.
- Không khẳng định giá Goong sau khi hết $100 credit là giá cuối cùng — giá có thể đổi; kiểm chứng lại tại goong.io/pricing-plans/ trước khi nạp tiền.
- Không bịa bán kính xác thực check-in, không bịa số sao thưởng từng mức — chờ traffic thật (xem `huong-dan-bat-traffic-api.md`).
- Không đưa key thật nào vào tài liệu này. Key Goong/Mapbox do người dùng tự tạo; key của app gốc trong APK tuyệt đối không dùng lại.
