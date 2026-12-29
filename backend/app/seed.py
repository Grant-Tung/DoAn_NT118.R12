"""Seed dữ liệu demo cho backend TravelPlanner/TravelPlanner.

Nguồn số liệu: giao diện + Hình 13/14 trong thiết kế
``tài liệu thiết kế API``.
Mọi con số dưới đây đều lấy từ thiết kế; chỗ nào thiết kế không nêu thì
ghi rõ trong comment (giá trị 0 / None / ngày giờ minh họa).

Chạy::

    python -m app.seed          # tạo data/app.db nếu chưa có, rồi seed
    python -m app.seed --reset  # xóa dữ liệu demo cũ rồi seed lại

Idempotent: nếu user ``tung`` đã tồn tại thì dừng (đã seed rồi),
trừ khi dùng ``--reset``.

Mật khẩu demo cho MỌI tài khoản: ``demo1234`` — CHỈ dùng cho demo local,
không phải tài khoản thật.

Quy ước tiền: VND, số nguyên (minor). Tổng trip Huế = 9.868.104 VND,
chia đều 12 người = 822.342 VND/người (đúng số trong thiết kế §13/§14).
"""

from __future__ import annotations

import json
import sys
from datetime import date, datetime, timezone

from app.commerce_ai_models import Activity, Quest
from app.database import Base, SessionLocal, engine, init_db
from app.economy_models import AiCreditWallet, StarWallet
from app.feed_checkins_models import Checkin, CityStory, Follow, Post, Review
from app.money_models import Expense, ExpenseSplit
from app.security import hash_password
from app.services_stars import award_stars, deduct_stars
from app.system_models import Event, Notification
from app.trips_places_models import Food, Place, Trip, TripDestination, TripMember
from app.user_model import User

DEMO_PASSWORD = "demo1234"
STARTER_STARS = 50  # MẶC ĐỊNH DEMO — xem app/config.py
TRIP_CREATE_STAR_COST = 10


# --------------------------------------------------------------------- users
USERS = [
    # (username, display_name, email, referral_code)
    ("tung", "Tùng Công (Grunt)", "tung@demo.local", "TUNG01"),
    ("kimdidau", "kimdidau", "kimdidau@demo.local", "KIM001"),
    ("nghia0183", "Nghia0183", "nghia0183@demo.local", "NGHI01"),
    ("quyennguyen", "quyen nguyen", "quyen@demo.local", "QUYE01"),
    ("nhungoc", "Nhu Ngoc Nguyen", "nhungoc@demo.local", "NHUN01"),
    ("matchaa", "Matchaa", "matchaa@demo.local", "MAT001"),
    ("linsie", "Linsie", "linsie@demo.local", "LINS01"),
    ("demo01", "Thành viên 01", "demo01@demo.local", "DEM001"),
    ("demo02", "Thành viên 02", "demo02@demo.local", "DEM002"),
    ("demo03", "Thành viên 03", "demo03@demo.local", "DEM003"),
    ("demo04", "Thành viên 04", "demo04@demo.local", "DEM004"),
    ("demo05", "Thành viên 05", "demo05@demo.local", "DEM005"),
]


