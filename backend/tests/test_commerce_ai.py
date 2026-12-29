"""Test module tiện ích: thương mại + AI.

Mỗi endpoint: ít nhất 1 test đường hạnh phúc + 1 test lỗi
(401/403/404/402/400/422). Chạy độc lập:
venv/bin/pytest tests/test_commerce_ai.py -q
"""
import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient

from app import commerce_ai_models  # noqa: F401  (đăng ký bảng module tiện ích)
import app.seed  # noqa: F401  (đăng ký mọi bảng model cho test seed/reset)
from datetime import date

from app.commerce_ai_models import (
    Activity,
    ActivityOrder,
    ChatConversation,
    Hotel,
    PartnerProfile,
    Quest,
    dumps_json,
)
from app.database import get_db
from app.economy_models import AiCreditWallet, StarWallet
from app.routers.commerce_ai import routers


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


def _data(resp):
    assert resp.status_code == 200, resp.text
    assert resp.json()["ok"] is True
    return resp.json()["data"]


def _page(resp):
    """Trả (items, total) cho response phân trang: data là list,
    total nằm trong meta (xem app/envelope.py)."""
    assert resp.status_code == 200, resp.text
    body = resp.json()
    assert body["ok"] is True
    return body["data"], body["meta"]["total"]


def _seed_activity(db, partner_id=None, **kw):
    a = Activity(title=kw.pop("title", "Tour phố cổ"),
                 description="Tour Hà Nội", city=kw.pop("city", "Hà Nội"),
                 place_id=kw.pop("place_id", "place-1"),
                 price_minor=kw.pop("price_minor", 100000),
                 category=kw.pop("category", "tour"),
                 partner_id=partner_id)
    db.add(a)
    db.commit()
    db.refresh(a)
    return a


def _seed_hotel(db, partner_id=None, **kw):
    h = Hotel(name=kw.pop("name", "Khách sạn A"),
              city=kw.pop("city", "Hà Nội"), address="1 Tràng Tiền",
              price_minor=kw.pop("price_minor", 500000),
              partner_id=partner_id)
    db.add(h)
    db.commit()
    db.refresh(h)
    return h


def _seed_quest(db, **kw):
    q = Quest(title=kw.pop("title", "Quest phố cổ"),
              description="Khám phá phố cổ", city=kw.pop("city", "Hà Nội"),
              difficulty=kw.pop("difficulty", "easy"),
              checkpoints=dumps_json(kw.pop("checkpoints", [
                  {"id": "cp1", "name": "Hồ Hoàn Kiếm", "lat": 21.0, "lng": 105.8,
                   "question": "Hồ nào ở trung tâm Hà Nội?",
                   "answer": "Hồ Hoàn Kiếm", "hint": "Có Tháp Rùa"},
                  {"id": "cp2", "name": "Nhà Thờ Lớn", "lat": 21.02, "lng": 105.85,
                   "question": "Nhà thờ nào lớn nhất phố cổ?",
                   "answer": "Nhà Thờ Lớn", "hint": "Ở phố Nhà Chung"},
              ])),
              reward_stars=kw.pop("reward_stars", 10),
              is_public=kw.pop("is_public", True))
    db.add(q)
    db.commit()
    db.refresh(q)
    return q


def _give_credits(db, user_id, amount=5):
    w = AiCreditWallet(user_id=user_id, balance=amount)
    db.add(w)
    db.commit()
    return w


# ------------------------------------------------------------------ AI trips
def test_eligibility_default_zero_cost(client, auth_headers):
    headers, _ = auth_headers()
    data = _data(client.get("/v1/api/ai-trips/eligibility", headers=headers))
    assert data["eligible"] is True
    assert data["creditsNeeded"] == 0


def test_eligibility_not_eligible_no_credits(client, auth_headers, monkeypatch):
    from app.config import settings

    monkeypatch.setattr(settings, "AI_TRIP_CREDIT_COST", 1)
    headers, _ = auth_headers()
    data = _data(client.get("/v1/api/ai-trips/eligibility", headers=headers))
    assert data["eligible"] is False
    assert data["reason"]
    assert data["creditsNeeded"] >= 1


def test_eligibility_eligible_with_credits(client, auth_headers, db):
    headers, user = auth_headers()
    _give_credits(db, user.id, 5)
    data = _data(client.get("/v1/api/ai-trips/eligibility", headers=headers))
    assert data["eligible"] is True


