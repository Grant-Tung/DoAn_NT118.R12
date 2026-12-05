#!/usr/bin/env python3
"""
Kéo dữ liệu quán ăn / cafe / điểm tham quan / khách sạn THẬT từ OpenStreetMap
qua Overpass API (miễn phí, không cần key) cho app du lịch OnDetour/GoRoute.

CÁCH CHẠY (sau khi được phê duyệt gọi mạng tới overpass-api.de):
    python3 fetch_places.py

KẾT QUẢ:
    places-data/raw/<city>.json   — JSON thô trả về từ Overpass (đầy đủ tags OSM)
    places-data/<city>.json       — seed JSON đã làm sạch, khớp schema Place
                                    trong api-contract-draft.md mục 2.4

LƯU Ý TRUNG THỰC:
  - Dữ liệu OSM KHÔNG có rating / review / ảnh. Các trường rating,
    reviewCount, photos, description, inTripCount trong seed JSON được
    để là null / [] — KHÔNG bịa số liệu. Xem places-data/README.md.
  - Overpass là máy chủ cộng đồng: nghỉ >= 2 giây giữa các query, tối đa
    ~2 query đồng thời, 429/504 thì chờ 30 giây rồi thử lại (tối đa 3 lần),
    mirror dự phòng overpass.private.coffee.
  - Từ 04/2026, overpass-api.de trả 406 cho User-Agent mặc định của
    curl/Python — script gửi User-Agent ghi tên app (bắt buộc).
  - Dữ liệu OSM giấy phép ODbL 1.0: app phải ghi "© OpenStreetMap contributors".
"""

import json
import os
import sys
import time
import urllib.request
import urllib.error

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
RAW_DIR = os.path.join(BASE_DIR, "raw")
USER_AGENT = "VietDetour/1.0 (educational seed data import for a Vietnam travel app demo)"

ENDPOINTS = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.private.coffee/api/interpreter",
]

# (slug, tên hiển thị, lat, lon, bán kính mét)
CITIES = [
    ("hanoi_phoco", "Hà Nội — Phố cổ", 21.0333, 105.8542, 1500),
    ("hue", "Huế", 16.4637, 107.5909, 4000),
    ("danang", "Đà Nẵng", 16.0544, 108.2022, 5000),
    ("hoian", "Hội An", 15.8801, 108.3380, 3000),
    ("dalat", "Đà Lạt", 11.9404, 108.4583, 4000),
    ("saigon", "Sài Gòn — Quận 1", 10.7769, 106.7009, 3500),
    ("halong", "Hạ Long", 20.9599, 107.0425, 5000),
]

# (key, tag, danh mục app, loại con, giới hạn số kết quả / thành phố)
QUERIES = [
    ("restaurant", "amenity=restaurant", "Nhà hàng", "restaurant", 250),
    ("cafe", "amenity=cafe", "Cafe", "cafe", 150),
    ("fast_food", "amenity=fast_food", "Nhà hàng", "fast_food", 100),
    ("bar_pub", "amenity~'^(bar|pub|ice_cream)$'", "Giải trí", "bar_pub", 80),
    ("attraction", "tourism~'^(attraction|museum|viewpoint|gallery|artwork)$'", "Điểm tham quan", "attraction", 200),
    ("hotel", "tourism~'^(hotel|guest_house|hostel|motel)$'", "Khách sạn", "hotel", 100),
    ("worship", "amenity=place_of_worship", "Tâm linh", "place_of_worship", 80),
]

PLACE_FIELDS = [
    "id", "name", "originalName", "address", "city", "category", "subType",
    "lat", "lon", "phone", "website", "openingHours", "cuisine",
    "specialties", "rating", "reviewCount", "photos", "description",
    "inTripCount", "source", "osmId", "osmType", "fetchedAt",
]


def build_query(tag_filter, lat, lon, radius, limit):
    return (
        f"[out:json][timeout:60];"
        f"nwr[{tag_filter}](around:{radius},{lat},{lon});"
        f"out center {limit};"
    )


def post_overpass(query):
    """POST 1 query tới Overpass, thử endpoint chính rồi mirror. Trả về dict JSON."""
    data = ("data=" + urllib.parse.quote(query)).encode("utf-8")
    last_err = None
    for endpoint in ENDPOINTS:
        for attempt in range(3):
            req = urllib.request.Request(
                endpoint, data=data,
                headers={
                    "User-Agent": USER_AGENT,
                    "Content-Type": "application/x-www-form-urlencoded",
                },
                method="POST",
            )
            try:
                with urllib.request.urlopen(req, timeout=90) as resp:
                    return json.loads(resp.read().decode("utf-8"))
            except urllib.error.HTTPError as e:
                last_err = f"{endpoint} HTTP {e.code}"
                if e.code in (429, 504, 502):
                    time.sleep(30)
                    continue
                break  # 400/406...: lỗi query, không thử lại endpoint này
            except Exception as e:  # timeout / lỗi mạng
                last_err = f"{endpoint} {e}"
                time.sleep(10)
                continue
        # hết 3 lần thử ở endpoint này -> sang mirror
    raise RuntimeError(f"Overpass thất bại ở mọi endpoint: {last_err}")


