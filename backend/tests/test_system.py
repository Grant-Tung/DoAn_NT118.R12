"""Test hệ thống: notifications, devices, files, goong, weather,
search, saved, events, meetups, contributions, place-edit-suggestions,
social-location, reports, public, ws.

Mỗi endpoint: ít nhất 1 test đường hạnh phúc + 1 test lỗi
(401/404/409/413/415/422). Chạy độc lập:
venv/bin/pytest tests/test_system.py -q
"""
import io

import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient
from fastapi.websockets import WebSocketDisconnect

import app.system_models  # noqa: F401  (đăng ký bảng hệ thống)
import app.commerce_ai_models  # noqa: F401  (đăng ký bảng activities/hotels)
import app.trips_places_models  # noqa: F401  (đăng ký bảng trips cho /public/trips/{id})
from app.commerce_ai_models import Activity, Hotel
from app.config import settings
from app.database import get_db
from app.notify import notify
from app.routers.system import routers
from app.system_models import Notification


@pytest.fixture()
def client(db):
    test_app = FastAPI()
    for r in routers:
        test_app.include_router(r)

    def _override_get_db():
        try:
            yield db
        finally:
            pass

    test_app.dependency_overrides[get_db] = _override_get_db
    return TestClient(test_app, raise_server_exceptions=False)


@pytest.fixture(autouse=True)
def _tmp_upload_dir(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "UPLOAD_DIR", str(tmp_path / "uploads"))


def _data(resp):
    return resp.json()["data"]


def _seed_notification(db, user, type_="general", title="T"):
    n = Notification(user_id=user.id, type=type_, title=title, body="b")
    db.add(n)
    db.commit()
    db.refresh(n)
    return n


def _token(auth_headers):
    headers, _user = auth_headers()
    return headers["Authorization"].split(" ", 1)[1]


# ---------------------------------------------------------------- notifications
def test_notifications_list_and_filter(client, db, auth_headers):
    headers, user = auth_headers()
    _seed_notification(db, user, "invite", "Mời vào trip")
    _seed_notification(db, user, "general", "Chào bạn")
    resp = client.get("/v1/api/notifications", headers=headers)
    assert resp.status_code == 200, resp.text
    assert resp.json()["meta"]["total"] == 2
    resp = client.get("/v1/api/notifications?type=invite", headers=headers)
    assert resp.status_code == 200, resp.text
    items = _data(resp)
    assert len(items) == 1 and items[0]["type"] == "invite"


def test_notifications_unauthorized(client):
    assert client.get("/v1/api/notifications").status_code == 401


