# API dữ liệu quán ăn + địa điểm cho app du lịch Việt Nam (OnDetour/GoRoute)

Ngày nghiên cứu: 05/12/2026. Mục đích: chọn nguồn dữ liệu địa điểm (quán ăn, cafe, điểm tham quan, khách sạn) để seed backend + gọi runtime. Chỉ dùng nguồn miễn phí hoặc free tier cho giai đoạn đầu; Google Places ghi rõ là TRẢ PHÍ.

---

## 1. Bảng tổng kết

| API | Dữ liệu có | Phủ sóng VN | Giá | Cần key/tài khoản? | Dùng cho |
|---|---|---|---|---|---|
| **OpenStreetMap Overpass** | Tên, loại, tọa độ, địa chỉ, SĐT, website, giờ mở cửa, món ăn (cuisine) | Tốt ở thành phố lớn + khu du lịch, thưa ở nông thôn | **Miễn phí, không key** | Không | **Seed data nền (đã chọn)** |
| **OpenTripMap** | Điểm tham quan, loại, tọa độ, mô tả ngắn (Wikipedia), độ nổi tiếng 1–3, link Wikimedia | Tốt cho điểm tham quan, yếu cho quán ăn | **Miễn phí** (key miễn phí, ~1.000 req/ngày) | Có (key miễn phí, không cần thẻ) | Bổ sung mô tả + ảnh cho điểm tham quan |
| **Wikidata / Wikipedia** | Địa điểm nổi tiếng, tọa độ, mô tả, ảnh (Wikimedia Commons) | Chỉ địa điểm nổi tiếng | **Miễn phí, không key** | Không | Bổ sung mô tả + ảnh cho điểm nổi tiếng |
| **GeoNames** | Tên địa danh, đơn vị hành chính, độ cao, múi giờ, bài Wikipedia gần đó | Toàn cầu, đầy đủ tên tỉnh/thành VN | **Miễn phí** (tài khoản miễn phí, 10.000 credits/ngày, 1.000/giờ) | Có (username miễn phí) | Dữ liệu tỉnh/thành, KHÔNG phải quán ăn |
| **Goong Places** | Địa chỉ VN (quận/phường/tỉnh), autocomplete, chi tiết địa điểm, geocoding | **Tốt nhất cho VN** (làm riêng cho VN) | **Free credit ~71.000 calls**, sau đó trả phí từ $1,00–$1,40/1.000 req | Có (API key, đăng ký miễn phí) | Tìm kiếm/gợi ý địa chỉ VN lúc runtime |
| **Google Places API (New)** | Tên, loại, tọa độ, địa chỉ, SĐT, website, giờ mở cửa, **rating, số lượt đánh giá, tối đa 5 review, ảnh** | Tốt nhất, đầy đủ nhất | **TRẢ PHÍ** (xem mục 6) | Có (key + tài khoản billing, bắt buộc có thẻ) | Chỉ dùng khi có ngân sách, để lấy rating/ảnh/review |

---

## 2. OpenStreetMap Overpass API — nguồn seed chính (MIỄN PHÍ, KHÔNG KEY)

- **Endpoint:** `https://overpass-api.de/api/interpreter` (POST, query viết bằng Overpass QL). Mirror dự phòng: `https://overpass.private.coffee/api/interpreter`.
- **Dữ liệu có:** tên (`name`, `name:vi`, `name:en`), loại (`amenity=restaurant/cafe/fast_food/bar`, `tourism=attraction/museum/viewpoint/hotel/guest_house`, `amenity=place_of_worship`), tọa độ, địa chỉ (`addr:street`, `addr:housenumber`, `addr:full`), điện thoại (`phone`), website (`website`), giờ mở cửa (`opening_hours`), món ăn (`cuisine`, ví dụ `vietnamese;noodle`).
- **Dữ liệu KHÔNG có:** đánh giá sao, số lượt review, nội dung review, ảnh, giá tiền, mô tả dài. **Không được bịa các trường này.**
- **Phủ sóng Việt Nam:** tốt ở Hà Nội, TP.HCM, Đà Nẵng, Huế, Hội An, Đà Lạt, Hạ Long (khu du lịch + trung tâm được map kỹ); thưa và thiếu địa chỉ ở vùng nông thôn, thị trấn nhỏ.
- **Giá / giới hạn:** miễn phí hoàn toàn, không cần key hay tài khoản. Chính sách fair use của máy chủ công cộng: dưới ~10.000 query và 1 GB/ngày cho việc dùng một lần; dùng thường xuyên thì giữ ở mức 1/100 con số đó; tối đa ~2 query đồng thời, nên nghỉ ≥1 giây giữa các query, 429 thì chờ 30 giây. **Không dùng cho production trực tiếp** (máy chủ cộng đồng hay quá tải) — chỉ dùng để kéo seed một lần rồi lưu vào DB của mình.
- **Giấy phép:** dữ liệu ODbL 1.0 — được dùng, kể cả thương mại, nhưng **bắt buộc ghi nguồn "© OpenStreetMap contributors"** trong app (màn hình bản đồ / About).
- **Lưu ý kỹ thuật (quan trọng):** từ tháng 4/2026, overpass-api.de trả **406 Not Acceptable** cho request dùng User-Agent mặc định của curl/Python. Phải gửi header `User-Agent` ghi tên app (ví dụ `VietDetour/1.0`) và gửi query trong POST body. Script kéo dữ liệu đã xử lý việc này (xem `places-data/fetch_places.py`).
- **Kết luận:** dùng ngay, miễn phí, làm lớp dữ liệu nền cho seed.

