"""Test module chuyến đi: trips + places + foods + routes.

Mỗi endpoint: ít nhất 1 test đường hạnh phúc + 1 test lỗi
(401/402/403/404/409/422).
Chạy độc lập: venv/bin/pytest tests/test_trips_places.py -q
"""
import pytest

from app import trips_places_models  # noqa: F401  (đăng ký bảng module chuyến đi)
from app.economy_models import StarWallet
from app.routers.trips_places import (
    router_foods,
    router_places,
    router_routes,
    router_trips,
)
from app.trips_places_models import Food, Place, Trip
from tests.conftest import build_client


@pytest.fixture()
def trips_client(db):
    return build_client(router_trips, db)


@pytest.fixture()
def places_client(db):
    return build_client(router_places, db)


@pytest.fixture()
def foods_client(db):
    return build_client(router_foods, db)


@pytest.fixture()
def routes_client(db):
    return build_client(router_routes, db)


def _data(resp):
    return resp.json()["data"]


def _give_stars(db, user, amount):
    wallet = db.get(StarWallet, user.id)
    if wallet is None:
        wallet = StarWallet(user_id=user.id, balance=amount)
        db.add(wallet)
    else:
        wallet.balance = amount
    db.commit()


def _seed_place(db, **overrides):
    place = Place(
        name=overrides.pop("name", "Hồ Hoàn Kiếm"),
        original_name=overrides.pop("original_name", "Hồ Gươm"),
        address=overrides.pop("address", "Hà Nội"),
        city=overrides.pop("city", "Hà Nội"),
        category=overrides.pop("category", "Điểm tham quan"),
        sub_type=overrides.pop("sub_type", "Hồ"),
        rating=overrides.pop("rating", 4.8),
        review_count=overrides.pop("review_count", 1200),
        lat=overrides.pop("lat", 21.0285),
        lng=overrides.pop("lng", 105.8542),
        description=overrides.pop("description", "Hồ trung tâm Hà Nội"),
        images='["https://example.com/ho.jpg"]',
    )
    for key, value in overrides.items():
        setattr(place, key, value)
    db.add(place)
    db.commit()
    db.refresh(place)
    return place


def _seed_food(db, **overrides):
    food = Food(
        name=overrides.pop("name", "Phở bò"),
        city=overrides.pop("city", "Hà Nội"),
        description=overrides.pop("description", "Phở truyền thống"),
        ingredients='["bánh phở", "thịt bò", "hành"]',
        how_to_eat=overrides.pop("how_to_eat", "Ăn nóng với chanh ớt"),
        variations='{"miền Bắc": "nước trong", "miền Nam": "ngọt hơn"}',
        suggested_places='["Phở Thìn"]',
        rating=overrides.pop("rating", 4.9),
        review_count=overrides.pop("review_count", 800),
    )
    for key, value in overrides.items():
        setattr(food, key, value)
    db.add(food)
    db.commit()
    db.refresh(food)
    return food


def _create_trip(trips_client, headers, db, user, **overrides):
    """Tạo trip qua API (cấp 100 sao trước để đủ phí 10 sao)."""
    _give_stars(db, user, 100)
    payload = {
        "title": "Hà Nội 3 ngày",
        "destinations": [{"name": "Hồ Hoàn Kiếm", "dayIndex": 1, "orderIndex": 0}],
        "startDate": "2026-12-20",
        "endDate": "2026-12-22",
        "budget": 5000000,
    }
    payload.update(overrides)
    resp = trips_client.post("/v1/api/trips", json=payload, headers=headers)
    assert resp.status_code == 200, resp.text
    return _data(resp)


# ---------------------------------------------------------------- trips: list
def test_list_trips_empty_ok(trips_client, auth_headers):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    resp = trips_client.get("/v1/api/trips", headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp) == []
    assert resp.json()["meta"]["total"] == 0


def test_list_trips_401(trips_client):
    assert trips_client.get("/v1/api/trips").status_code == 401


