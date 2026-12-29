"""Test module bảng tin: feed + checkins + posts + content-comments + reviews +
city-stories + following/moments + location-images.

Mỗi endpoint: ít nhất 1 test đường hạnh phúc + 1 test lỗi (401/404/409/422).
Chạy độc lập: venv/bin/pytest tests/test_feed_checkins.py -q
"""
import io

import pytest

import app.feed_checkins_models  # noqa: F401  (đăng ký bảng module bảng tin)
import app.system_models  # noqa: F401  (đăng ký bảng events cho /feed/events)
import app.trips_places_models  # noqa: F401  (đăng ký bảng places)
from app.trips_places_models import Place, Trip, TripDestination, TripMember
from app.feed_checkins_models import CityStory
from app.routers.feed_checkins import router
from tests.conftest import build_client


@pytest.fixture()
def client(db):
    return build_client(router, db)


@pytest.fixture()
def places(db):
    """Tạo địa điểm thật để check-in: endpoint kiểm tra place tồn tại
    khi bảng places đã đăng ký (luôn đúng khi chạy full suite)."""
    rows = [
        Place(id=pid, name=f"Địa điểm {pid}", city="Hà Nội",
              category="Điểm tham quan")
        for pid in [f"place-{i}" for i in range(11)] + ["place-99"]
    ]
    db.add_all(rows)
    db.commit()
    return rows


def _data(resp):
    return resp.json()["data"]


def _checkin(client, headers, place_id="place-1", **overrides):
    payload = {
        "placeId": place_id,
        "photos": ["https://example.com/a.jpg"],
        "caption": "Đẹp quá",
        "photoSource": "camera",
        "locationVerified": True,
    }
    payload.update(overrides)
    return client.post("/v1/api/checkins", json=payload, headers=headers)


def _post(client, headers, **overrides):
    payload = {"text": "Chuyến đi Hà Nội", "photos": []}
    payload.update(overrides)
    return client.post("/v1/api/posts", json=payload, headers=headers)


def _review(client, headers, **overrides):
    payload = {
        "targetType": "place",
        "targetId": "place-1",
        "scores": {"overall": 5},
        "text": "Rất ngon",
    }
    payload.update(overrides)
    return client.post("/v1/api/reviews", json=payload, headers=headers)


def _story(db, city="Hà Nội"):
    story = CityStory(city=city, title="Phố cổ về đêm",
                      image_url="https://example.com/story.jpg")
    db.add(story)
    db.commit()
    db.refresh(story)
    return story


# ---------------------------------------------------------------- checkins: tạo
def test_create_checkin_camera_verified_awards_5_stars(client, auth_headers, db, places):
    headers, user = auth_headers()
    resp = _checkin(client, headers)
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["starsAwarded"] == 5  # camera + verified = 5 (bảng MẶC ĐỊNH DEMO)
    assert data["placeId"] == "place-1"
    assert data["photoUrls"] == ["https://example.com/a.jpg"]
    assert data["visibility"] == "public"


def test_create_checkin_library_unverified_awards_1_star(client, auth_headers, places):
    headers, _ = auth_headers()
    resp = _checkin(client, headers, photoSource="library", locationVerified=False)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["starsAwarded"] == 1


def test_create_checkin_no_token_401(client):
    resp = _checkin(client, {})
    assert resp.status_code == 401


