# Dữ liệu địa điểm thật — seed cho backend OnDetour/GoRoute

## ⚠️ TRẠNG THÁI: CHƯA KÉO ĐƯỢC DỮ LIỆU — đang chờ phê duyệt gọi mạng

Ngày 05/12/2026, lệnh gọi thử tới Overpass API (`overpass-api.de`) cần phê duyệt
nhưng đã hết thời gian chờ nên **không chạy được**. Vì vậy thư mục này hiện
**chưa có file dữ liệu nào** (0 địa điểm ở cả 7 thành phố).

Mọi thứ đã chuẩn bị sẵn, chỉ cần được phê duyệt là chạy ngay:
- `fetch_places.py` — script kéo + làm sạch dữ liệu (xem hướng dẫn chạy bên dưới).
- `places-data-apis.md` (thư mục cha) — nghiên cứu đầy đủ 6 API.

**Để hoàn thành phần này, cần phê duyệt cho lệnh:** chạy `python3 fetch_places.py`
trong `~/workspace/vietdetour/places-data/` (script chỉ gọi POST tới
`https://overpass-api.de/api/interpreter` và mirror dự phòng
`https://overpass.private.coffee/api/interpreter`, tổng ~49 query nhỏ,
miễn phí, không key, không gửi dữ liệu cá nhân nào).

---

## Cách chạy (khi đã được phê duyệt)

```bash
cd ~/workspace/vietdetour/places-data
python3 fetch_places.py
```

Thời gian ước tính: ~10–20 phút (mỗi query nghỉ 2 giây theo fair use;
429/504 thì tự chờ 30 giây và thử lại tối đa 3 lần, rồi đổi sang mirror).

## File sẽ tạo ra

| File | Nội dung |
|---|---|
| `raw/<thành phố>.json` | JSON thô trả về từ Overpass (đầy đủ tags OSM) |
| `<thành phố>.json` | Seed JSON đã làm sạch, khớp schema Place trong `api-contract-draft.md` mục 2.4 |
| `summary.json` | Tổng số địa điểm mỗi thành phố + chia theo danh mục |

7 thành phố: Hà Nội (Phố cổ), Huế, Đà Nẵng, Hội An, Đà Lạt, Sài Gòn (Quận 1), Hạ Long.

## Schema seed JSON (khớp `Place` trong api-contract-draft.md)

Mỗi địa điểm giữ các trường: `id` (dạng `osm:node/123...`), `name` (tên tiếng Việt
ưu tiên), `originalName` (tên tiếng Anh nếu khác), `address`, `city`, `category`
(chip app: Nhà hàng / Cafe / Điểm tham quan / Khách sạn / Tâm linh / Giải trí),
`subType` (tag OSM gốc), `lat`, `lon`, `phone`, `website`, `openingHours`,
`cuisine`/`specialties` (món ăn, tách từ tag `cuisine`), `source: "OpenStreetMap"`,
`osmId`, `osmType`, `fetchedAt`.

## Trường THIẾU — và lấy ở đâu sau này (KHÔNG bịa số liệu)

Dữ liệu OSM **không có** các trường sau. Trong seed JSON chúng được để là
`null` / `[]` một cách trung thực, tuyệt đối không bịa:

| Trường thiếu | Vì sao thiếu | Lấy từ đâu sau này |
|---|---|---|
| `rating` (sao trung bình) | OSM không có đánh giá | Người dùng đánh giá trong app (endpoint `/reviews`); hoặc Google Places API cho top địa điểm hot (trả phí, xem `places-data-apis.md` mục 7) |
| `reviewCount` | OSM không có review | Đếm từ bảng review trong DB khi người dùng viết đánh giá |
| `photos[]` | OSM không có ảnh | Người dùng đăng ảnh khi check-in; hoặc OpenTripMap/Wikimedia Commons cho điểm tham quan nổi tiếng |
| `description` | OSM không có mô tả dài | OpenTripMap (mô tả Wikipedia) hoặc Wikidata cho điểm nổi tiếng; hoặc đội ngũ/đối tác viết mô tả |
| `inTripCount` ("Có trong N lịch trình") | Đây là số liệu nội bộ của app | Đếm từ DB (số trip chứa địa điểm này) khi app chạy thật |
| `address` (một số mục) | Nhiều node OSM ở VN chưa gắn tag địa chỉ | Bổ sung bằng Goong Place Detail / Nominatim, hoặc người dùng đóng góp (endpoint `/contributions`) |

Ngoài ra: địa chỉ OSM ở Việt Nam nhiều nơi chưa đầy đủ (thiếu số nhà/tên đường);
tên một số quán chỉ có tiếng Anh hoặc viết không dấu — giữ nguyên như dữ liệu gốc,
không tự sửa tên.

## Giấy phép

Dữ liệu OpenStreetMap theo giấy phép **ODbL 1.0**. App phải ghi nguồn
"© OpenStreetMap contributors" (màn hình bản đồ / About) khi dùng dữ liệu này.