# -------------------------------------------------------------------- places
# (id, name, city, category, rating, review_count, lat, lng, description)
PLACES = [
    ("hoan-kiem", "Hồ Hoàn Kiếm", "Hà Nội", "Thiên nhiên", 4.7, 12641,
     21.0278, 105.8342, "Có trong 154 lịch trình · 34 tour · 12.641 đánh giá"),
    ("nha-tho-lon", "Nhà Thờ Lớn Hà Nội", "Hà Nội", "Di tích", 4.6, 7586,
     21.0285, 105.8536, "Cách Hồ Hoàn Kiếm 554 m"),
    ("lang-bac", "Lăng Chủ tịch Hồ Chí Minh", "Hà Nội", "Di tích", 4.5, 0,
     21.0368, 105.8347, "Số đánh giá không có trong thiết kế"),
    ("tram-tra-su", "Rừng Tràm Trà Sư", "An Giang", "Thiên nhiên", 4.4, 7654,
     10.5833, 105.0833, ""),
    ("lang-tu-duc", "Lăng vua Tự Đức", "Huế", "Di tích", 0.0, 0,
     16.4333, 107.5667, "Điểm dừng ngày 1 trip Huế 3N2D"),
    ("cung-an-dinh", "Cung An Định", "Huế", "Di tích", 0.0, 0,
     16.4637, 107.5909, "Điểm dừng ngày 1 trip Huế 3N2D"),
    ("chua-thien-mu", "Chùa Thiên Mụ", "Huế", "Di tích", 0.0, 0,
     16.4533, 107.5442, "Điểm dừng ngày 1 trip Huế 3N2D"),
    ("quoc-hoc-hue", "Trường Quốc Học Huế", "Huế", "Di tích", 0.0, 0,
     16.4621, 107.5845, "Điểm dừng ngày 2 trip Huế 3N2D"),
    ("lang-gia-long", "Lăng vua Gia Long", "Huế", "Di tích", 0.0, 0,
     16.3667, 107.5167, "Điểm dừng ngày 1 trip Huế 3N2D"),
    ("sala-hue", "Sala Huế – Nhà hàng Chay", "Huế", "Ẩm thực", 0.0, 0,
     None, None, "Điểm dừng ngày 1 trip Huế 3N2D"),
    ("gao-coffee", "Gao Coffee", "Huế", "Cà phê", 0.0, 0,
     None, None, "Điểm dừng ngày 1 trip Huế 3N2D"),
    ("com-nieu-chan", "Cơm niêu Chạn", "Huế", "Ẩm thực", 0.0, 0,
     None, None, "Điểm dừng ngày 1 trip Huế 3N2D"),
    ("che-hem", "Chè Hẻm", "Huế", "Ẩm thực", 0.0, 0,
     None, None, "Điểm dừng ngày 1 trip Huế 3N2D"),
    ("oc-trieu-thuy", "Ốc triều thủy", "Huế", "Ẩm thực", 0.0, 0,
     None, None, "Điểm dừng ngày 1 trip Huế 3N2D"),
    ("quan-huong-beo", "Quán Hương – Bèo", "Huế", "Ẩm thực", 0.0, 0,
     None, None, "Điểm dừng ngày 1 trip Huế 3N2D"),
    ("melia-vinpearl-hue", "Meliá Vinpearl Hue", "Huế", "Khách sạn", 0.0, 0,
     16.4637, 107.5909, "Điểm dừng ngày 1 trip Huế 3N2D"),
    ("san-bay-phu-bai", "Cảng hàng không Quốc tế Phú Bài", "Huế", "Sân bay",
     0.0, 0, 16.3983, 107.7029, "Điểm dừng ngày 1 trip Huế 3N2D"),
]


# --------------------------------------------------------------------- foods
# (id, name, city, rating, review_count, description)
FOODS = [
    ("kem-trang-tien", "Kem Tràng Tiền", "Hà Nội", 4.4, 12542,
     "Kem ốc quế, kem que — món ăn vặt biểu tượng Hà Nội"),
    ("bun-cha-74-hang-quat", "Bún chả 74 Hàng Quạt", "Hà Nội", 4.3, 681,
     "Bún chả Hà Nội"),
    ("pho-ha-noi", "Phở Hà Nội", "Hà Nội", 4.5, 0,
     "Tên trong thiết kế bị cắt ('Phở C... 4.5'); số đánh giá không có"),
]


# ---------------------------------------------------------------- activities
# Ảnh minh họa cho place (đường dẫn asset Flutter, xem _make_places).
# Chỉ map những place có giao diện/phù hợp đã bundle trong app; các place
# còn lại giữ images = [] (không bịa URL ngoài).
PLACE_IMAGES = {
    "hoan-kiem": "assets/images/places/hanoi_lake.jpg",       # Hồ Gươm
    "nha-tho-lon": "assets/images/places/hanoi_cathedral.jpg",  # Nhà Thờ Lớn
    "lang-bac": "assets/images/places/hanoi_mausoleum.jpg",   # Lăng Bác
    "lang-tu-duc": "assets/images/places/hue_citadel.jpg",    # di tích Huế
    "lang-gia-long": "assets/images/places/hue_citadel.jpg",  # di tích Huế
    "cung-an-dinh": "assets/images/places/hue_citadel.jpg",   # di tích Huế
    "quoc-hoc-hue": "assets/images/places/hue_citadel.jpg",   # di tích Huế
    "chua-thien-mu": "assets/images/places/hue_temple.jpg",   # Chùa Thiên Mụ
    "melia-vinpearl-hue": "assets/images/places/resort_pool.jpg",  # hồ bơi KS
}


