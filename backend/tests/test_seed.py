"""Test B7: seed idempotent + số liệu trip Huế chuẩn qua API thật.

- Seed 2 lần liên tiếp trên DB tạm: số lượng không đổi (users 12, trips 3,
  expenses 4, không trùng quest/place).
- reset_demo() rồi seed lại: vẫn đúng số lượng (đường re-seed thực tế).
- Số liệu Huế đối chiếu bằng API settlement/budget thật (không chỉ đọc
  seed): tổng 9.868.104đ, 822.342đ/người, 12 người, settlement 11 khoản nợ,
  tung nợ kimdidau 664.348đ.

Chạy độc lập: venv/bin/pytest tests/test_seed.py -q
"""
import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient

import app.seed  # noqa: F401  (đăng ký mọi bảng model cho seed)
from app.database import get_db
from app.commerce_ai_models import Quest
from app.money_models import Expense
from app.routers.money import router_personal, router_settlements
from app.security import create_access_token
from app.seed import reset_demo, seed
from app.trips_places_models import Place, Trip, TripMember
from app.user_model import User


@pytest.fixture()
def client(db):
    test_app = FastAPI()
    test_app.include_router(router_settlements)
    test_app.include_router(router_personal)

    def _override_get_db():
        try:
            yield db
        finally:
            pass

    test_app.dependency_overrides[get_db] = _override_get_db
    return TestClient(test_app, raise_server_exceptions=False)


def _counts(db):
    return {
        "users": db.query(User).count(),
        "trips": db.query(Trip).count(),
        "expenses": db.query(Expense).count(),
        "quests": db.query(Quest).count(),
        "places": db.query(Place).count(),
    }


def _assert_seed_counts(db):
    """Số lượng chuẩn sau 1 lần seed (theo seed.py)."""
    assert _counts(db) == {
        "users": 12, "trips": 3, "expenses": 4, "quests": 1, "places": 17,
    }
    assert db.query(Quest).filter(
        Quest.title == "Khám phá Phố cổ Hà Nội").count() == 1
    assert db.query(Place).filter(Place.id == "hoan-kiem").count() == 1


def test_seed_twice_idempotent(db):
    seed(db)
    _assert_seed_counts(db)
    seed(db)  # lần 2: user tung đã tồn tại -> bỏ qua, số lượng không đổi
    _assert_seed_counts(db)


def test_seed_reset_seed_idempotent(db):
    seed(db)
    _assert_seed_counts(db)
    reset_demo(db)
    assert _counts(db) == {
        "users": 0, "trips": 0, "expenses": 0, "quests": 0, "places": 0,
    }
    seed(db)
    _assert_seed_counts(db)


def test_hue_numbers_via_api(client, db):
    """Số liệu Huế qua API thật: tổng, mỗi người, số thành viên, quyết toán."""
    seed(db)
    hue = db.query(Trip).filter(Trip.title == "Huế 3N2D").one()
    assert db.query(TripMember).filter(TripMember.trip_id == hue.id).count() == 12
    assert db.query(Expense).filter(Expense.trip_id == hue.id).count() == 4
    tung = db.query(User).filter(User.username == "tung").one()
    kimdidau = db.query(User).filter(User.username == "kimdidau").one()
    headers = {"Authorization": f"Bearer {create_access_token(tung.id)}"}

    # Ngân sách: tổng 9.868.104, 822.342/người, 12 người
    resp = client.get(
        f"/v1/api/personal-expenses/budget?tripId={hue.id}", headers=headers)
    assert resp.status_code == 200, resp.text
    budget = resp.json()["data"]
    assert budget["total"] == 9868104
    assert budget["perPerson"] == 822342
    assert budget["memberCount"] == 12
    assert budget["byCategory"] == {
        "Ăn uống": 2680000, "Di chuyển": 158000,
        "Hoạt động": 2900000, "Khác": 4130104,
    }

    # Quyết toán: 11 khoản nợ, tung -> kimdidau đúng 664.348đ
    resp = client.get(f"/v1/api/settlements?tripId={hue.id}", headers=headers)
    assert resp.status_code == 200, resp.text
    debts = resp.json()["data"]
    assert len(debts) == 11
    mine = [d for d in debts
            if d["fromUserId"] == tung.id and d["toUserId"] == kimdidau.id]
    assert len(mine) == 1
    assert mine[0]["amount"] == 664348
    # Tổng các khoản nợ = tổng số dư âm (7.243.068đ); mọi khoản đều > 0
    assert sum(d["amount"] for d in debts) == 7243068
    assert all(d["amount"] > 0 for d in debts)