def test_eligibility_pro_is_eligible(client, auth_headers):
    headers, _ = auth_headers(is_pro=True)
    data = _data(client.get("/v1/api/ai-trips/eligibility", headers=headers))
    assert data["eligible"] is True


def test_eligibility_unauthorized(client):
    assert client.get("/v1/api/ai-trips/eligibility").status_code == 401


def test_ai_generation_insufficient_credits_402(client, auth_headers, monkeypatch):
    from app.config import settings

    monkeypatch.setattr(settings, "AI_TRIP_CREDIT_COST", 1)
    headers, _ = auth_headers()
    resp = client.post("/v1/api/ai-trip-generations", headers=headers,
                       json={"destinations": ["Hà Nội"]})
    assert resp.status_code == 402, resp.text


def test_ai_generation_ok_mock_3_days(client, auth_headers, db):
    headers, user = auth_headers()
    _give_credits(db, user.id, 5)
    data = _data(client.post(
        "/v1/api/ai-trip-generations", headers=headers,
        json={"destinations": ["Hà Nội"], "dates": {"start": "2026-12-20",
                                                    "end": "2026-12-22"}}))
    assert data["status"] == "done"
    assert len(data["result"]["days"]) == 3
    assert data["result"]["days"][0]["stops"]
    assert db.get(AiCreditWallet, user.id).balance == 5  # AI_TRIP_CREDIT_COST=0 nên không trừ credit


def test_ai_generation_pro_no_deduction(client, auth_headers, db):
    headers, user = auth_headers(is_pro=True)
    data = _data(client.post("/v1/api/ai-trip-generations", headers=headers,
                             json={"destinations": ["Đà Nẵng"]}))
    assert data["status"] == "done"
    assert db.get(AiCreditWallet, user.id) is None  # PRO không bị trừ


def test_ai_generation_unauthorized(client):
    resp = client.post("/v1/api/ai-trip-generations",
                       json={"destinations": ["Hà Nội"]})
    assert resp.status_code == 401


def test_ai_active_no_job_returns_null(client, auth_headers):
    headers, _ = auth_headers()
    data = _data(client.get("/v1/api/ai-trip-generations/active",
                            headers=headers))
    assert data["job"] is None


def test_ai_stream_events(client, auth_headers, db):
    headers, user = auth_headers()
    _give_credits(db, user.id, 5)
    data = _data(client.post("/v1/api/ai-trip-generations", headers=headers,
                             json={"destinations": ["Hà Nội"]}))
    resp = client.get("/v1/api/ai-trip-generations/stream",
                      params={"jobId": data["id"]}, headers=headers)
    assert resp.status_code == 200, resp.text
    assert "text/event-stream" in resp.headers["content-type"]
    text = resp.text
    assert text.count("data:") == 4  # 3 event ngày + 1 event done
    assert '"done": true' in text
    assert "Hồ Hoàn Kiếm" in text