# ---------------------------------------------------------------- activities
# (id, title, city, price_minor, rating, review_count, place_id)
ACTIVITIES = [
    ("water-puppet", "Thang Long Water Puppet Show Ticket", "Hà Nội",
     119802, 4.5, 3300, None),
    ("double-decker", "Hanoi Sightseeing Double-Decker Bus Ticket", "Hà Nội",
     135600, 4.3, 2500, None),
]


def _make_users(db) -> dict[str, User]:
    users = {}
    for username, display_name, email, code in USERS:
        user = User(
            username=username,
            display_name=display_name,
            email=email,
            password_hash=hash_password(DEMO_PASSWORD),
            referral_code=code,
            bio="Tài khoản demo (seed)",
        )
        db.add(user)
        users[username] = user
    db.flush()
    # Ví sao khởi đầu: đặt trực tiếp (không tạo StarTransaction, để khỏi
    # ăn mất hạn mức 50 sao/ngày của award_stars — xem services_stars).
    for user in users.values():
        db.add(StarWallet(user_id=user.id, balance=STARTER_STARS))
    db.add(AiCreditWallet(user_id=users["tung"].id, balance=5))
    db.flush()
    return users


def _make_places(db) -> None:
    for pid, name, city, category, rating, count, lat, lng, desc in PLACES:
        # Ảnh minh họa lấy từ giao diện đã bundle trong app Flutter
        # (assets/images/places/, xem assets/images/ATTRIBUTION.md) —
        # AppImage hiển thị được đường dẫn asset này, còn URL /uploads/...
        # thì AppImage sẽ coi là asset và fallback (xem app_image.dart).
        # hue_temple.jpg LÀ giao diện Chùa Thiên Mụ; hue_citadel.jpg là ảnh
        # Cổng thành cổ Huế, dùng minh họa cho các di tích Huế khác;
        # resort_pool.jpg là ảnh hồ bơi resort (Đà Nẵng), minh họa khách
        # sạn Meliá. Place không có ảnh phù hợp thì giữ images = [].
        image = PLACE_IMAGES.get(pid)
        db.add(Place(
            id=pid, name=name, city=city, category=category,
            rating=rating, review_count=count, lat=lat, lng=lng,
            description=desc,
            images=json.dumps([image]) if image else "[]",
        ))
    for fid, name, city, rating, count, desc in FOODS:
        db.add(Food(
            id=fid, name=name, city=city, rating=rating,
            review_count=count, description=desc,
        ))
    for aid, title, city, price, rating, count, place_id in ACTIVITIES:
        db.add(Activity(
            id=aid, title=title, city=city, price_minor=price,
            rating=rating, review_count=count, place_id=place_id,
        ))
    db.flush()