def clean_address(tags):
    if tags.get("addr:full"):
        return tags["addr:full"].strip()
    parts = []
    if tags.get("addr:housenumber"):
        parts.append(tags["addr:housenumber"])
    if tags.get("addr:street"):
        parts.append(tags["addr:street"])
    if tags.get("addr:suburb"):
        parts.append(tags["addr:suburb"])
    if tags.get("addr:district"):
        parts.append(tags["addr:district"])
    return ", ".join(parts) if parts else None


def clean_element(el, city_slug, city_name, category, sub_type):
    tags = el.get("tags", {})
    name = tags.get("name:vi") or tags.get("name")
    if not name:
        return None
    lat = el.get("lat")
    lon = el.get("lon")
    if lat is None and el.get("center"):
        lat, lon = el["center"].get("lat"), el["center"].get("lon")
    if lat is None or lon is None:
        return None
    name_en = tags.get("name:en") or tags.get("int_name")
    cuisine = None
    if tags.get("cuisine"):
        cuisine = [c.strip() for c in tags["cuisine"].replace(";", ",").split(",") if c.strip()]
    return {
        "id": f"osm:{el['type']}/{el['id']}",
        "name": name.strip(),
        "originalName": name_en.strip() if name_en and name_en.strip() != name.strip() else None,
        "address": clean_address(tags),
        "city": city_name,
        "category": category,
        "subType": sub_type,
        "lat": round(float(lat), 6),
        "lon": round(float(lon), 6),
        "phone": tags.get("phone") or tags.get("contact:phone"),
        "website": tags.get("website") or tags.get("contact:website"),
        "openingHours": tags.get("opening_hours"),
        "cuisine": cuisine,
        "specialties": cuisine,
        # OSM KHÔNG có các trường này — để null/rỗng, KHÔNG bịa số liệu.
        "rating": None,
        "reviewCount": None,
        "photos": [],
        "description": None,
        "inTripCount": None,
        "source": "OpenStreetMap",
        "osmId": el["id"],
        "osmType": el["type"],
        "fetchedAt": time.strftime("%Y-%m-%d"),
    }


def fetch_city(slug, city_name, lat, lon, radius):
    raw_elements = []
    for key, tag_filter, category, sub_type, limit in QUERIES:
        query = build_query(tag_filter, lat, lon, radius, limit)
        print(f"  [{slug}] {key} ...", flush=True)
        try:
            result = post_overpass(query)
        except RuntimeError as e:
            print(f"  [{slug}] {key} LỖI: {e}", flush=True)
            continue
        elements = result.get("elements", [])
        print(f"  [{slug}] {key}: {len(elements)} kết quả thô", flush=True)
        for el in elements:
            el["_seed_category"] = category
            el["_seed_subtype"] = sub_type
            raw_elements.append(el)
        time.sleep(2)  # fair use: nghỉ giữa các query
    return raw_elements


def main():
    os.makedirs(RAW_DIR, exist_ok=True)
    summary = {}
    for slug, city_name, lat, lon, radius in CITIES:
        print(f"== {city_name} ({slug}) ==", flush=True)
        raw = fetch_city(slug, city_name, lat, lon, radius)
        with open(os.path.join(RAW_DIR, f"{slug}.json"), "w", encoding="utf-8") as f:
            json.dump({"city": city_name, "elements": raw}, f, ensure_ascii=False, indent=1)

        # Làm sạch: bỏ trùng theo osm id, bỏ mục không tên/không tọa độ.
        seen, cleaned = set(), []
        for el in raw:
            key = (el["type"], el["id"])
            if key in seen:
                continue
            seen.add(key)
            item = clean_element(el, slug, city_name,
                                 el.get("_seed_category"), el.get("_seed_subtype"))
            if item:
                cleaned.append(item)
        cleaned.sort(key=lambda x: (x["category"], x["name"]))
        with open(os.path.join(BASE_DIR, f"{slug}.json"), "w", encoding="utf-8") as f:
            json.dump({"city": city_name, "count": len(cleaned),
                       "places": cleaned}, f, ensure_ascii=False, indent=1)

        by_cat = {}
        for p in cleaned:
            by_cat[p["category"]] = by_cat.get(p["category"], 0) + 1
        summary[slug] = {"city": city_name, "total": len(cleaned), "byCategory": by_cat}
        print(f"== {city_name}: {len(cleaned)} địa điểm đã làm sạch {by_cat} ==\n", flush=True)

    with open(os.path.join(BASE_DIR, "summary.json"), "w", encoding="utf-8") as f:
        json.dump(summary, f, ensure_ascii=False, indent=1)
    print("XONG. Tổng:", sum(v["total"] for v in summary.values()), "địa điểm.")


if __name__ == "__main__":
    sys.exit(main())