## 3. OpenTripMap — bổ sung điểm tham quan (MIỄN PHÍ, CẦN KEY MIỄN PHÍ)

- **Endpoint:** `https://api.opentripmap.com/0.1/en/places/radius`, `/bbox`, `/xid/{id}`. Tài liệu: `https://dev.opentripmap.org`.
- **Dữ liệu có:** điểm tham quan (kinds: `interesting_places`, `museums`, `natural`, `historic`, `foods`...), tên, tọa độ, độ nổi tiếng `rate` 1–3 (và `h` = di sản văn hóa), mô tả ngắn lấy từ Wikipedia, link ảnh Wikimedia Commons (khi có), địa chỉ (thường sơ sài).
- **Dữ liệu KHÔNG có:** review người dùng, giờ mở cửa đầy đủ, SĐT, giá vé. Quán ăn có trong dữ liệu nhưng ít và không chi tiết bằng OSM.
- **Phủ sóng Việt Nam:** khá cho điểm tham quan nổi tiếng (phố cổ Hội An, Hoàng thành Huế, vịnh Hạ Long...); quán ăn/cafe địa phương gần như không có.
- **Giá / giới hạn:** key miễn phí (đăng ký, không cần thẻ), **~1.000 request/ngày** ở free tier. Gói trả phí: Starter $19/tháng, Pro $99/tháng (theo trang tổng hợp giá — cần kiểm tra lại trên trang chủ trước khi trả tiền).
- **Giấy phép:** dữ liệu gốc OSM (ODbL) + Wikipedia/Wikidata (CC BY-SA / CC0); dự án tự nhận là "experimental" — không nên làm nguồn duy nhất cho production.
- **Kết luận:** dùng miễn phí ngay để **bổ sung mô tả + ảnh + độ nổi tiếng** cho các điểm tham quan đã có từ OSM. Không dùng làm nguồn quán ăn.

## 4. Wikidata / Wikipedia — bổ sung mô tả + ảnh điểm nổi tiếng (MIỄN PHÍ, KHÔNG KEY)

- **Endpoint:** Wikidata SPARQL `https://query.wikidata.org/sparql`, Wikipedia REST `https://vi.wikipedia.org/api/rest_v1/`, Wikimedia Commons `https://commons.wikimedia.org/w/api.php`.
- **Dữ liệu có:** địa điểm nổi tiếng có bài viết (ví dụ Hồ Gươm, Chùa Thiên Mụ, Phố cổ Hội An): tọa độ, mô tả ngắn (tiếng Việt + tiếng Anh), ảnh đại diện từ Wikimedia Commons, link bài viết.
- **Dữ liệu KHÔNG có:** quán ăn/cafe thông thường, rating, review, giờ mở cửa, SĐT, giá.
- **Phủ sóng Việt Nam:** chỉ các địa danh nổi tiếng có bài Wikipedia; quán ăn địa phương gần như không có bài.
- **Giá / giới hạn:** miễn phí hoàn toàn, không cần key. Wikidata Query Service có giới hạn fair use (timeout 60 giây/query, nên chạy ít query, cache kết quả). Giấy phép: Wikidata CC0, nội dung Wikipedia CC BY-SA, ảnh Commons theo giấy phép từng ảnh (ghi nguồn khi dùng).
- **Kết luận:** dùng miễn phí để **lấy mô tả + ảnh** cho ~20–50 địa danh nổi tiếng nhất (làm tay hoặc script riêng sau). Không phải nguồn seed hàng loạt.