def _make_trip_hue(db, users: dict[str, User]) -> Trip:
    """Trip Huế 3N2D — số liệu thật từ Hình 14.4/14.5/14.7.

    12 người, 27 điểm (thiết kế chỉ nêu tên 12 điểm ngày 1–2 nên seed 12),
    tổng ngân sách 9.868.104 VND. Ngày 1 có 11 điểm, giá từng điểm theo
    Hình 14.7; 4 điểm cuối ngày 1 không có giá trong ảnh nên để None.
    """
    owner = users["kimdidau"]
    trip = Trip(
        title="Huế 3N2D",
        owner_id=owner.id,
        start_date=date(2026, 11, 13),
        end_date=date(2026, 11, 15),
        budget_minor=9868104,
        status="done",
        visibility="public",
        invite_code="HUE3N2",
    )
    db.add(trip)
    db.flush()
    deduct_stars(db, owner.id, TRIP_CREATE_STAR_COST,
                 "trip_create", "trip", trip.id)

    members = list(users.values())  # đủ 12 người
    for member in members:
        db.add(TripMember(
            trip_id=trip.id, user_id=member.id,
            role="owner" if member.id == owner.id else "member",
        ))

    # Ngày 1 — 11 điểm, theo thứ tự + giá trong Hình 14.7.
    day1 = [
        ("san-bay-phu-bai", "Cảng hàng không Quốc tế", "08:00", 200000),
        ("melia-vinpearl-hue", "Meliá Vinpearl Hue", "09:00", 285000),
        ("che-hem", "Chè Hẻm", "10:30", 420000),
        ("lang-gia-long", "Lăng vua Gia Long", "11:30", 1130000),
        ("lang-tu-duc", "Lăng vua Tự Đức", "14:00", 1090000),
        ("sala-hue", "Sala Huế – Nhà hàng Chay", "16:00", 57000),
        ("cung-an-dinh", "Cung An Định", "17:30", 564000),
        ("chua-thien-mu", "Thiên Mụ Pagoda", "19:00", 671000),
        ("com-nieu-chan", "Cơm niêu Chạn", "20:00", None),
        ("gao-coffee", "Gao Coffee", "21:00", None),
        ("oc-trieu-thuy", "Ốc triều thủy", "21:30", None),
    ]
    for order, (pid, name, start, price) in enumerate(day1):
        db.add(TripDestination(
            trip_id=trip.id, place_id=pid, name=name,
            day_index=1, order_index=order, start_time=start,
            price_minor=price,
        ))
    # Ngày 2 — chỉ có 1 điểm nêu tên trong thiết kế (Quốc Học Huế);
    # 15 điểm còn lại của trip (đủ 27) không có tên trong ảnh.
    db.add(TripDestination(
        trip_id=trip.id, place_id="quoc-hoc-hue", name="Trường Quốc Học Huế",
        day_index=2, order_index=0, start_time="09:00", price_minor=None,
    ))
    db.flush()

    # Chi tiêu — tổng đúng 9.868.104, chia đều 12 người = 822.342/người.
    expenses = [
        ("Ăn uống", 2680000, owner.id),
        ("Di chuyển", 158000, users["tung"].id),
        ("Hoạt động", 2900000, users["nghia0183"].id),
        ("Khác", 4130104, users["quyennguyen"].id),
    ]
    member_ids = [m.id for m in members]
    for category, amount, payer_id in expenses:
        expense = Expense(
            trip_id=trip.id, payer_id=payer_id, amount_minor=amount,
            currency="VND", description=f"Chi tiêu {category} — trip Huế",
            category=category, date=date(2026, 11, 14),
        )
        db.add(expense)
        db.flush()
        share, remainder = divmod(amount, len(member_ids))
        for mid in member_ids:
            db.add(ExpenseSplit(
                expense_id=expense.id, user_id=mid,
                # phần dư chia cho người trả (đúng quy ước module chi tiêu)
                share_minor=share + (remainder if mid == payer_id else 0),
                settled=False,
            ))
    db.flush()
    return trip


def _make_trip_quang_tri(db, users: dict[str, User]) -> Trip:
    """Trip Quảng Trị 4 ngày của Nghia0183 (Hình 14.5).

    Thiết kế chỉ nêu: 4 ngày, 29 địa điểm, 1 người — không nêu tên điểm nào
    nên seed trip rỗng điểm đến, ghi rõ trong comment này.
    """
    owner = users["nghia0183"]
    trip = Trip(
        title="Quảng Trị 4 ngày",
        owner_id=owner.id,
        start_date=date(2026, 12, 1),
        end_date=date(2026, 12, 4),
        status="done",
        visibility="public",
        invite_code="QT4D26",
    )
    db.add(trip)
    db.flush()
    deduct_stars(db, owner.id, TRIP_CREATE_STAR_COST,
                 "trip_create", "trip", trip.id)
    db.add(TripMember(trip_id=trip.id, user_id=owner.id, role="owner"))
    db.flush()
    return trip