def test_create_checkin_missing_place_id_422(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/checkins", json={"photos": []}, headers=headers)
    assert resp.status_code == 422


def test_create_checkin_star_cap_50_per_day(client, auth_headers, db, places):
    """10 check-in camera+verified (5 sao) = 50 sao; check-in thứ 11 → 0 sao."""
    headers, _ = auth_headers()
    for i in range(10):
        resp = _checkin(client, headers, place_id=f"place-{i}")
        assert resp.status_code == 200, resp.text
        assert _data(resp)["starsAwarded"] == 5
    resp = _checkin(client, headers, place_id="place-99")
    assert resp.status_code == 200, resp.text
    assert _data(resp)["starsAwarded"] == 0  # đã chạm 50 sao/ngày


# ---------------------------------------------------------------- checkins: đọc
def test_list_checkins_and_mine(client, auth_headers, places):
    headers, user = auth_headers()
    _checkin(client, headers)
    resp = client.get("/v1/api/checkins", headers=headers)
    assert resp.status_code == 200, resp.text
    assert resp.json()["meta"]["total"] == 1
    resp = client.get("/v1/api/checkins/mine", headers=headers)
    assert resp.status_code == 200, resp.text
    assert resp.json()["meta"]["total"] == 1
    assert _data(resp)[0]["userId"] == user.id


def test_list_checkins_no_token_401(client):
    assert client.get("/v1/api/checkins").status_code == 401


def test_checkin_feed_and_by_place_trip_user(client, auth_headers, places):
    headers, user = auth_headers()
    _checkin(client, headers, trip_id="trip-1")
    for path in ("/v1/api/checkins/feed",
                 "/v1/api/checkins/places/place-1",
                 "/v1/api/checkins/locations/place-1",
                 "/v1/api/checkins/trips/trip-1",
                 f"/v1/api/checkins/users/{user.id}"):
        resp = client.get(path, headers=headers)
        assert resp.status_code == 200, (path, resp.text)
        assert resp.json()["meta"]["total"] == 1, path


def test_checkin_events_returns_empty(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.get("/v1/api/checkins/events/event-1", headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp) == []


def test_checkin_context_no_places_table(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.get("/v1/api/checkins/context",
                      params={"placeId": "place-1"}, headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["place"] is None
    assert _data(resp)["nearbyPlaces"] == []


def test_checkin_videos_filters_mp4(client, auth_headers, places):
    headers, _ = auth_headers()
    _checkin(client, headers, photos=["https://example.com/a.jpg"])
    _checkin(client, headers, place_id="place-2",
             photos=["https://example.com/clip.mp4"])
    resp = client.get("/v1/api/checkins/videos", headers=headers)
    assert resp.status_code == 200, resp.text
    assert resp.json()["meta"]["total"] == 1
    assert _data(resp)[0]["placeId"] == "place-2"


def test_visited_wards_from_verified_checkins(client, auth_headers, places):
    headers, _ = auth_headers()
    _checkin(client, headers, locationVerified=True)
    _checkin(client, headers, place_id="place-2", locationVerified=False)
    resp = client.get("/v1/api/checkins/visited-wards", headers=headers)
    assert resp.status_code == 200, resp.text
    wards = _data(resp)
    assert len(wards) == 1  # chỉ check-in đã xác thực vị trí
    assert wards[0]["placeId"] == "place-1"
    assert wards[0]["ward"]  # THIẾT KẾ API: không có bảng places → dùng place_id


# ---------------------------------------------------------------- checkins: like
def test_like_unlike_checkin(client, auth_headers, places):
    headers, _ = auth_headers()
    checkin_id = _data(_checkin(client, headers))["id"]
    resp = client.post(f"/v1/api/checkins/{checkin_id}/like", headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp) == {"liked": True, "likeCount": 1}
    resp = client.post(f"/v1/api/checkins/{checkin_id}/like", headers=headers)
    assert resp.status_code == 409  # đã thích rồi
    resp = client.delete(f"/v1/api/checkins/{checkin_id}/like", headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp) == {"liked": False, "likeCount": 0}


def test_like_checkin_not_found_404(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/checkins/nope/like", headers=headers)
    assert resp.status_code == 404
    resp = client.delete("/v1/api/checkins/nope/like", headers=headers)
    assert resp.status_code == 404


# ---------------------------------------------------------------- feed
def test_feed_for_you_merges_posts_and_checkins(client, auth_headers, places):
    headers, _ = auth_headers()
    _post(client, headers)
    _checkin(client, headers)
    resp = client.get("/v1/api/feed/for-your", headers=headers)
    assert resp.status_code == 200, resp.text
    items = _data(resp)
    assert len(items) == 2
    assert {it["kind"] for it in items} == {"post", "checkin"}


def test_feed_for_you_no_token_401(client):
    assert client.get("/v1/api/feed/for-your").status_code == 401


def test_feed_for_you_pagination(client, auth_headers):
    """B6: GET /feed/for-your ĐÃ hỗ trợ skip/limit qua dependency
    pagination chung (mặc định 20, tối đa 100) — test này chỉ chứng minh
    hành vi đó; gọi không kèm param vẫn trả đủ danh sách."""
    headers, _ = auth_headers()
    for i in range(3):
        assert _post(client, headers, text=f"Bài {i}").status_code == 200
    resp = client.get("/v1/api/feed/for-your", headers=headers)
    assert resp.status_code == 200, resp.text
    assert len(_data(resp)) == 3
    assert resp.json()["meta"] == {"total": 3, "skip": 0, "limit": 20}
    resp = client.get("/v1/api/feed/for-your?skip=0&limit=1", headers=headers)
    assert len(_data(resp)) == 1
    assert resp.json()["meta"]["total"] == 3
    assert resp.json()["meta"]["limit"] == 1
    first_id = _data(resp)[0]["id"]
    resp = client.get("/v1/api/feed/for-your?skip=1&limit=1", headers=headers)
    assert len(_data(resp)) == 1
    assert _data(resp)[0]["id"] != first_id
    assert _data(client.get("/v1/api/feed/for-your?skip=3&limit=1", headers=headers)) == []
    # limit vượt trần chung bị kẹp về 100 (không 422), vẫn trả đủ 3 bài
    resp = client.get("/v1/api/feed/for-your?limit=999", headers=headers)
    assert resp.json()["meta"]["limit"] == 100
    assert len(_data(resp)) == 3


def test_feed_for_you_trip_share_has_trip_ref(client, auth_headers, db):
    """Hồi quy báo cáo §6.2-7: bài chia sẻ trip phải mang tripId + trip
    {id, title, coverImage} để Flutter render Ticket card; bài thường
    thì tripId/trip là null. kind và các field cũ giữ nguyên."""
    headers, user = auth_headers()
    place = Place(id="hue-temple", name="Chùa Thiên Mụ", city="Huế",
                  category="Di tích",
                  images='["assets/images/places/hue_temple.jpg"]')
    db.add(place)
    trip = Trip(title="Huế 3N2D", owner_id=user.id, invite_code="HUE999")
    db.add(trip)
    db.flush()
    db.add(TripDestination(trip_id=trip.id, place_id=place.id,
                           name="Chùa Thiên Mụ", day_index=1, order_index=0))
    db.commit()
    resp = _post(client, headers, text="Huế 3N2D — chia sẻ chuyến đi",
                 tripId=trip.id)
    assert resp.status_code == 200, resp.text
    items = _data(client.get("/v1/api/feed/for-your", headers=headers))
    shared = [it for it in items if it.get("tripId") == trip.id]
    assert len(shared) == 1
    assert shared[0]["kind"] == "post"  # kind cũ giữ nguyên
    assert shared[0]["trip"]["id"] == trip.id
    assert shared[0]["trip"]["title"] == "Huế 3N2D"
    assert shared[0]["trip"]["coverImage"] == "assets/images/places/hue_temple.jpg"
    _post(client, headers, text="Bài thường")
    items = _data(client.get("/v1/api/feed/for-your", headers=headers))
    plain = [it for it in items if it.get("text") == "Bài thường"]
    assert len(plain) == 1
    assert plain[0]["tripId"] is None
    assert plain[0]["trip"] is None


def test_feed_for_you_trip_share_member_count(client, auth_headers, db, make_user):
    """Báo cáo test 2: Ticket card Feed hiển thị "NGƯỜI ĐI: 1" dù trip
    Huế có 12 người — backend phải trả trip.memberCount = số dòng
    bảng trip_members; trip không có member nào thì trả 1.

    Lưu ý: conftest dùng DB trống riêng mỗi test, seed.py KHÔNG chạy
    ở đây nên không có sẵn trip Huế 12 người để assert 12 — test tự
    tạo 3 member rồi assert 3 (seed thật tạo 12 member cho trip Huế
    ở seed.py:220 nên ngoài đời trip Huế sẽ trả 12)."""
    headers, user = auth_headers()
    others = [
        make_user(username=f"member{i}", email=f"member{i}@example.com")
        for i in range(2)
    ]
    trip = Trip(title="Đà Lạt 2N1D", owner_id=user.id, invite_code="DL2N1D")
    db.add(trip)
    db.flush()
    for member in [user, *others]:
        db.add(TripMember(trip_id=trip.id, user_id=member.id, role="member"))
    empty_trip = Trip(title="Trip trống", owner_id=user.id, invite_code="EMPTY1")
    db.add(empty_trip)
    db.commit()
    _post(client, headers, text="Đà Lạt — chia sẻ chuyến đi", tripId=trip.id)
    _post(client, headers, text="Trip trống — chia sẻ", tripId=empty_trip.id)
    items = _data(client.get("/v1/api/feed/for-your", headers=headers))
    shared = [it for it in items if it.get("tripId") == trip.id]
    assert len(shared) == 1
    assert shared[0]["trip"]["memberCount"] == 3
    empty = [it for it in items if it.get("tripId") == empty_trip.id]
    assert len(empty) == 1
    assert empty[0]["trip"]["memberCount"] == 1  # không có member → 1


def test_feed_events_upcoming_only(client, auth_headers, db):
    from datetime import datetime, timedelta, timezone

    from app.system_models import Event

    headers, user = auth_headers()
    # Chưa có sự kiện -> [] (không còn meta note như trước khi nối bảng).
    assert _data(client.get("/v1/api/feed/events", headers=headers)) == []
    now = datetime.now(timezone.utc)
    db.add(Event(
        creator_id=user.id, title="Sự kiện sắp tới", city="Hội An",
        start_time=now + timedelta(days=2),
        end_time=now + timedelta(days=2, hours=3),
    ))
    db.add(Event(
        creator_id=user.id, title="Sự kiện đã qua", city="Huế",
        start_time=now - timedelta(days=2),
        end_time=now - timedelta(days=2, hours=-3),
    ))
    db.commit()
    items = _data(client.get("/v1/api/feed/events", headers=headers))
    assert [it["title"] for it in items] == ["Sự kiện sắp tới"]
    assert items[0]["kind"] == "event"
    assert items[0]["city"] == "Hội An"
    assert client.get("/v1/api/feed/events").status_code == 401


def test_feed_feedback_and_impressions(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/feed/feedback",
                       json={"contentId": "c1", "action": "hide"}, headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp) == {"ok": True}
    resp = client.post("/v1/api/feed/impressions",
                       json={"contentIds": ["c1", "c2"]}, headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp) == {"ok": True}


def test_feed_feedback_bad_action_422(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/feed/feedback",
                       json={"contentId": "c1", "action": "block"}, headers=headers)
    assert resp.status_code == 422


def test_feed_feedback_hides_item_from_for_you(client, auth_headers):
    headers, _ = auth_headers()
    post_id = _data(_post(client, headers))["id"]
    client.post("/v1/api/feed/feedback",
                json={"contentId": post_id, "action": "hide"}, headers=headers)
    resp = client.get("/v1/api/feed/for-your", headers=headers)
    assert all(it["id"] != post_id for it in _data(resp))


# ---------------------------------------------------------------- posts
def test_create_post_ok(client, auth_headers):
    headers, user = auth_headers()
    resp = _post(client, headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["userId"] == user.id
    assert _data(resp)["text"] == "Chuyến đi Hà Nội"


def test_create_post_empty_422(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/posts", json={}, headers=headers)
    assert resp.status_code == 422


def test_create_post_no_token_401(client):
    assert client.post("/v1/api/posts", json={"text": "x"}).status_code == 401


def test_list_posts_and_feed(client, auth_headers):
    headers, _ = auth_headers()
    _post(client, headers)
    for path in ("/v1/api/posts", "/v1/api/posts/feed"):
        resp = client.get(path, headers=headers)
        assert resp.status_code == 200, (path, resp.text)
        assert resp.json()["meta"]["total"] == 1, path


def test_posts_following_empty_then_with_follow(client, auth_headers):
    headers, me = auth_headers()
    headers2, other = auth_headers(username="other", email="other@example.com")
    _post(client, headers2)
    resp = client.get("/v1/api/posts/following", headers=headers)
    assert resp.json()["meta"]["total"] == 0
    client.post(f"/v1/api/following/{other.id}", headers=headers)
    resp = client.get("/v1/api/posts/following", headers=headers)
    assert resp.json()["meta"]["total"] == 1


def test_like_unlike_post(client, auth_headers):
    headers, _ = auth_headers()
    post_id = _data(_post(client, headers))["id"]
    resp = client.post(f"/v1/api/posts/{post_id}/like", headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp) == {"liked": True, "likeCount": 1}
    assert client.post(f"/v1/api/posts/{post_id}/like", headers=headers).status_code == 409
    resp = client.delete(f"/v1/api/posts/{post_id}/like", headers=headers)
    assert _data(resp) == {"liked": False, "likeCount": 0}


def test_like_post_not_found_404(client, auth_headers):
    headers, _ = auth_headers()
    assert client.post("/v1/api/posts/nope/like", headers=headers).status_code == 404


# ---------------------------------------------------------------- content-comments
def test_comments_create_list_count(client, auth_headers):
    headers, user = auth_headers()
    post_id = _data(_post(client, headers))["id"]
    resp = client.post("/v1/api/content-comments",
                       json={"contentId": post_id, "contentType": "post",
                             "text": "Hay quá"}, headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["userId"] == user.id
    resp = client.get("/v1/api/content-comments",
                      params={"contentId": post_id, "contentType": "post"},
                      headers=headers)
    assert resp.json()["meta"]["total"] == 1
    resp = client.get("/v1/api/content-comments/count",
                      params={"contentId": post_id, "contentType": "post"},
                      headers=headers)
    assert _data(resp) == {"count": 1}


def test_comments_missing_params_422(client, auth_headers):
    headers, _ = auth_headers()
    assert client.get("/v1/api/content-comments", headers=headers).status_code == 422
    resp = client.post("/v1/api/content-comments",
                       json={"contentId": "x", "contentType": "post", "text": "  "},
                       headers=headers)
    assert resp.status_code == 422  # bình luận trống


def test_comments_no_token_401(client):
    assert client.get("/v1/api/content-comments",
                      params={"contentId": "x", "contentType": "post"}).status_code == 401


# ---------------------------------------------------------------- reviews
def test_create_review_ok(client, auth_headers):
    headers, user = auth_headers()
    resp = _review(client, headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["userId"] == user.id
    assert _data(resp)["scores"] == {"overall": 5}


def test_create_review_bad_target_type_422(client, auth_headers):
    headers, _ = auth_headers()
    resp = _review(client, headers, targetType="trip")
    assert resp.status_code == 422


def test_reviews_list_place_booking_feed_me(client, auth_headers):
    headers, user = auth_headers()
    _review(client, headers)
    _review(client, headers, targetType="activity", targetId="booking-1")
    for path, total in (("/v1/api/reviews", 2),
                        ("/v1/api/reviews/places/place-1", 1),
                        ("/v1/api/reviews/activity-bookings/booking-1", 1),
                        ("/v1/api/reviews/feed", 2),
                        ("/v1/api/reviews/users/me", 2),
                        ("/v1/api/reviews/users/me/profile", 2)):
        resp = client.get(path, headers=headers)
        assert resp.status_code == 200, (path, resp.text)
        assert resp.json()["meta"]["total"] == total, path


def test_review_eligibility_after_checkin(client, auth_headers, places):
    headers, _ = auth_headers()
    resp = client.get("/v1/api/reviews/eligibility",
                      params={"targetId": "place-1", "targetType": "place"},
                      headers=headers)
    assert _data(resp) == {
        "eligible": False,
        "reason": "Bạn cần check-in hoặc đặt hoạt động trước",
    }
    _checkin(client, headers)
    resp = client.get("/v1/api/reviews/eligibility",
                      params={"targetId": "place-1", "targetType": "place"},
                      headers=headers)
    assert _data(resp)["eligible"] is True


def test_review_eligibility_missing_params_422(client, auth_headers):
    headers, _ = auth_headers()
    assert client.get("/v1/api/reviews/eligibility", headers=headers).status_code == 422


def test_review_helpful_counts(client, auth_headers):
    headers, _ = auth_headers()
    review_id = _data(_review(client, headers))["id"]
    resp = client.post(f"/v1/api/reviews/{review_id}/helpful", headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp) == {"helpful": True, "helpfulCount": 1}
    assert client.post(f"/v1/api/reviews/{review_id}/helpful",
                       headers=headers).status_code == 409


def test_review_helpful_not_found_404(client, auth_headers):
    headers, _ = auth_headers()
    assert client.post("/v1/api/reviews/nope/helpful", headers=headers).status_code == 404


# ---------------------------------------------------------------- city-stories
def test_city_stories_list_feed_detail_like(client, auth_headers, db):
    headers, _ = auth_headers()
    story = _story(db)
    _story(db, city="Đà Nẵng")
    resp = client.get("/v1/api/city-stories", params={"city": "Hà Nội"},
                      headers=headers)
    assert resp.status_code == 200, resp.text
    assert resp.json()["meta"]["total"] == 1
    resp = client.get("/v1/api/city-stories/feed", params={"city": "Hà Nội"},
                      headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)[0]["city"] == "Hà Nội"
    assert len(_data(resp)[0]["stories"]) == 1
    resp = client.get(f"/v1/api/city-stories/{story.id}", headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["title"] == "Phố cổ về đêm"
    resp = client.post(f"/v1/api/city-stories/{story.id}/like", headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp) == {"liked": True, "likeCount": 1}
    assert client.post(f"/v1/api/city-stories/{story.id}/like",
                       headers=headers).status_code == 409


def test_city_story_not_found_404(client, auth_headers):
    headers, _ = auth_headers()
    assert client.get("/v1/api/city-stories/nope", headers=headers).status_code == 404
    assert client.post("/v1/api/city-stories/nope/like", headers=headers).status_code == 404


# ---------------------------------------------------------------- following / moments
def test_follow_unfollow_and_moments(client, auth_headers, places):
    headers, me = auth_headers()
    headers2, other = auth_headers(username="other2", email="other2@example.com")
    _post(client, headers2)
    _checkin(client, headers2)
    resp = client.post(f"/v1/api/following/{other.id}", headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["followingId"] == other.id
    assert client.post(f"/v1/api/following/{other.id}", headers=headers).status_code == 409
    resp = client.get("/v1/api/following/moments", headers=headers)
    assert resp.status_code == 200, resp.text
    assert resp.json()["meta"]["total"] == 2
    resp = client.post("/v1/api/following/moments/read", headers=headers)
    assert _data(resp) == {"ok": True}
    resp = client.delete(f"/v1/api/following/{other.id}", headers=headers)
    assert _data(resp) == {"ok": True}
    resp = client.get("/v1/api/following/moments", headers=headers)
    assert resp.json()["meta"]["total"] == 0


def test_follow_self_400_and_unknown_404(client, auth_headers):
    headers, me = auth_headers()
    assert client.post(f"/v1/api/following/{me.id}", headers=headers).status_code == 400
    assert client.post("/v1/api/following/nope", headers=headers).status_code == 404
    assert client.delete("/v1/api/following/nope", headers=headers).status_code == 404


def test_moments_no_token_401(client):
    assert client.get("/v1/api/following/moments").status_code == 401


# ---------------------------------------------------------------- location-images
def test_location_images_list_and_upload(client, auth_headers):
    headers, user = auth_headers()
    files = {"file": ("hanoi.jpg", io.BytesIO(b"fake-image-bytes"), "image/jpeg")}
    resp = client.post("/v1/api/location-images",
                       data={"placeId": "place-1"}, files=files, headers=headers)
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["url"].startswith("/uploads/places/")
    assert data["placeId"] == "place-1"
    assert data["userId"] == user.id
    resp = client.get("/v1/api/location-images", params={"placeId": "place-1"},
                      headers=headers)
    assert resp.json()["meta"]["total"] == 1
    resp = client.get("/v1/api/location-images", params={"placeId": "other"},
                      headers=headers)
    assert resp.json()["meta"]["total"] == 0


def test_location_images_upload_no_token_401(client):
    files = {"file": ("hanoi.jpg", io.BytesIO(b"x"), "image/jpeg")}
    resp = client.post("/v1/api/location-images",
                       data={"placeId": "place-1"}, files=files)
    assert resp.status_code == 401


def test_location_images_upload_missing_file_422(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/location-images",
                       data={"placeId": "place-1"}, headers=headers)
    assert resp.status_code == 422