## 5. GeoNames — chỉ cho dữ liệu tỉnh/thành, KHÔNG phải quán ăn (MIỄN PHÍ, CẦN TÀI KHOẢN)

- **Endpoint:** `http://api.geonames.org/` (ví dụ `searchJSON`, `findNearbyWikipediaJSON`, `childrenJSON`). Tài liệu: `https://www.geonames.org/export/web-services.html`.
- **Dữ liệu có:** 11+ triệu tên địa danh toàn cầu: tỉnh/thành, quận/huyện, phường/xã, núi, sông, hồ — kèm tọa độ, mã hành chính, độ cao, múi giờ, dân số (thành phố lớn). Có endpoint bài Wikipedia gần một tọa độ.
- **Dữ liệu KHÔNG có:** quán ăn, cafe, khách sạn, giờ mở cửa, SĐT, review, ảnh. **Không dùng được để seed quán ăn/địa điểm du lịch.**
- **Phủ sóng Việt Nam:** đầy đủ tên tỉnh/thành/quận/huyện/xã.
- **Giá / giới hạn:** tài khoản miễn phí (đăng ký rồi **bật "Enable Free Web Services"** trong trang tài khoản mới gọi được). Giới hạn free hiện tại theo trang chủ: **10.000 credits/ngày, 1.000 credits/giờ** (một số tài liệu cũ ghi 20.000–30.000/ngày — lấy con số 10.000/1.000 làm chuẩn an toàn). Hầu hết service tốn 1 credit/call, một số tốn 2–4. Gói premium ~€840/năm. Giấy phép CC BY 4.0 (ghi nguồn GeoNames).
- **Kết luận:** không dùng để seed quán ăn. Chỉ dùng nếu sau này cần danh sách tỉnh/thành/quận chuẩn để làm bộ lọc, hoặc lấy bài Wikipedia gần một tọa độ.

## 6. Goong Places API — tìm kiếm địa chỉ Việt Nam lúc runtime (FREE CREDIT, CẦN KEY)

- **Endpoint:** `https://rsapi.goong.io/Place/AutoComplete`, `/Place/Detail`, `/Place/Search`, `/Geocode`, `/Direction`, `/DistanceMatrix`. Tài liệu + bảng giá: `https://goong.io` (trang `pricing-plans`).
- **Dữ liệu có:** gợi ý địa chỉ khi gõ (autocomplete), chi tiết địa điểm (tên, địa chỉ đầy đủ tới phường/xã/quận/tỉnh, tọa độ, place_id), geocoding/reverse-geocoding, chỉ đường, ma trận khoảng cách. Dữ liệu làm riêng cho Việt Nam nên địa chỉ VN chính xác hơn Google/OSM ở nhiều khu vực.
- **Dữ liệu KHÔNG có:** rating, review, ảnh, giờ mở cửa (không phải thế mạnh).
- **Phủ sóng Việt Nam:** tốt nhất trong các API cho địa chỉ VN.
- **Giá / giới hạn (theo bảng giá Goong + trang tổng hợp, kiểm tra 05/12/2026):** có **free credit $0/tháng** (trang tổng hợp ước tính ~71.000 calls miễn phí); sau đó trả theo lượt dùng: Autocomplete $1,40/1.000 req (<100.000 req/tháng), PlaceDetail $7,00/1.000, SingleSearch + PlaceDetail $7,00/1.000, Map Loads $3,00/1.000, Directions $2,50/1.000. Có gói trả trước: Lite <2.000.000 VNĐ (30.000 req/tháng), Basic 100.000 req/tháng. Cần đăng ký tài khoản Goong để lấy API key (miễn phí). Key để ở **server** (backend proxy), không nhúng vào app.
- **Giấy phép / điều khoản:** theo điều khoản Goong (đọc kỹ trước khi dùng production); dữ liệu địa điểm Goong không được phép lưu trữ lâu dài để xây DB riêng (dùng realtime).
- **Kết luận:** **đăng ký key miễn phí ngay** để dùng cho tìm kiếm/gợi ý địa chỉ VN lúc runtime (đúng như hợp đồng API đã thiết kế proxy `/v1/api/goong/*`). Không dùng để seed hàng loạt.

## 7. Google Places API (New) — ĐẮT, chỉ dùng khi có ngân sách (TRẢ PHÍ)