def test_ai_stream_unknown_job_404(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.get("/v1/api/ai-trip-generations/stream",
                      params={"jobId": "no-such-job"}, headers=headers)
    assert resp.status_code == 404


# ------------------------------------------------------------------ Assistant
def test_assistant_create_conversation_mock(client, auth_headers):
    headers, _ = auth_headers()
    data = _data(client.post("/v1/api/assistant/conversations",
                             headers=headers,
                             json={"message": "Gợi ý lịch trình Hà Nội"}))
    assert data["title"]
    assert len(data["turns"]) == 2
    assert data["turns"][0]["role"] == "user"
    assert data["turns"][1]["role"] == "assistant"
    assert "Grunt" in data["turns"][1]["text"]
    assert data["turns"][1]["proposal"] is not None


def test_assistant_create_empty_message(client, auth_headers):
    headers, _ = auth_headers()
    data = _data(client.post("/v1/api/assistant/conversations",
                             headers=headers, json={}))
    assert data["turns"] == []


def test_assistant_get_conversation_404(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.get("/v1/api/assistant/conversations/nope", headers=headers)
    assert resp.status_code == 404


def test_assistant_send_message(client, auth_headers):
    headers, _ = auth_headers()
    thread = _data(client.post("/v1/api/assistant/conversations",
                               headers=headers, json={"message": "Xin chào"}))
    turn = _data(client.post(
        f"/v1/api/assistant/conversations/{thread['id']}/messages",
        headers=headers, json={"text": "Quán ăn ngon ở đâu?"}))
    assert turn["role"] == "assistant"
    assert "Grunt" in turn["text"]
    again = _data(client.get(
        f"/v1/api/assistant/conversations/{thread['id']}", headers=headers))
    assert len(again["turns"]) == 4


def test_assistant_send_message_404(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/assistant/conversations/nope/messages",
                       headers=headers, json={"text": "hi"})
    assert resp.status_code == 404


def test_assistant_current_conversation_creates(client, auth_headers):
    headers, _ = auth_headers()
    first = _data(client.get("/v1/api/assistant/conversation", headers=headers))
    second = _data(client.get("/v1/api/assistant/conversation",
                              headers=headers))
    assert first["id"] == second["id"]


def test_assistant_profile_mock(client, auth_headers):
    headers, _ = auth_headers()
    data = _data(client.get("/v1/api/assistant/profile", headers=headers))
    assert data["name"] == "Grunt"
    assert data["role"] == "Trợ lý du lịch"


def test_assistant_proposals_three(client, auth_headers):
    headers, _ = auth_headers()
    data = _data(client.get("/v1/api/assistant/proposals", headers=headers))
    assert len(data) == 3
    assert {p["type"] for p in data} == {"food", "itinerary", "place"}


def test_assistant_list_unauthorized(client):
    assert client.get("/v1/api/assistant/conversations").status_code == 401


def test_assistant_list_creates_default_grunt_thread(client, auth_headers, db):
    """Hồi quy báo cáo §6.2-11: user chưa có thread nào thì GET list tự
    tạo 1 thread Grunt mặc định (có lượt chào của Grunt); GET lần 2
    không tạo thêm."""
    headers, _ = auth_headers()
    items, total = _page(client.get("/v1/api/assistant/conversations",
                                   headers=headers))
    assert total == 1
    assert len(items) == 1
    assert items[0]["title"] == "Grunt"
    assert len(items[0]["turns"]) == 1
    assert items[0]["turns"][0]["role"] == "assistant"
    assert "Grunt" in items[0]["turns"][0]["text"]
    items2, total2 = _page(client.get("/v1/api/assistant/conversations",
                                      headers=headers))
    assert total2 == 1
    assert items2[0]["id"] == items[0]["id"]


# ------------------------------------------------------------------ Marketplace
def test_activity_bookings_empty(client, auth_headers):
    headers, _ = auth_headers()
    items, total = _page(client.get("/v1/api/activity-bookings/",
                                         headers=headers))
    assert total == 0
    assert items == []


def test_activity_search_and_by_place(client, auth_headers, db):
    headers, _ = auth_headers()
    _seed_activity(db)
    _seed_activity(db, title="Tour Sapa", city="Sapa", place_id="place-2")
    found, total = _page(client.get("/v1/api/activity-bookings/search",
                                     params={"q": "Sapa"}, headers=headers))
    assert total == 1
    assert found[0]["title"] == "Tour Sapa"
    by_place, total = _page(client.get(
        "/v1/api/activity-bookings/search/by-place",
        params={"placeId": "place-1"}, headers=headers))
    assert total == 1
    assert by_place[0]["placeId"] == "place-1"


def test_activity_search_unauthorized(client):
    assert client.get("/v1/api/activity-bookings/search").status_code == 401


def test_activity_order_create_ok(client, auth_headers, db):
    headers, _ = auth_headers()
    act = _seed_activity(db, price_minor=100000)
    data = _data(client.post("/v1/api/activity-orders", headers=headers,
                             json={"activityId": act.id, "date": "2026-12-20",
                                   "quantity": 3}))
    assert data["totalMinor"] == 300000
    assert data["status"] == "pending"


def test_activity_order_unknown_activity_404(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/activity-orders", headers=headers,
                       json={"activityId": "nope", "date": "2026-12-20",
                             "quantity": 1})
    assert resp.status_code == 404


def test_activity_order_bad_quantity_422(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/activity-orders", headers=headers,
                       json={"activityId": "x", "date": "2026-12-20",
                             "quantity": 0})
    assert resp.status_code == 422


def test_hotel_booking_create_ok(client, auth_headers, db):
    headers, _ = auth_headers()
    hotel = _seed_hotel(db, price_minor=500000)
    data = _data(client.post("/v1/api/hotel-bookings", headers=headers,
                             json={"hotelId": hotel.id,
                                   "checkIn": "2026-12-20",
                                   "checkOut": "2026-12-22",
                                   "rooms": 2, "guests": 3}))
    assert data["totalMinor"] == 500000 * 2 * 2  # 2 đêm x 2 phòng


def test_hotel_booking_bad_dates_400(client, auth_headers, db):
    headers, _ = auth_headers()
    hotel = _seed_hotel(db)
    resp = client.post("/v1/api/hotel-bookings", headers=headers,
                       json={"hotelId": hotel.id, "checkIn": "2026-12-22",
                             "checkOut": "2026-12-20"})
    assert resp.status_code == 400


def test_hotel_booking_unknown_hotel_404(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/hotel-bookings", headers=headers,
                       json={"hotelId": "nope", "checkIn": "2026-12-20",
                             "checkOut": "2026-12-21"})
    assert resp.status_code == 404


def test_cart_flow(client, auth_headers, db):
    headers, _ = auth_headers()
    act = _seed_activity(db, price_minor=100000)
    hotel = _seed_hotel(db, price_minor=500000)
    cart = _data(client.get("/v1/api/marketplace-cart", headers=headers))
    assert cart["items"] == [] and cart["totalMinor"] == 0
    item = _data(client.post("/v1/api/marketplace-cart/items", headers=headers,
                             json={"itemId": act.id, "itemType": "activity",
                                   "quantity": 2}))
    assert item["title"] == "Tour phố cổ"
    _data(client.post("/v1/api/marketplace-cart/items", headers=headers,
                      json={"itemId": act.id, "itemType": "activity",
                            "quantity": 1}))
    _data(client.post("/v1/api/marketplace-cart/items", headers=headers,
                      json={"itemId": hotel.id, "itemType": "hotel"}))
    cart = _data(client.get("/v1/api/marketplace-cart", headers=headers))
    assert cart["totalMinor"] == 100000 * 3 + 500000
    removed = _data(client.delete(
        f"/v1/api/marketplace-cart/items/{item['id']}", headers=headers))
    assert removed["removed"] is True


def test_cart_add_bad_type_400(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/marketplace-cart/items", headers=headers,
                       json={"itemId": "x", "itemType": "food"})
    assert resp.status_code == 400


def test_cart_add_unknown_item_404(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/marketplace-cart/items", headers=headers,
                       json={"itemId": "nope", "itemType": "activity"})
    assert resp.status_code == 404


def test_cart_delete_unknown_404(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.delete("/v1/api/marketplace-cart/items/nope",
                         headers=headers)
    assert resp.status_code == 404


def test_marketplace_chat_overview_and_unread(client, auth_headers):
    headers, _ = auth_headers()
    data = _data(client.get("/v1/api/marketplace-chat", headers=headers))
    assert data["conversations"] == 0
    count = _data(client.get(
        "/v1/api/marketplace-chat/conversations/unread-count",
        headers=headers))
    assert count["count"] == 0


def test_marketplace_chat_send_message(client, auth_headers, db):
    headers, user = auth_headers()
    _, partner = auth_headers(username="partner1", email="p1@example.com")
    conv = ChatConversation(type="marketplace", user_id=user.id,
                            partner_id=partner.id, title="Hỏi tour")
    db.add(conv)
    db.commit()
    db.refresh(conv)
    msg = _data(client.post(
        f"/v1/api/marketplace-chat/conversations/{conv.id}/messages",
        headers=headers, json={"text": "Tour còn chỗ không?"}))
    assert msg["text"] == "Tour còn chỗ không?"
    assert msg["senderId"] == user.id
    _, total = _page(client.get("/v1/api/marketplace-chat/conversations",
                                 headers=headers))
    assert total == 1


def test_marketplace_chat_send_unknown_404(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/marketplace-chat/conversations/nope/messages",
                       headers=headers, json={"text": "hi"})
    assert resp.status_code == 404


def test_marketplace_chat_send_not_participant_404(client, auth_headers, db):
    headers, user = auth_headers()
    _, other1 = auth_headers(username="o1", email="o1@example.com")
    _, other2 = auth_headers(username="o2", email="o2@example.com")
    conv = ChatConversation(type="marketplace", user_id=other1.id,
                            partner_id=other2.id, title="Riêng")
    db.add(conv)
    db.commit()
    db.refresh(conv)
    resp = client.post(
        f"/v1/api/marketplace-chat/conversations/{conv.id}/messages",
        headers=headers, json={"text": "hi"})
    assert resp.status_code == 404


# ------------------------------------------------------------------ Quests
def test_quests_list_and_filter(client, auth_headers, db):
    headers, _ = auth_headers()
    _seed_quest(db)
    _seed_quest(db, title="Quest Đà Lạt", city="Đà Lạt", difficulty="hard")
    _, total = _page(client.get("/v1/api/quests", headers=headers))
    assert total == 2
    _, total = _page(client.get("/v1/api/quests", params={"city": "Đà Lạt"},
                               headers=headers))
    assert total == 1
    _, total = _page(client.get("/v1/api/quests",
                               params={"difficulty": "hard"}, headers=headers))
    assert total == 1


def test_quest_get_ok_and_private_404(client, auth_headers, db):
    headers, _ = auth_headers()
    q = _seed_quest(db)
    data = _data(client.get(f"/v1/api/quests/{q.id}", headers=headers))
    assert data["title"] == "Quest phố cổ"
    assert len(data["checkpoints"]) == 2
    private = _seed_quest(db, title="Riêng tư", is_public=False)
    assert client.get(f"/v1/api/quests/{private.id}",
                      headers=headers).status_code == 404
    assert client.get("/v1/api/quests/nope", headers=headers).status_code == 404


def test_seed_and_reset_demo_quest_not_duplicated(client, auth_headers, db):
    """Hồi quy báo cáo §6.2-12: seed/reset/seed lại không tạo trùng quest
    "Khám phá Phố cổ Hà Nội". Nguyên nhân cũ: reset_demo không xóa bảng
    quests rồi seed thêm 1 dòng cùng tên."""
    from app.seed import reset_demo, seed
    seed(db)
    assert db.query(Quest).count() == 1
    seed(db)  # seed lần 2: đã có user tung -> bỏ qua, vẫn 1 quest
    assert db.query(Quest).count() == 1
    reset_demo(db)
    assert db.query(Quest).count() == 0
    seed(db)
    assert db.query(Quest).count() == 1
    headers, _ = auth_headers()
    _, total = _page(client.get("/v1/api/quests", headers=headers))
    assert total == 1


def test_quest_builder_crud_and_publish(client, auth_headers, db):
    headers, _ = auth_headers()
    draft = _data(client.post("/v1/api/quest-builder/quests", headers=headers,
                              json={"title": "Quest nháp",
                                    "data": {"title": "Quest nháp",
                                             "city": "Hà Nội",
                                             "difficulty": "easy",
                                             "checkpoints": [
                                                 {"id": "c1", "name": "A"}],
                                             "rewardStars": 5}}))
    assert draft["status"] == "draft"
    got = _data(client.get(f"/v1/api/quest-builder/quests/{draft['id']}",
                           headers=headers))
    assert got["title"] == "Quest nháp"
    updated = _data(client.patch(
        f"/v1/api/quest-builder/quests/{draft['id']}", headers=headers,
        json={"status": "published"}))
    assert updated["status"] == "published"
    # Đã publish -> xuất hiện ở danh sách quest công khai.
    public, _ = _page(client.get("/v1/api/quests", headers=headers))
    assert any(q["id"] == draft["id"] for q in public)
    _, total = _page(client.get("/v1/api/quest-builder/quests",
                               headers=headers))
    assert total == 1


def test_quest_builder_get_other_owner_404(client, auth_headers, db):
    headers, user = auth_headers()
    _, other = auth_headers(username="other", email="other@example.com")
    draft = _data(client.post("/v1/api/quest-builder/quests", headers=headers,
                              json={"title": "Của tôi", "data": {}}))
    resp = client.get(f"/v1/api/quest-builder/quests/{draft['id']}",
                      headers=auth_headers(user=other)[0])
    assert resp.status_code == 404


def test_quest_builder_patch_unknown_404(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.patch("/v1/api/quest-builder/quests/nope", headers=headers,
                        json={"title": "x"})
    assert resp.status_code == 404


def test_quest_run_full_flow_awards_stars(client, auth_headers, db):
    headers, user = auth_headers()
    quest = _seed_quest(db, reward_stars=10)
    run = _data(client.post("/v1/api/quest-runs/", headers=headers,
                            json={"questId": quest.id}))
    assert run["status"] == "playing"
    assert run["currentCheckpoint"] == "cp1"
    # Trả lời sai -> 400 kèm hint.
    wrong = client.post(f"/v1/api/quest-runs/{run['id']}/checkpoints",
                        headers=headers,
                        json={"checkpointId": "cp1", "answer": "Hồ Tây"})
    assert wrong.status_code == 400, wrong.text
    assert "Tháp Rùa" in wrong.json()["detail"]
    # Trả lời đúng checkpoint 1.
    ok1 = _data(client.post(f"/v1/api/quest-runs/{run['id']}/checkpoints",
                            headers=headers,
                            json={"checkpointId": "cp1",
                                  "answer": "hồ hoàn kiếm"}))
    assert ok1["status"] == "playing"
    assert ok1["currentCheckpoint"] == "cp2"
    # Trả lời đúng checkpoint cuối -> finished + cộng sao.
    done = _data(client.post(f"/v1/api/quest-runs/{run['id']}/checkpoints",
                             headers=headers,
                             json={"checkpointId": "cp2",
                                   "answer": "Nhà Thờ Lớn"}))
    assert done["status"] == "finished"
    assert done["finishedAt"] is not None
    assert db.get(StarWallet, user.id).balance == 10


def test_quest_run_checkpoint_unknown_404(client, auth_headers, db):
    headers, _ = auth_headers()
    quest = _seed_quest(db)
    run = _data(client.post("/v1/api/quest-runs/", headers=headers,
                            json={"questId": quest.id}))
    resp = client.post(f"/v1/api/quest-runs/{run['id']}/checkpoints",
                       headers=headers,
                       json={"checkpointId": "nope", "answer": "x"})
    assert resp.status_code == 404


def test_quest_run_private_403_and_unknown_404(client, auth_headers, db):
    headers, _ = auth_headers()
    private = _seed_quest(db, title="Riêng", is_public=False)
    resp = client.post("/v1/api/quest-runs/", headers=headers,
                       json={"questId": private.id})
    assert resp.status_code == 403
    resp = client.post("/v1/api/quest-runs/", headers=headers,
                       json={"questId": "nope"})
    assert resp.status_code == 404


def test_quest_run_list_filter(client, auth_headers, db):
    headers, _ = auth_headers()
    quest = _seed_quest(db)
    _data(client.post("/v1/api/quest-runs/", headers=headers,
                      json={"questId": quest.id}))
    _, total = _page(client.get("/v1/api/quest-runs/",
                                  params={"questId": quest.id},
                                  headers=headers))
    assert total == 1


# ------------------------------------------------------------------ Book
def test_book_get_creates_and_pages(client, auth_headers):
    headers, _ = auth_headers()
    book = _data(client.get("/v1/api/book", headers=headers))
    assert book["stats"] == {"days": 0, "places": 0, "cities": 0,
                             "totalSpent": 0}
    again = _data(client.get("/v1/api/book", headers=headers))
    assert again["id"] == book["id"]
    page_obj = _data(client.post("/v1/api/book/pages", headers=headers,
                                 json={"layout": "grid",
                                       "slots": [{"type": "photo",
                                                  "url": "x.jpg"}]}))
    assert page_obj["bookId"] == book["id"]
    got = _data(client.get(f"/v1/api/book/pages/{page_obj['id']}",
                           headers=headers))
    assert got["layout"] == "grid"
    assert got["slots"][0]["url"] == "x.jpg"


def test_book_list_pages(client, auth_headers):
    headers, user = auth_headers()
    # Sách trống -> danh sách rỗng (không 404).
    assert _data(client.get("/v1/api/book/pages", headers=headers)) == []
    for layout in ("cover", "day"):
        _data(client.post("/v1/api/book/pages", headers=headers,
                          json={"layout": layout, "slots": []}))
    pages = _data(client.get("/v1/api/book/pages", headers=headers))
    assert [p["layout"] for p in pages] == ["cover", "day"]
    assert all(p["bookId"] for p in pages)
    # Trang của user khác không lọt sang.
    headers2, _ = auth_headers(username="otheruser", email="other@example.com")
    assert _data(client.get("/v1/api/book/pages", headers=headers2)) == []
    # Chưa đăng nhập -> 401.
    assert client.get("/v1/api/book/pages").status_code == 401


def test_book_page_unknown_404(client, auth_headers):
    headers, _ = auth_headers()
    assert client.get("/v1/api/book/pages/nope",
                      headers=headers).status_code == 404


def test_book_unauthorized(client):
    assert client.get("/v1/api/book").status_code == 401


def test_book_export_docx(client, auth_headers):
    """C6 (Đợt 3): POST /book/export-docx trả file .docx thật, mở được
    bằng python-docx và có đúng tiêu đề, điểm đến, bảng chi tiêu + tổng."""
    import io as _io

    from docx import Document

    headers, _ = auth_headers()
    payload = {
        "title": "Huế 3N2D",
        "dateRange": "13.11 → 15.11.2026",
        "destinations": ["Chùa Thiên Mụ", "Đại Nội Huế"],
        "notes": ["Đi sớm để tránh nắng."],
        "expenses": [
            {"title": "Ăn sáng", "category": "Ăn uống",
             "amountVnd": 150000, "paidBy": "tung",
             "dateLabel": "13.11.2026"},
            {"title": "Vé thuyền", "category": "Hoạt động",
             "amountVnd": 364000, "paidBy": "kimdidau",
             "dateLabel": "13.11.2026"},
        ],
        "memories": ["Hoàng hôn trên sông Hương"],
    }
    resp = client.post("/v1/api/book/export-docx", headers=headers,
                       json=payload)
    assert resp.status_code == 200, resp.text
    assert "wordprocessingml.document" in resp.headers["content-type"]
    assert "travel-book.docx" in resp.headers["content-disposition"]
    doc = Document(_io.BytesIO(resp.content))
    texts = [p.text for p in doc.paragraphs]
    assert texts[0] == "Huế 3N2D"
    assert "13.11 → 15.11.2026" in texts
    assert "Chùa Thiên Mụ" in texts
    assert "Đi sớm để tránh nắng." in texts
    assert "Hoàng hôn trên sông Hương" in texts
    assert len(doc.tables) == 1
    table = doc.tables[0]
    assert [c.text for c in table.rows[0].cells] == [
        "Khoản chi", "Nhóm", "Người trả", "Ngày", "Số tiền (VND)"]
    assert table.rows[1].cells[0].text == "Ăn sáng"
    assert table.rows[1].cells[4].text == "150.000"
    assert table.rows[-1].cells[0].text == "Tổng cộng"
    assert table.rows[-1].cells[4].text == "514.000"


def test_book_export_docx_minimal_and_errors(client, auth_headers):
    """C6: chỉ cần title cũng xuất được (không chi tiêu -> không bảng);
    chưa login -> 401; thiếu title / title rỗng / số tiền âm -> 422."""
    import io as _io

    from docx import Document

    headers, _ = auth_headers()
    assert client.post("/v1/api/book/export-docx",
                       json={"title": "X"}).status_code == 401
    resp = client.post("/v1/api/book/export-docx", headers=headers,
                       json={"title": "Chỉ tiêu đề"})
    assert resp.status_code == 200, resp.text
    doc = Document(_io.BytesIO(resp.content))
    assert doc.paragraphs[0].text == "Chỉ tiêu đề"
    assert doc.tables == []
    assert client.post("/v1/api/book/export-docx", headers=headers,
                       json={}).status_code == 422
    assert client.post("/v1/api/book/export-docx", headers=headers,
                       json={"title": ""}).status_code == 422
    assert client.post(
        "/v1/api/book/export-docx", headers=headers,
        json={"title": "X", "expenses": [
            {"title": "Âm", "amountVnd": -1}]},
    ).status_code == 422


# ------------------------------------------------------------------ Partner
def _approve_partner(db, user, organization="Công ty Tour ABC"):
    p = PartnerProfile(user_id=user.id, organization=organization,
                       status="approved")
    db.add(p)
    db.commit()
    db.refresh(p)
    return p


def test_partner_profile_404_when_not_registered(client, auth_headers):
    headers, _ = auth_headers()
    assert client.get("/v1/api/partner", headers=headers).status_code == 404


def test_partner_onboarding_submit_and_me(client, auth_headers):
    headers, _ = auth_headers()
    profile = _data(client.post("/v1/api/partner-onboarding", headers=headers,
                                json={"organization": "Công ty Tour ABC",
                                      "data": {"phone": "0900000000"}}))
    assert profile["status"] == "pending"
    assert profile["organization"] == "Công ty Tour ABC"
    me = _data(client.get("/v1/api/partner-onboarding/me", headers=headers))
    assert me["status"] == "pending"
    again = client.post("/v1/api/partner-onboarding", headers=headers,
                        json={"organization": "Khác"})
    assert again.status_code == 409


def test_partner_onboarding_me_404(client, auth_headers):
    headers, _ = auth_headers()
    assert client.get("/v1/api/partner-onboarding/me",
                      headers=headers).status_code == 404


def test_partner_onboarding_drafts(client, auth_headers):
    headers, _ = auth_headers()
    draft = _data(client.post("/v1/api/partner-onboarding/drafts",
                              headers=headers,
                              json={"data": {"organization": "Nháp ABC"}}))
    assert draft["status"] == "draft"
    assert draft["data"]["organization"] == "Nháp ABC"
    _, total = _page(client.get("/v1/api/partner-onboarding/drafts",
                                  headers=headers))
    assert total == 1


def test_partner_create_activity_requires_approved(client, auth_headers, db):
    headers, user = auth_headers()
    resp = client.post("/v1/api/partner/activities", headers=headers,
                       json={"title": "Tour mới", "priceMinor": 1000})
    assert resp.status_code == 403
    _approve_partner(db, user)
    data = _data(client.post("/v1/api/partner/activities", headers=headers,
                             json={"title": "Tour mới", "city": "Hà Nội",
                                   "priceMinor": 200000}))
    assert data["partnerId"] == user.id
    _, total = _page(client.get("/v1/api/partner/activities",
                                  headers=headers))
    assert total == 1


def test_partner_media_upload(client, auth_headers, db):
    headers, user = auth_headers()
    _approve_partner(db, user)
    resp = client.post("/v1/api/partner/activities/media", headers=headers,
                       files={"file": ("anh.jpg", b"fake-bytes",
                                       "image/jpeg")})
    data = _data(resp)
    assert data["url"].startswith("/uploads/partner/activity-")
    assert data["url"].endswith(".jpg")
    hotel_resp = client.post("/v1/api/partner/hotels/media", headers=headers,
                             files={"file": ("ks.png", b"fake",
                                            "image/png")})
    assert _data(hotel_resp)["url"].startswith("/uploads/partner/hotel-")


def test_partner_media_upload_forbidden_when_not_approved(client, auth_headers):
    headers, _ = auth_headers()
    resp = client.post("/v1/api/partner/activities/media", headers=headers,
                       files={"file": ("a.jpg", b"x", "image/jpeg")})
    assert resp.status_code == 403


def test_partner_redeem_ok_and_wrong_owner_403(client, auth_headers, db):
    headers_owner, owner = auth_headers(username="owner",
                                        email="owner@example.com")
    headers_other, other = auth_headers(username="other2",
                                        email="other2@example.com")
    _approve_partner(db, owner)
    _approve_partner(db, other)
    act = _seed_activity(db, partner_id=owner.id)
    order = ActivityOrder(user_id=other.id, activity_id=act.id,
                          date=date(2026, 12, 20),
                          quantity=1, total_minor=100000, status="confirmed")
    db.add(order)
    db.commit()
    db.refresh(order)
    # Partner khác (không sở hữu hoạt động) -> 403.
    resp = client.post("/v1/api/partner/activities/orders/redeem",
                       headers=headers_other, json={"orderId": order.id})
    assert resp.status_code == 403
    # Chủ hoạt động redeem -> redeemed.
    data = _data(client.post("/v1/api/partner/activities/orders/redeem",
                             headers=headers_owner,
                             json={"orderId": order.id}))
    assert data["status"] == "redeemed"
    assert db.get(ActivityOrder, order.id).status == "redeemed"


def test_partner_redeem_unknown_order_404(client, auth_headers, db):
    headers, user = auth_headers()
    _approve_partner(db, user)
    resp = client.post("/v1/api/partner/activities/orders/redeem",
                       headers=headers, json={"orderId": "nope"})
    assert resp.status_code == 404


def test_partner_lists_and_templates(client, auth_headers, db):
    headers, user = auth_headers()
    _approve_partner(db, user, organization="Org X")
    _seed_hotel(db, partner_id=user.id)
    _, total = _page(client.get("/v1/api/partner/hotels",
                                  headers=headers))
    assert total == 1
    orgs = _data(client.get("/v1/api/partner/organizations", headers=headers))
    assert len(orgs) == 1 and orgs[0]["organization"] == "Org X"
    templates = _data(client.get("/v1/api/partner/conversations/templates",
                                 headers=headers))
    assert len(templates) == 3
    _, total = _page(client.get("/v1/api/partner/conversations",
                                  headers=headers))
    assert total == 0
    places = _data(client.get("/v1/api/partner/places", headers=headers))
    assert places == []
    reviews = _data(client.get("/v1/api/partner/reviews", headers=headers))
    assert reviews == []