def test_notifications_unread_count_and_read_all(client, db, auth_headers):
    headers, user = auth_headers()
    _seed_notification(db, user)
    _seed_notification(db, user)
    assert _data(client.get("/v1/api/notifications/unread-count", headers=headers))["count"] == 2
    resp = client.post("/v1/api/notifications/read-all", headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["ok"] is True
    assert _data(client.get("/v1/api/notifications/unread-count", headers=headers))["count"] == 0


def test_notifications_read_one_and_404(client, db, auth_headers):
    headers, user = auth_headers()
    n = _seed_notification(db, user)
    resp = client.post(f"/v1/api/notifications/{n.id}/read", headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(client.get("/v1/api/notifications/unread-count", headers=headers))["count"] == 0
    assert client.post("/v1/api/notifications/nope/read", headers=headers).status_code == 404


def test_notifications_devices_list(client, db, auth_headers):
    headers, user = auth_headers()
    client.post("/v1/api/devices/", json={"fcmToken": "tok1", "platform": "android"}, headers=headers)
    resp = client.get("/v1/api/notifications/devices", headers=headers)
    assert resp.status_code == 200, resp.text
    assert resp.json()["meta"]["total"] == 1


def test_notify_helper_creates_notification(db, make_user):
    """notify() (app/notify.py) import Notification từ module hệ thống."""
    user = make_user(username="n1", email="n1@example.com")
    item = notify(db, user.id, "invite", "Mời bạn", "vào trip", "trip", "t1")
    db.commit()
    assert item is not None
    assert db.query(Notification).filter(Notification.user_id == user.id).count() == 1


# ---------------------------------------------------------------- devices
def test_devices_register_and_dedup(client, auth_headers):
    headers, _ = auth_headers()
    payload = {"fcmToken": "abc", "platform": "ios"}
    r1 = client.post("/v1/api/devices/", json=payload, headers=headers)
    assert r1.status_code == 200, r1.text
    r2 = client.post("/v1/api/devices/", json=payload, headers=headers)
    assert r2.status_code == 200, r2.text
    assert _data(r1)["id"] == _data(r2)["id"]  # trùng token → trả bản ghi cũ


def test_devices_register_unauthorized(client):
    assert client.post("/v1/api/devices/", json={"fcmToken": "x", "platform": "android"}).status_code == 401


def test_devices_bad_platform_422(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/devices/", json={"fcmToken": "x", "platform": "windows"}, headers=headers)
    assert resp.status_code == 422, resp.text


def test_devices_delete_and_404(client, auth_headers):
    headers, _ = auth_headers()
    did = _data(client.post("/v1/api/devices/", json={"fcmToken": "del", "platform": "android"}, headers=headers))["id"]
    assert client.delete(f"/v1/api/devices/{did}", headers=headers).status_code == 200
    assert client.delete(f"/v1/api/devices/{did}", headers=headers).status_code == 404


# ---------------------------------------------------------------- files
def test_files_upload_ok(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post(
        "/v1/api/files/upload",
        files={"file": ("anh.png", io.BytesIO(b"fake-png"), "image/png")},
        headers=headers,
    )
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["url"].startswith("/uploads/") and data["fileId"]


def test_files_upload_unauthorized(client):
    resp = client.post("/v1/api/files/upload", files={"file": ("a.png", io.BytesIO(b"x"), "image/png")})
    assert resp.status_code == 401


def test_files_upload_too_large_413(client, auth_headers, monkeypatch):
    headers, _ = auth_headers()
    monkeypatch.setattr(settings, "MAX_UPLOAD_MB", 0)  # mọi file > 0 byte đều quá giới hạn
    resp = client.post(
        "/v1/api/files/upload",
        files={"file": ("a.png", io.BytesIO(b"x"), "image/png")},
        headers=headers,
    )
    assert resp.status_code == 413, resp.text


def test_files_upload_multiple(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post(
        "/v1/api/files/upload-multiple",
        files=[
            ("files[]", ("a.png", io.BytesIO(b"1"), "image/png")),
            ("files[]", ("b.png", io.BytesIO(b"2"), "image/png")),
        ],
        headers=headers,
    )
    assert resp.status_code == 200, resp.text
    assert len(_data(resp)) == 2


def test_files_upload_multiple_too_many(client, auth_headers):
    headers, _ = auth_headers()
    files = [("files[]", (f"{i}.png", io.BytesIO(b"x"), "image/png")) for i in range(11)]
    resp = client.post("/v1/api/files/upload-multiple", files=files, headers=headers)
    assert resp.status_code == 400, resp.text


def test_files_upload_audio_ok_and_415(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post(
        "/v1/api/files/upload-audio",
        files={"file": ("a.mp3", io.BytesIO(b"audio"), "audio/mpeg")},
        headers=headers,
    )
    assert resp.status_code == 200, resp.text
    resp = client.post(
        "/v1/api/files/upload-audio",
        files={"file": ("a.png", io.BytesIO(b"x"), "image/png")},
        headers=headers,
    )
    assert resp.status_code == 415, resp.text


# ---------------------------------------------------------------- goong (MOCK)
def test_goong_autocomplete_samples(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.get("/v1/api/goong/autocomplete?input=Hoàn Kiếm", headers=headers)
    assert resp.status_code == 200, resp.text
    items = _data(resp)
    assert len(items) == 3
    assert items[0]["name"] == "Hồ Hoàn Kiếm" and "placeId" in items[0]


def test_goong_autocomplete_unauthorized(client):
    assert client.get("/v1/api/goong/autocomplete?input=x").status_code == 401


def test_goong_geocode(client, auth_headers):
    headers, _ = auth_headers()
    data = _data(client.get("/v1/api/goong/geocode?address=Hoàn Kiếm", headers=headers))
    assert data["lat"] == 21.0278 and data["lng"] == 105.8342
    data = _data(client.get("/v1/api/goong/geocode?address=Đà Nẵng", headers=headers))
    assert data["lat"] == 21.0278 and "MOCK" in data["note"]


def test_goong_place_detail_sample_and_404(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.get("/v1/api/goong/place-detail?placeId=goong-sample-hoan-kiem", headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["name"] == "Hồ Hoàn Kiếm"
    assert client.get("/v1/api/goong/place-detail?placeId=khong-co", headers=headers).status_code == 404


# ---------------------------------------------------------------- weather (MOCK)
def test_weather_deterministic(client, auth_headers):
    headers, _ = auth_headers()
    r1 = client.get("/v1/api/weather?city=Hà Nội", headers=headers)
    r2 = client.get("/v1/api/weather?city=Hà Nội", headers=headers)
    assert r1.status_code == 200, r1.text
    assert _data(r1) == _data(r2)  # cùng city → cùng kết quả
    data = _data(r1)
    assert 25 <= data["temperature"] <= 35
    assert len(data["forecast"]) == 3
    assert data["alerts"] == [] and "aqi" in data["airQuality"]


def test_weather_latlon_and_missing_param(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.get("/v1/api/weather?lat=21.0278&lon=105.8342", headers=headers)
    assert resp.status_code == 200, resp.text
    assert client.get("/v1/api/weather", headers=headers).status_code == 422


# ---------------------------------------------------------------- search
def test_search_users_and_counts(client, auth_headers):
    headers, user = auth_headers(username="hanoifan", email="hn@example.com", display_name="Hà Nội Fan")
    resp = client.get("/v1/api/search?q=hanoi", headers=headers)
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["counts"] == {"places": 0, "posts": 0, "users": 1, "foods": 0}
    assert data["users"][0]["username"] == "hanoifan"


def test_search_unauthorized(client):
    assert client.get("/v1/api/search?q=x").status_code == 401


def test_search_pagination(client, auth_headers, db):
    """B6: GET /search trước đây không có phân trang (luôn trả tối đa 10
    kết quả/nhóm, param limit/skip bị bỏ qua). Nay hỗ trợ skip/limit cho
    từng nhóm (mặc định 10 như cũ, tối đa 50); gọi không kèm param vẫn
    trả đúng như cũ (tương thích ngược)."""
    from app.trips_places_models import Place

    headers, _ = auth_headers()
    db.add_all([
        Place(id=f"hue-{i}", name=f"Địa điểm Huế {i}", city="Huế",
              category="Điểm tham quan")
        for i in range(3)
    ])
    db.commit()
    # Mặc định: 3 places, meta totals = 3, limit mặc định 10
    resp = client.get("/v1/api/search?q=Huế", headers=headers)
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert [p["id"] for p in data["places"]] == ["hue-0", "hue-1", "hue-2"]
    assert data["counts"]["places"] == 3
    assert resp.json()["meta"] == {"skip": 0, "limit": 10,
                                    "totals": {"places": 3, "posts": 0, "users": 0, "foods": 0}}
    # limit=1: 1 item/trang, totals vẫn 3
    resp = client.get("/v1/api/search?q=Huế&limit=1", headers=headers)
    data = _data(resp)
    assert len(data["places"]) == 1 and data["places"][0]["id"] == "hue-0"
    assert resp.json()["meta"]["totals"]["places"] == 3
    # skip=1&limit=1: trang 2; skip=3: hết
    assert _data(client.get("/v1/api/search?q=Huế&skip=1&limit=1", headers=headers))["places"][0]["id"] == "hue-1"
    assert _data(client.get("/v1/api/search?q=Huế&skip=3&limit=1", headers=headers))["places"] == []
    # Giới hạn: limit > 50 / limit < 1 / skip âm -> 422
    assert client.get("/v1/api/search?q=Huế&limit=51", headers=headers).status_code == 422
    assert client.get("/v1/api/search?q=Huế&limit=0", headers=headers).status_code == 422
    assert client.get("/v1/api/search?q=Huế&skip=-1", headers=headers).status_code == 422


# ---------------------------------------------------------------- saved-places
def _save_place(client, headers, place_id="place-1", **kw):
    payload = {"placeId": place_id}
    payload.update(kw)
    return client.post("/v1/api/saved-places", json=payload, headers=headers)


def test_saved_places_flow(client, auth_headers):
    headers, _ = auth_headers()
    cat = _data(client.post("/v1/api/saved-categories", json={"name": "Muốn đến"}, headers=headers))
    resp = _save_place(client, headers, category_id=cat["id"], note="đẹp")
    assert resp.status_code == 200, resp.text
    saved = _data(resp)
    assert saved["placeId"] == "place-1" and saved["note"] == "đẹp"
    # trùng → 409
    assert _save_place(client, headers).status_code == 409
    # overview + recent + detail
    assert _data(client.get("/v1/api/saved-places/overview", headers=headers))["total"] == 1
    assert _data(client.get("/v1/api/saved-places/recent", headers=headers))[0]["placeId"] == "place-1"
    resp = client.get(f"/v1/api/saved-places/places/{saved['id']}", headers=headers)
    assert resp.status_code == 200, resp.text
    assert client.get("/v1/api/saved-places/places/nope", headers=headers).status_code == 404
    # remove + remove lại → 404
    assert client.post("/v1/api/saved-places/remove", json={"placeId": "place-1"}, headers=headers).status_code == 200
    assert client.post("/v1/api/saved-places/remove", json={"placeId": "place-1"}, headers=headers).status_code == 404


def test_saved_places_bad_category_404(client, auth_headers):
    headers, _ = auth_headers()
    resp = _save_place(client, headers, category_id="nope")
    assert resp.status_code == 404, resp.text


def test_saved_places_unauthorized(client):
    assert client.get("/v1/api/saved-places/overview").status_code == 401
    assert client.post("/v1/api/saved-places", json={"placeId": "x"}).status_code == 401


# ---------------------------------------------------------------- saved-posts
def test_saved_posts_flow(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/saved-posts", json={"postId": "post-1"}, headers=headers)
    assert resp.status_code == 200, resp.text
    saved = _data(resp)
    assert client.post("/v1/api/saved-posts", json={"postId": "post-1"}, headers=headers).status_code == 409
    assert _data(client.get("/v1/api/saved-posts", headers=headers))[0]["postId"] == "post-1"
    assert client.delete(f"/v1/api/saved-posts/{saved['id']}", headers=headers).status_code == 200
    assert client.delete(f"/v1/api/saved-posts/{saved['id']}", headers=headers).status_code == 404


# ---------------------------------------------------------------- saved-categories
def test_saved_categories_flow(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/saved-categories", json={"name": "Đã đến"}, headers=headers)
    assert resp.status_code == 200, resp.text
    assert client.post("/v1/api/saved-categories", json={"name": "Đã đến"}, headers=headers).status_code == 409
    items = _data(client.get("/v1/api/saved-categories", headers=headers))
    assert len(items) == 1 and items[0]["name"] == "Đã đến"
    assert client.post("/v1/api/saved-categories", json={"name": ""}, headers=headers).status_code == 422


# ---------------------------------------------------------------- events
def _make_event(client, headers, **kw):
    payload = {
        "title": "Hội chợ",
        "description": "Vui",
        "city": "Hà Nội",
        "startTime": "2026-12-20T09:00:00Z",
        "endTime": "2026-12-20T12:00:00Z",
    }
    payload.update(kw)
    return client.post("/v1/api/events", json=payload, headers=headers)


def test_events_flow(client, auth_headers):
    headers, _ = auth_headers()
    resp = _make_event(client, headers)
    assert resp.status_code == 200, resp.text
    event = _data(resp)
    assert event["title"] == "Hội chợ" and event["city"] == "Hà Nội"
    # list + filter city + detail + mine
    assert _data(client.get("/v1/api/events?city=Hà Nội", headers=headers))[0]["id"] == event["id"]
    assert _data(client.get("/v1/api/events?city=Đà Nẵng", headers=headers)) == []
    detail = _data(client.get(f"/v1/api/events/{event['id']}", headers=headers))
    assert detail["event"]["id"] == event["id"] and detail["attendees"] == []
    assert _data(client.get("/v1/api/events/mine", headers=headers))[0]["id"] == event["id"]
    # attend (Bổ sung) + upsert status
    r = client.post(f"/v1/api/events/{event['id']}/attend", json={"status": "going"}, headers=headers)
    assert r.status_code == 200, r.text
    r = client.post(f"/v1/api/events/{event['id']}/attend", json={"status": "interested"}, headers=headers)
    assert _data(r)["status"] == "interested"
    assert client.get(f"/v1/api/events/khong-co", headers=headers).status_code == 404
    assert client.post("/v1/api/events/khong-co/attend", json={"status": "going"}, headers=headers).status_code == 404


def test_events_validation_422(client, auth_headers):
    headers, _ = auth_headers()
    resp = _make_event(client, headers, startTime="2026-12-20T12:00:00Z", endTime="2026-12-20T09:00:00Z")
    assert resp.status_code == 422, resp.text
    resp = _make_event(client, headers, title="")
    assert resp.status_code == 422, resp.text


def test_events_attendee_count(client, auth_headers):
    """B1: EventOut phải trả attendeeCount (đếm từ bảng event_attendees,
    0 nếu chưa có ai) — client events_models.dart đã parse sẵn field này
    nhưng server trước đây không trả nên card list không hiện số."""
    headers, _ = auth_headers()
    event = _data(_make_event(client, headers))
    assert event["attendeeCount"] == 0  # lúc tạo chưa có ai tham gia
    # list / mine / public đều 0
    assert _data(client.get("/v1/api/events", headers=headers))[0]["attendeeCount"] == 0
    assert _data(client.get("/v1/api/events/mine", headers=headers))[0]["attendeeCount"] == 0
    assert _data(client.get("/v1/api/public/events"))[0]["attendeeCount"] == 0
    assert _data(client.get(f"/v1/api/public/events/{event['id']}"))["attendeeCount"] == 0
    detail = _data(client.get(f"/v1/api/events/{event['id']}", headers=headers))
    assert detail["event"]["attendeeCount"] == 0 and detail["attendees"] == []
    # 2 người khác tham gia -> đếm 2 ở mọi đường trả EventOut
    h2, _ = auth_headers(username="ev2", email="ev2@example.com")
    h3, _ = auth_headers(username="ev3", email="ev3@example.com")
    assert client.post(f"/v1/api/events/{event['id']}/attend", json={"status": "going"}, headers=h2).status_code == 200
    assert client.post(f"/v1/api/events/{event['id']}/attend", json={"status": "interested"}, headers=h3).status_code == 200
    assert _data(client.get("/v1/api/events", headers=headers))[0]["attendeeCount"] == 2
    assert _data(client.get("/v1/api/events/mine", headers=h2))[0]["attendeeCount"] == 2
    assert _data(client.get("/v1/api/public/events"))[0]["attendeeCount"] == 2
    assert _data(client.get(f"/v1/api/public/events/{event['id']}"))["attendeeCount"] == 2
    detail = _data(client.get(f"/v1/api/events/{event['id']}", headers=headers))
    assert detail["event"]["attendeeCount"] == 2
    assert len(detail["attendees"]) == 2
    # Tham gia lại (đổi trạng thái) không tăng số đếm (unique event+user)
    assert client.post(f"/v1/api/events/{event['id']}/attend", json={"status": "going"}, headers=h2).status_code == 200
    assert _data(client.get("/v1/api/events", headers=headers))[0]["attendeeCount"] == 2


# ---------------------------------------------------------------- meetups
def _make_meetup(client, headers, **kw):
    payload = {"title": "Cà phê", "description": "", "lat": 21.0278, "lng": 105.8342, "time": "2026-12-20T09:00:00Z"}
    payload.update(kw)
    return client.post("/v1/api/meetups", json=payload, headers=headers)


def test_meetups_flow_and_context(client, auth_headers):
    headers, _ = auth_headers()
    resp = _make_meetup(client, headers)
    assert resp.status_code == 200, resp.text
    meetup = _data(resp)
    assert _data(client.get("/v1/api/meetups", headers=headers))[0]["id"] == meetup["id"]
    assert _data(client.get("/v1/api/meetups/mine", headers=headers))[0]["id"] == meetup["id"]
    ctx = _data(client.get("/v1/api/meetups/context?lat=21.0278&lon=105.8342", headers=headers))
    assert ctx["nearby"][0]["distanceKm"] == 0.0
    assert "suggestedTime" in ctx


def test_meetups_unauthorized(client):
    assert client.get("/v1/api/meetups").status_code == 401
    assert client.post("/v1/api/meetups", json={}).status_code == 401


# ---------------------------------------------------------------- contributions
def test_contributions_flow(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/contributions", json={"mapsUrl": "https://maps.google.com/?q=abc", "placeId": "p1"}, headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["status"] == "pending"
    check = _data(client.get("/v1/api/contributions/check?mapsUrl=https://maps.google.com/?q=abc", headers=headers))
    assert check["exists"] is True and check["placeId"] == "p1"
    check = _data(client.get("/v1/api/contributions/check?mapsUrl=https://maps.google.com/?q=zzz", headers=headers))
    assert check["exists"] is False
    assert len(_data(client.get("/v1/api/contributions/me", headers=headers))) == 1
    assert len(_data(client.get("/v1/api/contributions/me/places", headers=headers))) == 1
    assert len(_data(client.get("/v1/api/contributions/places/p1", headers=headers))) == 1
    assert len(_data(client.get("/v1/api/contributions", headers=headers))) == 1


def test_contributions_unauthorized(client):
    assert client.get("/v1/api/contributions/me").status_code == 401


# ---------------------------------------------------------------- place-edit-suggestions
def test_place_edits_flow(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post(
        "/v1/api/place-edit-suggestions/",
        json={"placeId": "p1", "field": "name", "suggestedValue": "Hồ Gươm"},
        headers=headers,
    )
    assert resp.status_code == 200, resp.text
    assert _data(resp)["status"] == "pending"
    items = _data(client.get("/v1/api/place-edit-suggestions/me", headers=headers))
    assert len(items) == 1 and items[0]["suggestedValue"] == "Hồ Gươm"
    assert client.post("/v1/api/place-edit-suggestions/", json={"placeId": "p1"}, headers=headers).status_code == 422


# ---------------------------------------------------------------- social-location (MOCK)
def test_social_location_flow(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/social-location/jobs/", json={"url": "https://tiktok.com/@x/video/1"}, headers=headers)
    assert resp.status_code == 200, resp.text
    job = _data(resp)
    assert job["status"] == "done" and job["candidates"] == []
    items = _data(client.get("/v1/api/social-location/jobs/me", headers=headers))
    assert len(items) == 1 and items[0]["status"] == "done"


# ---------------------------------------------------------------- reports
def test_reports_ok_and_422(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/reports", json={"targetType": "post", "targetId": "p1", "reason": "spam"}, headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["ok"] is True
    assert client.post("/v1/api/reports", json={"targetType": "post"}, headers=headers).status_code == 422
    assert client.post("/v1/api/reports", json={"targetType": "post", "targetId": "p1", "reason": "x"}).status_code == 401


# ---------------------------------------------------------------- public (không cần token)
def test_public_configs_no_token(client):
    resp = client.get("/v1/api/public/configs")
    assert resp.status_code == 200, resp.text
    assert _data(resp)["minVersion"] == "1.0.0" and _data(resp)["announcement"] is None


def test_public_geo_and_province(client):
    resp = client.get("/v1/api/public/geo")
    assert resp.status_code == 200, resp.text
    names = [p["name"] for p in _data(resp)["provinces"]]
    assert "Hà Nội" in names and "TP. Hồ Chí Minh" in names
    assert _data(client.get("/v1/api/public/geo/provinces/hn"))["name"] == "Hà Nội"
    assert client.get("/v1/api/public/geo/provinces/xx").status_code == 404
    ward = _data(client.get("/v1/api/public/geo/wards/at?lat=21.03&lon=105.85"))
    assert ward["name"] == "Phường Hàng Trống"


def test_public_events_no_token(client, auth_headers):
    headers, _ = auth_headers()
    event = _data(_make_event(client, headers))
    resp = client.get("/v1/api/public/events")
    assert resp.status_code == 200, resp.text
    assert _data(resp)[0]["id"] == event["id"]
    assert client.get(f"/v1/api/public/events/{event['id']}").status_code == 200
    assert client.get("/v1/api/public/events/khong-co").status_code == 404


def test_public_hotels_activities_defensive(client):
    # Bảng module tiện ích chưa tồn tại → [] / 404 kèm note, vẫn 200/404 đúng nghĩa
    assert _data(client.get("/v1/api/public/hotels")) == []
    assert client.get("/v1/api/public/hotels/abc").status_code == 404
    assert _data(client.get("/v1/api/public/marketplace-activities")) == []
    assert client.get("/v1/api/public/marketplace-activities/abc").status_code == 404
    assert client.get("/v1/api/public/marketplace-activities/packages/abc").status_code == 404


def test_public_marketplace_activities_returns_price_minor_camelcase(client, db):
    """Hồi quy báo cáo §6.2-9: list/detail phải trả priceMinor (camelCase)
    để Flutter đọc đúng giá — trước đây chỉ có price_minor nên app hiện
    0đ. Key snake_case cũ giữ nguyên."""
    db.add(Activity(title="Thang Long Water Puppet Show Ticket", city="Hà Nội",
                    price_minor=119802, rating=4.5, review_count=3300))
    db.add(Hotel(name="Khách sạn mẫu", city="Hà Nội", price_minor=285000))
    db.commit()
    items = _data(client.get("/v1/api/public/marketplace-activities"))
    assert len(items) == 1
    assert items[0]["priceMinor"] == 119802
    assert items[0]["price_minor"] == 119802  # key cũ giữ nguyên
    assert items[0]["reviewCount"] == 3300
    detail = _data(client.get(
        f"/v1/api/public/marketplace-activities/{items[0]['id']}"))
    assert detail["priceMinor"] == 119802
    hotels = _data(client.get("/v1/api/public/hotels"))
    assert len(hotels) == 1
    assert hotels[0]["priceMinor"] == 285000
    assert hotels[0]["price_minor"] == 285000


def test_public_marketplace_activities_pagination(client, db):
    """B6: GET /public/marketplace-activities ĐÃ hỗ trợ skip/limit qua
    dependency pagination chung (mặc định 20, tối đa 100) — test này chỉ
    chứng minh hành vi đó; gọi không kèm param vẫn trả đủ danh sách."""
    for i in range(3):
        db.add(Activity(title=f"Tour {i}", city="Hà Nội", price_minor=100000 + i))
    db.commit()
    resp = client.get("/v1/api/public/marketplace-activities")
    assert resp.status_code == 200, resp.text
    assert len(_data(resp)) == 3
    assert resp.json()["meta"] == {"total": 3, "skip": 0, "limit": 20, "note": None}
    resp = client.get("/v1/api/public/marketplace-activities?skip=0&limit=1")
    assert len(_data(resp)) == 1
    assert resp.json()["meta"]["total"] == 3
    assert resp.json()["meta"]["limit"] == 1
    resp = client.get("/v1/api/public/marketplace-activities?skip=2&limit=1")
    assert len(_data(resp)) == 1
    assert _data(resp)[0]["title"] == "Tour 2"
    assert _data(client.get("/v1/api/public/marketplace-activities?skip=3&limit=1")) == []
    # limit vượt trần chung bị kẹp về 100 (không 422), vẫn trả đủ 3 item
    resp = client.get("/v1/api/public/marketplace-activities?limit=999")
    assert resp.json()["meta"]["limit"] == 100
    assert len(_data(resp)) == 3


def test_public_music_tracks(client):
    resp = client.get("/v1/api/public/music-tracks")
    assert resp.status_code == 200, resp.text
    assert len(_data(resp)["tracks"]) == 3


def test_public_trips_defensive_404(client):
    assert client.get("/v1/api/public/trips/abc").status_code == 404
    assert _data(client.get("/v1/api/public/trips/search?q=ha-noi")) == []


def test_public_trip_detail_full(client, db, auth_headers):
    from datetime import date

    from app.trips_places_models import Trip, TripDestination, TripMember

    _headers, owner = auth_headers()
    trip = Trip(
        title="Huế 3N2D", owner_id=owner.id,
        start_date=date(2026, 11, 13), end_date=date(2026, 11, 15),
        budget_minor=9868104, status="done", visibility="public",
        invite_code="HUE3N2",
    )
    db.add(trip)
    db.flush()
    db.add(TripMember(trip_id=trip.id, user_id=owner.id, role="owner"))
    db.add(TripDestination(
        trip_id=trip.id, place_id=None, name="Chùa Thiên Mụ",
        day_index=1, order_index=0, start_time="17:00", price_minor=364000,
    ))
    db.commit()
    # Không cần đăng nhập (endpoint public) mà vẫn trả chi tiết đầy đủ.
    resp = client.get(f"/v1/api/public/trips/{trip.id}")
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["title"] == "Huế 3N2D"
    assert data["destinations"][0]["name"] == "Chùa Thiên Mụ"
    assert data["destinations"][0]["priceMinor"] == 364000
    assert len(data["members"]) == 1
    assert "stats" in data and "coverImage" in data
    # Trip riêng tư -> 403, không lộ chi tiết.
    trip.visibility = "private"
    db.commit()
    assert client.get(f"/v1/api/public/trips/{trip.id}").status_code == 403


def test_public_user_profile(client, auth_headers):
    _headers, user = auth_headers()
    resp = client.get(f"/v1/api/public/users/{user.id}")
    assert resp.status_code == 200, resp.text
    assert _data(resp)["username"] == user.username
    assert client.get("/v1/api/public/users/khong-co").status_code == 404


# ---------------------------------------------------------------- websocket
def test_ws_invalid_token_closed(client):
    with pytest.raises(WebSocketDisconnect) as exc:
        with client.websocket_connect("/v1/api/ws?token=sai"):
            pass
    assert exc.value.code == 4401


def test_ws_no_token_closed(client):
    with pytest.raises(WebSocketDisconnect) as exc:
        with client.websocket_connect("/v1/api/ws"):
            pass
    assert exc.value.code == 4401


def test_ws_ping_pong_and_echo(client, auth_headers):
    token = _token(auth_headers)
    with client.websocket_connect(f"/v1/api/ws?token={token}") as ws:
        ws.send_json({"type": "ping"})
        assert ws.receive_json() == {"type": "pong"}
        ws.send_json({"type": "hello", "x": 1})
        msg = ws.receive_json()
        assert msg["type"] == "echo" and msg["data"] == {"type": "hello", "x": 1}


def test_public_trips_search_pagination(client, db):
    """Đợt 3: GET /public/trips/search trước đây bỏ qua limit (trả mọi
    kết quả khớp). Nay hỗ trợ skip/limit theo mẫu GET /search (mặc định
    10, tối đa 50, vượt -> 422); meta.total = tổng số khớp, không kèm
    param vẫn trả đúng như cũ (tương thích ngược)."""
    from datetime import date

    from app.trips_places_models import Trip

    for i in range(3):
        db.add(Trip(
            title=f"Hà Nội {i}", owner_id="owner-1",
            start_date=date(2026, 11, 1), end_date=date(2026, 11, 2),
            budget_minor=1000000, status="done", visibility="public",
            invite_code=f"HN{i}",
        ))
    # Trip private khớp từ khóa nhưng không được trả.
    db.add(Trip(
        title="Hà Nội riêng tư", owner_id="owner-1",
        start_date=date(2026, 11, 1), end_date=date(2026, 11, 2),
        budget_minor=1000000, status="done", visibility="private",
        invite_code="HNPRIV",
    ))
    db.commit()
    # Mặc định: đủ 3 trip public, meta.total = 3, limit mặc định 10.
    resp = client.get("/v1/api/public/trips/search?q=Hà Nội")
    assert resp.status_code == 200, resp.text
    assert len(_data(resp)) == 3
    assert resp.json()["meta"] == {
        "total": 3, "skip": 0, "limit": 10, "note": None}
    # limit=1: 1 item/trang, total vẫn 3; skip=1: trang 2; skip=3: hết.
    resp = client.get("/v1/api/public/trips/search?q=Hà Nội&limit=1")
    assert len(_data(resp)) == 1
    assert resp.json()["meta"]["total"] == 3
    assert _data(client.get(
        "/v1/api/public/trips/search?q=Hà Nội&skip=1&limit=1"))[0]["title"] == "Hà Nội 1"
    assert _data(client.get(
        "/v1/api/public/trips/search?q=Hà Nội&skip=3&limit=1")) == []
    # Giới hạn: limit > 50 / limit < 1 / skip âm -> 422.
    assert client.get(
        "/v1/api/public/trips/search?q=Hà Nội&limit=51").status_code == 422
    assert client.get(
        "/v1/api/public/trips/search?q=Hà Nội&limit=0").status_code == 422
    assert client.get(
        "/v1/api/public/trips/search?q=Hà Nội&skip=-1").status_code == 422