- **Endpoint:** Places API (New) trên Google Maps Platform. Cần tài khoản Google Cloud + **bắt buộc bật billing (thẻ thanh toán)** mới gọi được, kể cả trong hạn mức miễn phí.
- **Dữ liệu có (đầy đủ nhất):** tên, loại, tọa độ, địa chỉ, SĐT, website, giờ mở cửa, **rating, số lượt đánh giá, tối đa 5 review, ảnh, mức giá**. Đây là nguồn duy nhất trong danh sách có đủ rating + review + ảnh.
- **Phủ sóng Việt Nam:** tốt nhất, đầy đủ nhất (cả quán nhỏ).
- **Giá (bảng giá Google Maps Platform, cập nhật 01/09–30/10/2026; USD/1.000 request, tier đầu tiên):** tính theo SKU, SKU do field yêu cầu quyết định; mỗi SKU có hạn mức miễn phí riêng/tháng (thay cho $200 credit cũ đã bỏ từ 01/03/2025):
  | SKU | Miễn phí/tháng | Giá sau đó /1.000 |
  |---|---|---|
  | Autocomplete Requests | 10.000 | $2,83 |
  | Place Details Essentials | 10.000 | $5,00 |
  | Place Details Pro | 5.000 | $17,00 |
  | Place Details Enterprise | 1.000 | $20,00 |
  | Place Details Enterprise + Atmosphere (có review/rating) | 1.000 | $25,00 |
  | Text Search Pro | 5.000 | $32,00 |
  | Text Search Enterprise | 1.000 | $35,00 |
  | Text Search Enterprise + Atmosphere | 1.000 | $40,00 |
  | Nearby Search Pro | 5.000 | $32,00 |
  | Nearby Search Enterprise | 1.000 | $35,00 |
  | Place Details Photos | 1.000 | $7,00 |
  | Text Search Essentials (chỉ trả về ID) | không giới hạn | miễn phí |
  | **Ví dụ thực tế:** lấy rating + review của 1.000 địa điểm = 1.000 Place Details Enterprise + Atmosphere ≈ **$25** (sau 1.000 free). Tìm 1.000 quán bằng Text Search Enterprise ≈ **$35**. Lấy ảnh 1.000 địa điểm ≈ **$7**. Seed 10.000 địa điểm đầy đủ rating/review/ảnh có thể tốn **vài trăm USD** — không phù hợp giai đoạn đầu.
- **Giới hạn khác:** mỗi Place Details tối đa 5 review, không có cách nào lấy thêm; **điều khoản Google không cho lưu trữ lâu dài dữ liệu Places** (chỉ Place ID được lưu vĩnh viễn) — nghĩa là không được seed một lần rồi dùng mãi, phải gọi lại định kỳ.
- **Kết luận:** **BỎ QUA ở giai đoạn hiện tại vì đắt.** Chỉ dùng sau này, có ngân sách, và chỉ cho nhóm địa điểm hot (ví dụ top 200–500 địa điểm) để lấy rating + review + ảnh. Không dùng để seed hàng loạt.

## 8. Kết luận — dùng cái nào?

**Dùng được miễn phí ngay (không cần chờ, không tốn tiền):**
1. **Overpass / OpenStreetMap** — nguồn seed chính: quán ăn, cafe, điểm tham quan, khách sạn, địa chỉ, SĐT, website, giờ mở cửa, món ăn. Đã có script kéo dữ liệu (`places-data/fetch_places.py`).
2. **OpenTripMap (key miễn phí)** — bổ sung mô tả + ảnh + độ nổi tiếng cho điểm tham quan.
3. **Wikidata/Wikipedia (không key)** — bổ sung mô tả + ảnh cho địa danh nổi tiếng.

**Cần đăng ký (miễn phí) để dùng lúc runtime:**
4. **Goong** — key miễn phí, dùng cho tìm kiếm/gợi ý địa chỉ VN trong app (qua backend proxy `/v1/api/goong/*`).

**Không dùng cho seed quán ăn:**
5. **GeoNames** — chỉ có tên địa danh hành chính, không có quán ăn.

**Bỏ qua vì đắt (chỉ dùng khi có ngân sách):**
6. **Google Places API** — chỉ để lấy rating/review/ảnh cho nhóm địa điểm hot sau này; không seed hàng loạt; lưu ý giới hạn lưu trữ của Google.

**Thứ tự làm:** (1) kéo seed OSM cho 7 thành phố → (2) bổ sung mô tả/ảnh điểm tham quan bằng OpenTripMap + Wikidata → (3) đăng ký key Goong (miễn phí) để nối tìm kiếm runtime → (4) khi app có người dùng thật, rating/review/ảnh sẽ do **người dùng đóng góp trong app** (đúng mô hình gốc: review + check-in) thay vì mua Google Places.