def _make_trip_hanoi(db, users: dict[str, User]) -> Trip:
    """Trip Hà Nội của tung (Hình 14.19): 10/12–24/12/2026, 1 người,
    0 hoạt động, chưa có ngân sách."""
    owner = users["tung"]
    trip = Trip(
        title="Hà Nội",
        owner_id=owner.id,
        start_date=date(2026, 12, 10),
        end_date=date(2026, 12, 24),
        budget_minor=None,
        status="upcoming",
        visibility="private",
        invite_code="HN1226",
    )
    db.add(trip)
    db.flush()
    deduct_stars(db, owner.id, TRIP_CREATE_STAR_COST,
                 "trip_create", "trip", trip.id)
    db.add(TripMember(trip_id=trip.id, user_id=owner.id, role="owner"))
    for order, (pid, name, day) in enumerate([
        ("hoan-kiem", "Hồ Hoàn Kiếm", 1),
        ("nha-tho-lon", "Nhà Thờ Lớn Hà Nội", 2),
    ]):
        db.add(TripDestination(
            trip_id=trip.id, place_id=pid, name=name,
            day_index=day, order_index=order, start_time="09:00",
            price_minor=None,
        ))
    db.flush()
    return trip


def _make_social(db, users: dict[str, User], hue_trip: Trip) -> None:
    # Check-in đã xác thực bằng camera → 5 sao (đúng bảng mức sao).
    checkins = [
        (users["tung"], "hoan-kiem", "Hồ Gươm mùa thu"),
        (users["quyennguyen"], "hoan-kiem", "Ngỡ như mùa Thu Hà Nội về lần nữa"),
        (users["kimdidau"], "lang-tu-duc", "Lăng vua Tự Đức — Huế"),
        (users["nghia0183"], "tram-tra-su", "Rừng Tràm Trà Sư"),
    ]
    for user, place_id, caption in checkins:
        checkin = Checkin(
            user_id=user.id, place_id=place_id, caption=caption,
            photo_urls="[]", photo_source="camera", location_verified=True,
            stars_awarded=5, visibility="public", ratings="{}",
        )
        db.add(checkin)
        db.flush()
        award_stars(db, user.id, 5, "checkin", "checkin", checkin.id)

    db.add(Post(
        user_id=users["nhungoc"].id,
        text="Airdream Forest Station",
        photo_urls="[]", video_urls="[]",
    ))
    db.add(Post(
        user_id=users["kimdidau"].id,
        text="Huế 3N2D — 12 người, 27 điểm đến, tổng 9,87 triệu",
        photo_urls="[]", video_urls="[]", trip_id=hue_trip.id,
    ))
    db.add(Review(
        user_id=users["quyennguyen"].id, target_type="place",
        target_id="hoan-kiem", scores=json.dumps({"overall": 5}),
        text="Ngỡ như mùa Thu Hà Nội về lần nữa",
        photo_urls="[]",
    ))
    db.add(Review(
        user_id=users["kimdidau"].id, target_type="place",
        target_id="hoan-kiem", scores=json.dumps({"overall": 5}),
        text="Hồ Gươm mùa thu bây giờ mới đến sao",
        photo_urls="[]",
    ))
    db.add(CityStory(
        city="Hà Nội", title="Hồ Hoàn Kiếm", image_url="",
        place_id="hoan-kiem", author_id=users["tung"].id,
    ))
    db.add(CityStory(
        city="Hà Nội", title="Nhà Thờ Lớn Hà Nội", image_url="",
        place_id="nha-tho-lon", author_id=users["kimdidau"].id,
    ))
    # Quest demo (nội dung câu hỏi do seed tự soạn — MOCK).
    _seed_quest(db)
    # Sự kiện từ feed (ngày giờ minh họa — thiết kế không nêu).
    db.add(Event(
        creator_id=users["tung"].id,
        title="Lễ hội Đèn lồng Quốc tế Hội An 2026",
        description="Lễ hội đèn lồng tại phố cổ Hội An.",
        city="Hội An", place_id=None,
        start_time=datetime(2026, 12, 25, 18, 0, tzinfo=timezone.utc),
        end_time=datetime(2026, 12, 25, 22, 0, tzinfo=timezone.utc),
    ))
    db.flush()