def test_list_trips_status_filter(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    resp = trips_client.patch(
        f"/v1/api/trips/{trip['id']}", json={"status": "done"}, headers=headers
    )
    assert resp.status_code == 200, resp.text
    assert _data(trips_client.get("/v1/api/trips?status=done", headers=headers))[0]["id"] == trip["id"]
    assert _data(trips_client.get("/v1/api/trips?status=upcoming", headers=headers)) == []


def test_list_trips_bad_status_422(trips_client, auth_headers):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    assert trips_client.get("/v1/api/trips?status=x", headers=headers).status_code == 422


# ---------------------------------------------------------------- trips: create
def test_create_trip_ok_deducts_10_stars(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    assert trip["title"] == "Hà Nội 3 ngày"
    assert len(trip["inviteCode"]) == 6
    assert trip["inviteCode"].isalnum() and trip["inviteCode"].isupper()
    assert trip["destinations"][0]["name"] == "Hồ Hoàn Kiếm"
    assert trip["members"][0]["role"] == "owner"
    assert trip["members"][0]["userId"] == user.id
    assert trip["stats"]["memberCount"] == 1
    assert trip["stats"]["destinationCount"] == 1
    assert db.get(StarWallet, user.id).balance == 90  # 100 - 10


def test_create_trip_insufficient_stars_402(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    _give_stars(db, user, 5)
    resp = trips_client.post("/v1/api/trips", json={
        "title": "Trip nghèo sao", "startDate": "2026-12-20",
        "endDate": "2026-12-22",
    }, headers=headers)
    assert resp.status_code == 402, resp.text
    assert db.query(Trip).count() == 0  # không tạo trip nào
    assert db.get(StarWallet, user.id).balance == 5  # không trừ gì


def test_create_trip_no_wallet_402(trips_client, auth_headers):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    resp = trips_client.post("/v1/api/trips", json={
        "title": "Trip không ví", "startDate": "2026-12-20",
        "endDate": "2026-12-22",
    }, headers=headers)
    assert resp.status_code == 402


def test_create_trip_401(trips_client):
    resp = trips_client.post("/v1/api/trips", json={"title": "X"})
    assert resp.status_code == 401


def test_create_trip_missing_title_422(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    _give_stars(db, user, 100)
    resp = trips_client.post("/v1/api/trips", json={
        "startDate": "2026-12-20", "endDate": "2026-12-22",
    }, headers=headers)
    assert resp.status_code == 422


def test_create_trip_end_before_start_422(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    _give_stars(db, user, 100)
    resp = trips_client.post("/v1/api/trips", json={
        "title": "Ngược ngày", "startDate": "2026-12-22",
        "endDate": "2026-12-20",
    }, headers=headers)
    assert resp.status_code == 422


def test_create_trip_unknown_place_404(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    _give_stars(db, user, 100)
    resp = trips_client.post("/v1/api/trips", json={
        "title": "Trip lỗi", "destinations": [{"placeId": "khong-co"}],
    }, headers=headers)
    assert resp.status_code == 404


# ---------------------------------------------------------------- trips: detail
def test_get_trip_ok_with_stats(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    place = _seed_place(db)
    trip = _create_trip(trips_client, headers, db, user, destinations=[
        {"placeId": place.id, "dayIndex": 1, "orderIndex": 0, "priceMinor": 150000},
        {"name": "Phố cổ", "dayIndex": 1, "orderIndex": 1, "priceMinor": 50000},
    ])
    resp = trips_client.get(f"/v1/api/trips/{trip['id']}", headers=headers)
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["stats"]["destinationCount"] == 2
    assert data["stats"]["totalCost"] == 200000
    assert data["destinations"][0]["placeId"] == place.id


def test_get_trip_404(trips_client, auth_headers):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    assert trips_client.get("/v1/api/trips/khong-co", headers=headers).status_code == 404


def test_get_trip_cover_image_from_first_destination_with_image(
        trips_client, places_client, auth_headers, db):
    """Hồi quy báo cáo §4: trip detail phải trả coverImage = ảnh của
    điểm đến đầu tiên có ảnh (điểm đầu không có ảnh thì xét điểm sau);
    place detail cũng có coverImage = ảnh đầu tiên trong images."""
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    no_image = _seed_place(db, name="Sân bay", images="[]")
    with_image = _seed_place(db, name="Chùa Thiên Mụ",
                             images='["assets/images/places/hue_temple.jpg"]')
    trip = _create_trip(trips_client, headers, db, user, destinations=[
        {"placeId": no_image.id, "dayIndex": 1, "orderIndex": 0},
        {"placeId": with_image.id, "dayIndex": 1, "orderIndex": 1},
    ])
    data = _data(trips_client.get(f"/v1/api/trips/{trip['id']}", headers=headers))
    assert data["coverImage"] == "assets/images/places/hue_temple.jpg"
    place = _data(places_client.get(f"/v1/api/places/{with_image.id}",
                                    headers=headers))
    assert place["coverImage"] == "assets/images/places/hue_temple.jpg"
    assert place["images"] == ["assets/images/places/hue_temple.jpg"]
    place2 = _data(places_client.get(f"/v1/api/places/{no_image.id}",
                                     headers=headers))
    assert place2["coverImage"] is None


def test_get_trip_cover_image_none_without_images(
        trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    trip = _create_trip(trips_client, headers, db, user, destinations=[
        {"name": "Điểm không ảnh", "dayIndex": 1, "orderIndex": 0},
    ])
    data = _data(trips_client.get(f"/v1/api/trips/{trip['id']}", headers=headers))
    assert data["coverImage"] is None


def test_get_trip_private_forbidden_for_stranger(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    headers2, _ = auth_headers(username="u2", email="u2@ex.com")
    assert trips_client.get(f"/v1/api/trips/{trip['id']}", headers=headers2).status_code == 403


def test_get_trip_public_viewable_by_stranger(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    trip = _create_trip(trips_client, headers, db, user, visibility="public")
    headers2, _ = auth_headers(username="u2", email="u2@ex.com")
    resp = trips_client.get(f"/v1/api/trips/{trip['id']}", headers=headers2)
    assert resp.status_code == 200, resp.text


def test_get_trip_401(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    assert trips_client.get(f"/v1/api/trips/{trip['id']}").status_code == 401


# ---------------------------------------------------------------- trips: update/delete
def test_update_trip_owner_ok(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    resp = trips_client.patch(
        f"/v1/api/trips/{trip['id']}",
        json={"title": "Hà Nội mới", "status": "ongoing"},
        headers=headers,
    )
    assert resp.status_code == 200, resp.text
    assert _data(resp)["title"] == "Hà Nội mới"
    assert _data(resp)["status"] == "ongoing"


def test_update_trip_member_forbidden(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    headers2, user2 = auth_headers(username="u2", email="u2@ex.com")
    # u2 vào trip bằng mã mời -> role member
    assert trips_client.post("/v1/api/trips/join-by-code",
                             json={"code": trip["inviteCode"]}, headers=headers2).status_code == 200
    resp = trips_client.patch(
        f"/v1/api/trips/{trip['id']}", json={"title": "Đổi trộm"}, headers=headers2
    )
    assert resp.status_code == 403


def test_update_trip_stranger_forbidden(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    headers2, _ = auth_headers(username="u2", email="u2@ex.com")
    assert trips_client.patch(
        f"/v1/api/trips/{trip['id']}", json={"title": "Đổi trộm"}, headers=headers2
    ).status_code == 403


def test_update_trip_404(trips_client, auth_headers):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    assert trips_client.patch("/v1/api/trips/khong-co", json={"title": "X"},
                             headers=headers).status_code == 404


def test_update_trip_bad_status_422(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    assert trips_client.patch(
        f"/v1/api/trips/{trip['id']}", json={"status": "x"}, headers=headers
    ).status_code == 422


def test_delete_trip_owner_ok(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    resp = trips_client.delete(f"/v1/api/trips/{trip['id']}", headers=headers)
    assert resp.status_code == 200, resp.text
    assert trips_client.get(f"/v1/api/trips/{trip['id']}", headers=headers).status_code == 404


def test_delete_trip_member_forbidden(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    headers2, _ = auth_headers(username="u2", email="u2@ex.com")
    trips_client.post("/v1/api/trips/join-by-code",
                      json={"code": trip["inviteCode"]}, headers=headers2)
    assert trips_client.delete(f"/v1/api/trips/{trip['id']}", headers=headers2).status_code == 403


def test_delete_trip_404(trips_client, auth_headers):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    assert trips_client.delete("/v1/api/trips/khong-co", headers=headers).status_code == 404


# ---------------------------------------------------------------- trips: following
def test_following_trips_empty_without_follows_table(trips_client, auth_headers, db):
    """Khi chạy độc lập module chuyến đi (chưa có bảng follows): trả [] kèm note.
    Khi chạy full suite (bảng follows đã tồn tại): kiểm tra trip của người
    đang theo dõi xuất hiện."""
    import uuid

    from app.database import Base

    headers, me = auth_headers(username="u1", email="u1@ex.com")
    table = Base.metadata.tables.get("follows")
    if table is None:
        resp = trips_client.get("/v1/api/trips/following", headers=headers)
        assert resp.status_code == 200, resp.text
        assert _data(resp) == []
        assert "follows" in resp.json()["meta"]["note"]
        return
    headers2, other = auth_headers(username="u2", email="u2@ex.com")
    db.execute(table.insert().values(
        id=uuid.uuid4().hex, follower_id=me.id, following_id=other.id,
    ))
    db.commit()
    trip = _create_trip(trips_client, headers2, db, other)
    resp = trips_client.get("/v1/api/trips/following", headers=headers)
    assert resp.status_code == 200, resp.text
    assert [t["id"] for t in _data(resp)] == [trip["id"]]


def test_following_trips_401(trips_client):
    assert trips_client.get("/v1/api/trips/following").status_code == 401


# ---------------------------------------------------------------- trips: join-by-code
def test_join_by_code_ok(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    headers2, user2 = auth_headers(username="u2", email="u2@ex.com")
    resp = trips_client.post("/v1/api/trips/join-by-code",
                             json={"code": trip["inviteCode"].lower()},
                             headers=headers2)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["stats"]["memberCount"] == 2
    # giờ u2 xem được trip + thấy trip trong danh sách của mình
    assert trips_client.get(f"/v1/api/trips/{trip['id']}", headers=headers2).status_code == 200
    assert _data(trips_client.get("/v1/api/trips", headers=headers2))[0]["id"] == trip["id"]


def test_join_by_code_wrong_404(trips_client, auth_headers):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    assert trips_client.post("/v1/api/trips/join-by-code",
                             json={"code": "XXXXXX"}, headers=headers).status_code == 404


def test_join_by_code_already_member_409(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    assert trips_client.post("/v1/api/trips/join-by-code",
                             json={"code": trip["inviteCode"]},
                             headers=headers).status_code == 409


def test_join_by_code_401(trips_client):
    assert trips_client.post("/v1/api/trips/join-by-code",
                             json={"code": "ABCDEF"}).status_code == 401


# ---------------------------------------------------------------- trips: invitations (Bổ sung)
def test_invitation_flow_accept(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    headers2, user2 = auth_headers(username="u2", email="u2@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    resp = trips_client.post(f"/v1/api/trips/{trip['id']}/invitations",
                             json={"userId": user2.id}, headers=headers)
    assert resp.status_code == 200, resp.text
    inv_id = _data(resp)["id"]
    # u2 thấy lời mời đang chờ
    pending = _data(trips_client.get("/v1/api/trips/invitations/pending", headers=headers2))
    assert len(pending) == 1 and pending[0]["id"] == inv_id
    # u2 chấp nhận -> thành member
    assert trips_client.post(f"/v1/api/trips/invitations/{inv_id}/accept",
                             headers=headers2).status_code == 200
    assert trips_client.get(f"/v1/api/trips/{trip['id']}", headers=headers2).status_code == 200
    # lời mời đã xử lý -> accept lại 409
    assert trips_client.post(f"/v1/api/trips/invitations/{inv_id}/accept",
                             headers=headers2).status_code == 409


def test_invitation_flow_decline(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    headers2, user2 = auth_headers(username="u2", email="u2@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    inv_id = _data(trips_client.post(
        f"/v1/api/trips/{trip['id']}/invitations",
        json={"userId": user2.id}, headers=headers))["id"]
    assert trips_client.post(f"/v1/api/trips/invitations/{inv_id}/decline",
                             headers=headers2).status_code == 200
    assert trips_client.get(f"/v1/api/trips/{trip['id']}", headers=headers2).status_code == 403


def test_invite_by_member_forbidden(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    headers2, user2 = auth_headers(username="u2", email="u2@ex.com")
    headers3, user3 = auth_headers(username="u3", email="u3@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    trips_client.post("/v1/api/trips/join-by-code",
                      json={"code": trip["inviteCode"]}, headers=headers2)
    assert trips_client.post(f"/v1/api/trips/{trip['id']}/invitations",
                             json={"userId": user3.id}, headers=headers2).status_code == 403


def test_invite_unknown_user_404(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    assert trips_client.post(f"/v1/api/trips/{trip['id']}/invitations",
                             json={"userId": "khong-co"}, headers=headers).status_code == 404


def test_invite_duplicate_pending_409(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    _, user2 = auth_headers(username="u2", email="u2@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    url = f"/v1/api/trips/{trip['id']}/invitations"
    assert trips_client.post(url, json={"userId": user2.id}, headers=headers).status_code == 200
    assert trips_client.post(url, json={"userId": user2.id}, headers=headers).status_code == 409


def test_accept_invitation_wrong_user_403(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    _, user2 = auth_headers(username="u2", email="u2@ex.com")
    headers3, _ = auth_headers(username="u3", email="u3@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    inv_id = _data(trips_client.post(
        f"/v1/api/trips/{trip['id']}/invitations",
        json={"userId": user2.id}, headers=headers))["id"]
    assert trips_client.post(f"/v1/api/trips/invitations/{inv_id}/accept",
                             headers=headers3).status_code == 403


def test_accept_invitation_404(trips_client, auth_headers):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    assert trips_client.post("/v1/api/trips/invitations/khong-co/accept",
                             headers=headers).status_code == 404


def test_invitations_pending_empty_and_401(trips_client, auth_headers):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    assert _data(trips_client.get("/v1/api/trips/invitations/pending", headers=headers)) == []
    assert trips_client.get("/v1/api/trips/invitations/pending").status_code == 401


# ---------------------------------------------------------------- trips: access requests (Bổ sung)
def test_access_request_flow_approve(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    headers2, user2 = auth_headers(username="u2", email="u2@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    resp = trips_client.post(f"/v1/api/trips/{trip['id']}/access-requests",
                             json={"message": "Cho mình vào với"}, headers=headers2)
    assert resp.status_code == 200, resp.text
    req_id = _data(resp)["id"]
    pending = _data(trips_client.get("/v1/api/trips/access-requests/pending", headers=headers))
    assert len(pending) == 1 and pending[0]["id"] == req_id
    assert trips_client.post(f"/v1/api/trips/access-requests/{req_id}/approve",
                             headers=headers).status_code == 200
    assert trips_client.get(f"/v1/api/trips/{trip['id']}", headers=headers2).status_code == 200


def test_access_request_flow_reject(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    headers2, user2 = auth_headers(username="u2", email="u2@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    req_id = _data(trips_client.post(
        f"/v1/api/trips/{trip['id']}/access-requests", json={}, headers=headers2))["id"]
    assert trips_client.post(f"/v1/api/trips/access-requests/{req_id}/reject",
                             headers=headers).status_code == 200
    assert trips_client.get(f"/v1/api/trips/{trip['id']}", headers=headers2).status_code == 403


def test_access_request_already_member_409(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    assert trips_client.post(f"/v1/api/trips/{trip['id']}/access-requests",
                             json={}, headers=headers).status_code == 409


def test_access_request_duplicate_pending_409(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    headers2, _ = auth_headers(username="u2", email="u2@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    url = f"/v1/api/trips/{trip['id']}/access-requests"
    assert trips_client.post(url, json={}, headers=headers2).status_code == 200
    assert trips_client.post(url, json={}, headers=headers2).status_code == 409


def test_approve_access_request_forbidden(trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    headers2, user2 = auth_headers(username="u2", email="u2@ex.com")
    headers3, _ = auth_headers(username="u3", email="u3@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    req_id = _data(trips_client.post(
        f"/v1/api/trips/{trip['id']}/access-requests", json={}, headers=headers2))["id"]
    assert trips_client.post(f"/v1/api/trips/access-requests/{req_id}/approve",
                             headers=headers3).status_code == 403


def test_approve_access_request_404(trips_client, auth_headers):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    assert trips_client.post("/v1/api/trips/access-requests/khong-co/approve",
                             headers=headers).status_code == 404


def test_access_requests_pending_empty_and_401(trips_client, auth_headers):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    assert _data(trips_client.get("/v1/api/trips/access-requests/pending", headers=headers)) == []
    assert trips_client.get("/v1/api/trips/access-requests/pending").status_code == 401


# ---------------------------------------------------------------- places
def test_list_places_ok_and_filters(places_client, auth_headers, db):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    _seed_place(db)
    _seed_place(db, name="Bún chả Hương Liên", category="Nhà hàng",
                sub_type="Bún chả", city="Hà Nội", review_count=500)
    _seed_place(db, name="Chợ Bến Thành", category="Mua sắm",
                sub_type="Chợ", city="TP.HCM", review_count=900)
    assert len(_data(places_client.get("/v1/api/places", headers=headers))) == 3
    assert len(_data(places_client.get("/v1/api/places?category=Nhà hàng", headers=headers))) == 1
    assert len(_data(places_client.get("/v1/api/places?city=TP.HCM", headers=headers))) == 1
    assert _data(places_client.get("/v1/api/places?city=Đà Nẵng", headers=headers)) == []


def test_list_places_401(places_client):
    assert places_client.get("/v1/api/places").status_code == 401


def test_get_place_ok_with_trip_count(places_client, trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    place = _seed_place(db)
    _create_trip(trips_client, headers, db, user, destinations=[
        {"placeId": place.id, "dayIndex": 1, "orderIndex": 0},
    ])
    resp = places_client.get(f"/v1/api/places/{place.id}", headers=headers)
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["name"] == "Hồ Hoàn Kiếm"
    assert data["originalName"] == "Hồ Gươm"
    assert data["images"] == ["https://example.com/ho.jpg"]
    assert data["tripCount"] == 1


def test_get_place_404(places_client, auth_headers):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    assert places_client.get("/v1/api/places/khong-co", headers=headers).status_code == 404


def test_search_places_ok(places_client, auth_headers, db):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    _seed_place(db)
    _seed_place(db, name="Văn Miếu", original_name="Văn Miếu Quốc Tử Giám",
                city="Hà Nội", category="Điểm tham quan", sub_type="Di tích")
    resp = places_client.get("/v1/api/places/search?q=Hoàn Kiếm", headers=headers)
    assert resp.status_code == 200, resp.text
    assert len(_data(resp)) == 1
    resp = places_client.get("/v1/api/places/search?q=Hà Nội", headers=headers)
    assert len(_data(resp)) == 2
    assert _data(places_client.get("/v1/api/places/search?q=không-có", headers=headers)) == []


def test_search_places_401(places_client):
    assert places_client.get("/v1/api/places/search?q=x").status_code == 401


def test_sub_type_counts_ok(places_client, auth_headers, db):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    _seed_place(db, sub_type="Hồ")
    _seed_place(db, name="Hồ Tây", sub_type="Hồ", review_count=700)
    _seed_place(db, name="Văn Miếu", original_name="Văn Miếu",
                sub_type="Di tích", review_count=600)
    resp = places_client.get("/v1/api/places/search/sub-type-counts?q=Hồ", headers=headers)
    assert resp.status_code == 200, resp.text
    counts = {row["subType"]: row["count"] for row in _data(resp)}
    assert counts == {"Hồ": 2}


def test_sub_type_counts_401(places_client):
    assert places_client.get("/v1/api/places/search/sub-type-counts?q=x").status_code == 401


def test_trending_places_ok(places_client, auth_headers, db):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    _seed_place(db, review_count=100)
    _seed_place(db, name="Chợ Bến Thành", review_count=900)
    _seed_place(db, name="Văn Miếu", review_count=500)
    resp = places_client.get("/v1/api/places/trending", headers=headers)
    assert resp.status_code == 200, resp.text
    counts = [p["reviewCount"] for p in _data(resp)]
    assert counts == [900, 500, 100]


def test_trending_places_401(places_client):
    assert places_client.get("/v1/api/places/trending").status_code == 401


def test_map_tiles_bbox_ok(places_client, auth_headers, db):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    _seed_place(db)  # 21.0285, 105.8542
    _seed_place(db, name="Chợ Bến Thành", lat=10.7725, lng=106.6980,
                city="TP.HCM", review_count=900)
    resp = places_client.get(
        "/v1/api/places/map-tiles?minLat=21&maxLat=22&minLng=105&maxLng=106",
        headers=headers,
    )
    assert resp.status_code == 200, resp.text
    assert len(_data(resp)) == 1
    assert _data(resp)[0]["name"] == "Hồ Hoàn Kiếm"


def test_map_tiles_radius_ok(places_client, auth_headers, db):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    _seed_place(db)
    resp = places_client.get(
        "/v1/api/places/map-tiles?lat=21.0285&lon=105.8542&radiusKm=5",
        headers=headers,
    )
    assert resp.status_code == 200, resp.text
    assert len(_data(resp)) == 1


def test_map_tiles_no_area_422(places_client, auth_headers):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    assert places_client.get("/v1/api/places/map-tiles", headers=headers).status_code == 422


def test_map_tiles_401(places_client):
    assert places_client.get(
        "/v1/api/places/map-tiles?minLat=21&maxLat=22&minLng=105&maxLng=106"
    ).status_code == 401


# ---------------------------------------------------------------- foods
def test_list_foods_ok_and_city_filter(foods_client, auth_headers, db):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    _seed_food(db)
    _seed_food(db, name="Cơm tấm", city="TP.HCM", review_count=600)
    assert len(_data(foods_client.get("/v1/api/foods", headers=headers))) == 2
    items = _data(foods_client.get("/v1/api/foods?city=Hà Nội", headers=headers))
    assert len(items) == 1 and items[0]["name"] == "Phở bò"
    assert items[0]["ingredients"] == ["bánh phở", "thịt bò", "hành"]
    assert items[0]["variations"] == {"miền Bắc": "nước trong", "miền Nam": "ngọt hơn"}
    assert items[0]["suggestedPlaces"] == ["Phở Thìn"]
    assert _data(foods_client.get("/v1/api/foods?city=Đà Nẵng", headers=headers)) == []


def test_list_foods_401(foods_client):
    assert foods_client.get("/v1/api/foods").status_code == 401


# ---------------------------------------------------------------- routes
def test_route_day_ok(routes_client, trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    place = _seed_place(db)
    trip = _create_trip(trips_client, headers, db, user, destinations=[
        {"placeId": place.id, "dayIndex": 1, "orderIndex": 1},
        {"name": "Phố cổ", "dayIndex": 1, "orderIndex": 0},
        {"name": "Chùa Một Cột", "dayIndex": 2, "orderIndex": 0},
    ])
    resp = routes_client.get(
        f"/v1/api/routes/day?tripId={trip['id']}&day=1", headers=headers
    )
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["tripId"] == trip["id"] and data["day"] == 1
    assert [s["name"] for s in data["stops"]] == ["Phố cổ", "Hồ Hoàn Kiếm"]
    assert data["stops"][1]["lat"] == 21.0285
    assert data["polyline"] == []
    assert "chưa có routing thật" in resp.json()["meta"]["note"]
    # ngày 2 chỉ có 1 điểm dừng
    data2 = _data(routes_client.get(
        f"/v1/api/routes/day?tripId={trip['id']}&day=2", headers=headers))
    assert len(data2["stops"]) == 1


def test_route_day_empty_day_ok(routes_client, trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    resp = routes_client.get(
        f"/v1/api/routes/day?tripId={trip['id']}&day=5", headers=headers
    )
    assert resp.status_code == 200, resp.text
    assert _data(resp)["stops"] == []


def test_route_day_trip_404(routes_client, auth_headers):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    assert routes_client.get("/v1/api/routes/day?tripId=khong-co&day=1",
                             headers=headers).status_code == 404


def test_route_day_private_forbidden(routes_client, trips_client, auth_headers, db):
    headers, user = auth_headers(username="u1", email="u1@ex.com")
    trip = _create_trip(trips_client, headers, db, user)
    headers2, _ = auth_headers(username="u2", email="u2@ex.com")
    assert routes_client.get(
        f"/v1/api/routes/day?tripId={trip['id']}&day=1", headers=headers2
    ).status_code == 403


def test_route_day_missing_params_422(routes_client, auth_headers):
    headers, _ = auth_headers(username="u1", email="u1@ex.com")
    assert routes_client.get("/v1/api/routes/day?day=1", headers=headers).status_code == 422
    assert routes_client.get("/v1/api/routes/day?tripId=x", headers=headers).status_code == 422


def test_route_day_401(routes_client):
    assert routes_client.get("/v1/api/routes/day?tripId=x&day=1").status_code == 401
