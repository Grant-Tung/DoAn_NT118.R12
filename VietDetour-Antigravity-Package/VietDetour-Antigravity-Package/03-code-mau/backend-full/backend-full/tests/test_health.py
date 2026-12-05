"""Smoke test khung app: /health phải trả ok."""
from fastapi import FastAPI
from fastapi.testclient import TestClient

from app.database import get_db
from app.main import create_app


def test_health():
    client = TestClient(create_app())
    resp = client.get("/health")
    assert resp.status_code == 200
    assert resp.json()["ok"] is True


def test_register_then_checkin_still_awards_stars(db):
    """Hồi quy: giao dịch starter +50 lúc đăng ký KHÔNG được tính vào
    hạn mức 50 sao/ngày — user mới đăng ký vẫn nhận đủ 5 sao check-in
    (camera + đã xác thực). Trước fix, _earned_today() đếm cả starter
    nên award_stars() trả 0 trong ngày đầu tiên."""
    from app.routers.auth_users import router as auth_router
    from app.routers.feed_checkins import router_checkins
    from app.routers.money import router_me
    from app.trips_places_models import Place

    test_app = FastAPI()
    test_app.include_router(auth_router)
    test_app.include_router(router_checkins)
    test_app.include_router(router_me)

    def _override_get_db():
        try:
            yield db
        finally:
            pass

    test_app.dependency_overrides[get_db] = _override_get_db
    client = TestClient(test_app, raise_server_exceptions=False)

    db.add(Place(id="place-1", name="Hồ Hoàn Kiếm", city="Hà Nội"))
    db.commit()

    resp = client.post("/v1/api/auth/register", json={
        "email": "fresh@example.com", "username": "fresh",
        "displayName": "Fresh User", "password": "secret123",
    })
    assert resp.status_code == 200, resp.text
    token = resp.json()["data"]["accessToken"]
    headers = {"Authorization": f"Bearer {token}"}

    resp = client.post("/v1/api/checkins", json={
        "placeId": "place-1", "photos": [], "caption": "check-in đầu tiên",
        "photoSource": "camera", "locationVerified": True,
    }, headers=headers)
    assert resp.status_code == 200, resp.text
    assert resp.json()["data"]["starsAwarded"] == 5

    resp = client.get("/v1/api/me/stars", headers=headers)
    assert resp.status_code == 200, resp.text
    # 50 starter + 5 check-in = 55.
    assert resp.json()["data"]["balance"] == 55