def _make_friends_reviews_notifications(
    db, users: dict[str, User], hue_trip: Trip
) -> None:
    """Dữ liệu giả cho demo API: bạn bè, review ở Huế, thông báo."""
    # "Bạn bè" = theo dõi hai chiều giữa tung và các tài khoản này.
    for name in ("kimdidau", "nghia0183", "quyennguyen", "nhungoc"):
        a, b = users["tung"].id, users[name].id
        db.add(Follow(follower_id=a, following_id=b))
        db.add(Follow(follower_id=b, following_id=a))

    reviews = [
        ("tung", "chua-thien-mu", 5, "Chùa yên tĩnh, ngắm sông Hương rất đẹp."),
        ("kimdidau", "chua-thien-mu", 4, "Nên đi buổi sáng cho mát."),
        ("nghia0183", "lang-tu-duc", 5, "Kiến trúc đẹp, khuôn viên rộng."),
        ("quyennguyen", "che-hem", 4, "Chè ngon, giá rẻ, quán hơi đông."),
        ("nhungoc", "com-nieu-chan", 5, "Cơm niêu nóng, hợp đi nhóm."),
    ]
    totals: dict[str, list[int]] = {}
    for name, place_id, score, text in reviews:
        db.add(Review(
            user_id=users[name].id, target_type="place", target_id=place_id,
            scores=json.dumps({"overall": score}), text=text, photo_urls="[]",
        ))
        totals.setdefault(place_id, []).append(score)
    # Điểm và số đánh giá của địa điểm Huế khớp với review vừa seed.
    for place_id, scores in totals.items():
        place = db.get(Place, place_id)
        place.rating = round(sum(scores) / len(scores), 1)
        place.review_count = len(scores)

    notifications = [
        ("trip_member", "Bạn đã tham gia Huế 3N2D",
         "kimdidau đã thêm bạn vào chuyến đi.", False),
        ("expense", "Khoản chi mới", "Ăn uống: 2.680.000 đ", False),
        ("follow", "Bạn bè mới", "nghia0183 đã theo dõi bạn.", True),
    ]
    for type_, title, body, is_read in notifications:
        db.add(Notification(
            user_id=users["tung"].id, type=type_, title=title, body=body,
            ref_type="trip" if type_ != "follow" else None,
            ref_id=hue_trip.id if type_ != "follow" else None,
            is_read=is_read,
        ))
    db.flush()


def _seed_quest(db) -> None:
    """Thêm quest demo — CHỈ khi chưa có quest cùng tên.

    Nguyên nhân trùng quest (báo cáo §6.2-12): reset_demo() cũ không xóa
    bảng quests (mục `(Quest, Quest.id, set())` — tập rỗng nên không xóa
    dòng nào), rồi seed() thêm 1 quest cùng tên nữa → GET /quests trả
    2 item giống hệt. Guard này + reset_demo() xóa quests sửa ở gốc."""
    title = "Khám phá Phố cổ Hà Nội"
    if db.query(Quest).filter(Quest.title == title).first() is not None:
        return
    # Nội dung câu hỏi do seed tự soạn — MOCK.
    db.add(Quest(
        title=title,
        description="Đi qua 3 điểm nổi tiếng quanh Hồ Gươm và trả lời câu hỏi.",
        city="Hà Nội", difficulty="easy", reward_stars=20, is_public=True,
        checkpoints=json.dumps([
            {"id": "cp1", "place_id": "hoan-kiem",
             "question": "Hồ Hoàn Kiếm còn có tên gọi khác là gì?",
             "answer": "Hồ Gươm"},
            {"id": "cp2", "place_id": "nha-tho-lon",
             "question": "Nhà Thờ Lớn Hà Nội thờ vị thánh nào?",
             "answer": "Thánh Giuse"},
            {"id": "cp3", "place_id": "kem-trang-tien",
             "question": "Kem Tràng Tiền nổi tiếng nhất với loại kem nào?",
             "answer": "Kem ốc quế"},
        ]),
    ))


def seed(db=None) -> None:
    """Seed dữ liệu demo. `db` để None (mặc định, dùng cho CLI) thì tự mở
    SessionLocal + đóng sau khi xong; test truyền session của fixture để
    kiểm chứng idempotency mà không chạm DB file thật."""
    own_session = db is None
    if own_session:
        init_db()
        db = SessionLocal()
    try:
        existing = db.query(User).filter(User.username == "tung").first()
        if existing is not None:
            print("Đã seed rồi (user 'tung' đã tồn tại) — bỏ qua.")
            return
        users = _make_users(db)
        _make_places(db)
        hue_trip = _make_trip_hue(db, users)
        _make_trip_quang_tri(db, users)
        _make_trip_hanoi(db, users)
        _make_social(db, users, hue_trip)
        _make_friends_reviews_notifications(db, users, hue_trip)
        db.commit()
        print("Seed xong:")
        print(f"  - {len(USERS)} users (mật khẩu demo: {DEMO_PASSWORD})")
        print(f"  - {len(PLACES)} places, {len(FOODS)} foods, "
              f"{len(ACTIVITIES)} activities")
        print("  - 3 trips (Huế 3N2D 12 người / Quảng Trị 4 ngày / Hà Nội)")
        print("  - 4 expenses trip Huế, tổng 9.868.104 VND "
              "(822.342 VND/người)")
        print("  - 4 check-ins đã xác thực (5 sao mỗi cái), 2 posts, "
              "7 reviews, 2 city stories, 1 quest, 1 event")
        print("  - tung có 4 bạn (theo dõi hai chiều), 3 thông báo (2 chưa đọc)")
        print("  - Ví sao khởi đầu 50; chủ trip đã trừ 10 sao phí tạo trip")
    finally:
        if own_session:
            db.close()


def reset_demo(db=None) -> None:
    """Xóa dữ liệu demo cũ (theo username/id đã seed) rồi seed lại.
    `db` như seed() (None = tự mở SessionLocal; test truyền fixture).

    LƯU Ý: bảng quests không có cột owner/demo nên phải xóa TOÀN BỘ
    quest để seed lại không trùng — kể cả quest user đã publish qua
    builder (quest-builder đồng bộ draft published thành dòng Quest).
    reset_demo chỉ dùng cho môi trường demo/dev, không chạy trên dữ
    liệu thật. Bản cũ để `(Quest, Quest.id, set())` nên reset không xóa
    quest nào → seed lại tạo trùng (báo cáo §6.2-12)."""
    own_session = db is None
    if own_session:
        init_db()
        db = SessionLocal()
    try:
        usernames = [u[0] for u in USERS]
        demo_users = db.query(User).filter(User.username.in_(usernames)).all()
        demo_ids = {u.id for u in demo_users}
        place_ids = [p[0] for p in PLACES]
        food_ids = [f[0] for f in FOODS]
        activity_ids = [a[0] for a in ACTIVITIES]
        for model, col, values in [
            (ExpenseSplit, ExpenseSplit.user_id, demo_ids),
            (Expense, Expense.payer_id, demo_ids),
            (TripMember, TripMember.user_id, demo_ids),
            (Checkin, Checkin.user_id, demo_ids),
            (Post, Post.user_id, demo_ids),
            (Review, Review.user_id, demo_ids),
            (Follow, Follow.follower_id, demo_ids),
            (Notification, Notification.user_id, demo_ids),
            (CityStory, CityStory.author_id, demo_ids),
            (Event, Event.creator_id, demo_ids),
        ]:
            if values:
                db.query(model).filter(col.in_(values)).delete(
                    synchronize_session=False)
        # Quests: xóa toàn bộ (xem docstring reset_demo).
        db.query(Quest).delete(synchronize_session=False)
        db.query(TripDestination).filter(
            TripDestination.trip_id.in_(
                db.query(Trip.id).filter(Trip.owner_id.in_(demo_ids)))).delete(
            synchronize_session=False)
        db.query(Trip).filter(Trip.owner_id.in_(demo_ids)).delete(
            synchronize_session=False)
        db.query(StarWallet).filter(StarWallet.user_id.in_(demo_ids)).delete(
            synchronize_session=False)
        db.query(AiCreditWallet).filter(
            AiCreditWallet.user_id.in_(demo_ids)).delete(
            synchronize_session=False)
        db.query(Place).filter(Place.id.in_(place_ids)).delete(
            synchronize_session=False)
        db.query(Food).filter(Food.id.in_(food_ids)).delete(
            synchronize_session=False)
        db.query(Activity).filter(Activity.id.in_(activity_ids)).delete(
            synchronize_session=False)
        db.query(User).filter(User.id.in_(demo_ids)).delete(
            synchronize_session=False)
        db.commit()
        print("Đã xóa dữ liệu demo cũ.")
    finally:
        if own_session:
            db.close()


if __name__ == "__main__":
    if "--reset" in sys.argv:
        reset_demo()
    seed()
