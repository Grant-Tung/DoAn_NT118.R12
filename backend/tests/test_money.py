"""Test module chi tiêu: tiền bạc (expenses, settlements, wallet, me, passport, referrals).

Mỗi endpoint: ít nhất 1 test đường hạnh phúc + 1 test lỗi (401/404/403/409/422).
Chạy độc lập: venv/bin/pytest tests/test_money.py -q

Ghi chú: Expense.trip_id dùng ForeignKey("trips.id") theo yêu cầu task nên
test import thêm app.trips_places_models (chỉ để đăng ký bảng trips /
trip_members trong metadata cho create_all — không sửa file module chuyến đi).
Các test tạo Trip + TripMember thật để kiểm tra cả kiểm tra member (403).
Bảng checkins (module bảng tin) và quest_runs (module tiện ích) KHÔNG import — để kiểm tra
đường phòng thủ "chưa có bảng thì trả rỗng kèm meta note".
"""
import io
import secrets
import string

import pytest

import app.money_models  # noqa: F401  (đăng ký bảng module chi tiêu)
import app.trips_places_models  # noqa: F401  (đăng ký bảng trips/trip_members cho FK)
from app.economy_models import AiCreditWallet, StarWallet
from app.money_models import Expense, ExpenseSplit, Referral, SettlementRecord
from app.routers.money import router, routers, simplify_debts
from app.services_stars import award_ai_credits, award_stars
from app.trips_places_models import Trip, TripMember
from tests.conftest import build_client


@pytest.fixture()
def client(db):
    return build_client(router, db)


def _data(resp):
    return resp.json()["data"]


def _make_expense(client, headers, trip_id, amount=100000,
                  category="Ăn uống", split_with=None, **overrides):
    payload = {
        "tripId": trip_id,
        "amount": amount,
        "currency": "VND",
        "description": "Chi phí test",
        "category": category,
        "date": "2026-12-01",
        "splitWith": split_with or [],
    }
    payload.update(overrides)
    return client.post("/v1/api/personal-expenses", json=payload, headers=headers)


def _user_ids(auth_headers, count, prefix="u"):
    """Tạo `count` user, trả list [(headers, user)]."""
    out = []
    for i in range(count):
        headers, user = auth_headers(
            username=f"{prefix}{i}", email=f"{prefix}{i}@example.com"
        )
        out.append((headers, user))
    return out


def _make_trip(db, owner, members):
    """Tạo Trip thật + TripMember cho các user trong `members`."""
    code = "".join(
        secrets.choice(string.ascii_uppercase + string.digits) for _ in range(8)
    )
    trip = Trip(owner_id=owner.id, title="Trip test", invite_code=code)
    db.add(trip)
    db.commit()
    db.refresh(trip)
    for member in members:
        db.add(TripMember(trip_id=trip.id, user_id=member.id))
    db.commit()
    return trip


# ================================================== thuật toán Splitwise (pure)
def test_simplify_debts_real_numbers_9868104_12_people():
    """SỐ THẬT từ thiết kế: tổng chi 9.868.104 VND, 12 người, mỗi người phải
    trả 822.342 VND (9.868.104 / 12 = 822.342). 1 người trả hết cho 12
    người → quyết toán ra đúng 11 giao dịch, mỗi giao dịch 822.342 VND."""
    payer = "payer"
    others = [f"user{i}" for i in range(11)]
    per_person = 9868104 // 12
    assert per_person == 822342
    balances = {payer: 9868104 - per_person}
    for uid in others:
        balances[uid] = -per_person
    assert sum(balances.values()) == 0
    debts = simplify_debts(balances)
    assert len(debts) == 11
    assert all(d["amount"] == 822342 for d in debts)
    assert all(d["toUserId"] == payer for d in debts)
    assert {d["fromUserId"] for d in debts} == set(others)
    assert sum(d["amount"] for d in debts) == 9868104 - 822342


def test_simplify_debts_small_case_minimal_transactions():
    """Case nhỏ: A trả 1.000.000 cho 4 người, B trả 400.000 cho 4 người
    (chia đều, kể cả người trả). Số dư: A +650.000, B +50.000,
    C −350.000, D −350.000 → tối thiểu 3 giao dịch (số người ≠ 0 trừ 1)."""
    balances = {"A": 650000, "B": 50000, "C": -350000, "D": -350000}
    debts = simplify_debts(balances)
    assert len(debts) == 3
    assert sum(d["amount"] for d in debts) == 700000
    # Sau khi áp dụng các giao dịch, mọi số dư về 0.
    remaining = dict(balances)
    for d in debts:
        remaining[d["fromUserId"]] += d["amount"]
        remaining[d["toUserId"]] -= d["amount"]
    assert all(v == 0 for v in remaining.values())


def test_simplify_debts_empty_and_zero():
    assert simplify_debts({}) == []
    assert simplify_debts({"A": 0, "B": 0}) == []


def test_simplify_debts_single_debtor_creditor():
    debts = simplify_debts({"A": -5000, "B": 5000})
    assert debts == [{"fromUserId": "A", "toUserId": "B", "amount": 5000}]


# ============================================================ receipt-scan
def test_receipt_scan_ok_mock(client, auth_headers, tmp_path, monkeypatch):
    from app.config import settings

    monkeypatch.setattr(settings, "UPLOAD_DIR", str(tmp_path))
    headers, _ = auth_headers(username="scan", email="scan@example.com")
    resp = client.post(
        "/v1/api/expenses/receipt-scan",
        files={"file": ("hoadon.jpg", io.BytesIO(b"fake-image-bytes"), "image/jpeg")},
        headers=headers,
    )
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["imageUrl"].startswith("/uploads/receipts/")
    assert data["amountMinor"] is None
    assert data["description"] is None
    assert data["category"] is None
    assert data["confidence"] == 0.0
    assert "MOCK" in (data.get("note") or "")


def test_receipt_scan_no_file_422(client, auth_headers):
    headers, _ = auth_headers(username="scan2", email="scan2@example.com")
    resp = client.post("/v1/api/expenses/receipt-scan", headers=headers)
    assert resp.status_code == 422


def test_receipt_scan_unauthorized(client):
    resp = client.post(
        "/v1/api/expenses/receipt-scan",
        files={"file": ("a.jpg", io.BytesIO(b"x"), "image/jpeg")},
    )
    assert resp.status_code == 401


def test_receipt_scan_me_lists_mine(client, auth_headers, tmp_path, monkeypatch):
    from app.config import settings

    monkeypatch.setattr(settings, "UPLOAD_DIR", str(tmp_path))
    headers, _ = auth_headers(username="scan3", email="scan3@example.com")
    client.post(
        "/v1/api/expenses/receipt-scan",
        files={"file": ("a.jpg", io.BytesIO(b"x"), "image/jpeg")},
        headers=headers,
    )
    resp = client.get("/v1/api/expenses/receipt-scan/me", headers=headers)
    assert resp.status_code == 200, resp.text
    assert resp.json()["meta"]["total"] == 1
    assert len(_data(resp)) == 1


def test_receipt_scan_me_unauthorized(client):
    assert client.get("/v1/api/expenses/receipt-scan/me").status_code == 401


# ========================================================= personal-expenses
def test_create_expense_split_evenly_remainder_to_payer(client, auth_headers, db):
    headers, payer = auth_headers(username="payer", email="payer@example.com")
    _, u2 = auth_headers(username="u2", email="u2@example.com")
    _, u3 = auth_headers(username="u3", email="u3@example.com")
    trip = _make_trip(db, payer, [payer, u2, u3])
    resp = _make_expense(
        client, headers, trip.id, amount=100001,
        split_with=[payer.id, u2.id, u3.id],
    )
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["amountMinor"] == 100001
    assert data["payerId"] == payer.id
    splits = {s["userId"]: s["shareMinor"] for s in data["splits"]}
    assert sum(splits.values()) == 100001
    # 100001 // 3 = 33333, dư 2 dồn cho người trả → 33335.
    assert splits[payer.id] == 33335
    assert splits[u2.id] == 33333
    assert splits[u3.id] == 33333


def test_create_expense_empty_split_only_me(client, auth_headers, db):
    headers, payer = auth_headers(username="solo", email="solo@example.com")
    trip = _make_trip(db, payer, [payer])
    resp = _make_expense(client, headers, trip.id, amount=50000, split_with=[])
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert len(data["splits"]) == 1
    assert data["splits"][0]["userId"] == payer.id
    assert data["splits"][0]["shareMinor"] == 50000


def test_create_expense_non_member_403(client, auth_headers, db):
    headers, payer = auth_headers(username="own", email="own@example.com")
    outsider_headers, _ = auth_headers(username="out", email="out@example.com")
    trip = _make_trip(db, payer, [payer])
    resp = _make_expense(client, outsider_headers, trip.id, amount=10000)
    assert resp.status_code == 403


def test_create_expense_unknown_trip_404(client, auth_headers):
    headers, _ = auth_headers(username="notrip", email="notrip@example.com")
    resp = _make_expense(client, headers, "no-such-trip", amount=10000)
    assert resp.status_code == 404


def test_create_expense_missing_amount_422(client, auth_headers):
    headers, _ = auth_headers(username="bad", email="bad@example.com")
    resp = client.post("/v1/api/personal-expenses", json={
        "tripId": "trip-1", "description": "x", "category": "Ăn uống",
        "date": "2026-12-01",
    }, headers=headers)
    assert resp.status_code == 422


def test_create_expense_bad_category_422(client, auth_headers):
    headers, _ = auth_headers(username="bad2", email="bad2@example.com")
    resp = _make_expense(client, headers, "trip-1", category="Không có nhóm này")
    assert resp.status_code == 422


def test_create_expense_unknown_user_in_split_404(client, auth_headers, db):
    headers, payer = auth_headers(username="bad3", email="bad3@example.com")
    trip = _make_trip(db, payer, [payer])
    resp = _make_expense(client, headers, trip.id, split_with=["no-such-user"])
    assert resp.status_code == 404


def test_create_expense_unauthorized(client):
    resp = _make_expense(client, {}, "trip-1", amount=1000)
    assert resp.status_code == 401


def test_list_expenses_by_trip(client, auth_headers, db):
    headers, payer = auth_headers(username="list", email="list@example.com")
    trip_a = _make_trip(db, payer, [payer])
    trip_b = _make_trip(db, payer, [payer])
    _make_expense(client, headers, trip_a.id, amount=10000)
    _make_expense(client, headers, trip_b.id, amount=20000)
    resp = client.get(f"/v1/api/personal-expenses?tripId={trip_a.id}", headers=headers)
    assert resp.status_code == 200, resp.text
    assert resp.json()["meta"]["total"] == 1
    assert _data(resp)[0]["amountMinor"] == 10000


def test_list_expenses_unauthorized(client):
    assert client.get("/v1/api/personal-expenses").status_code == 401


def test_update_expense_ok_and_resplit(client, auth_headers, db):
    headers, payer = auth_headers(username="upd", email="upd@example.com")
    _, u2 = auth_headers(username="upd2", email="upd2@example.com")
    trip = _make_trip(db, payer, [payer, u2])
    created = _make_expense(
        client, headers, trip.id, amount=100000, split_with=[payer.id, u2.id]
    )
    expense_id = _data(created)["id"]
    resp = client.patch(
        f"/v1/api/personal-expenses/{expense_id}",
        json={"amount": 120000, "description": "đã sửa"},
        headers=headers,
    )
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["amountMinor"] == 120000
    assert data["description"] == "đã sửa"
    splits = {s["userId"]: s["shareMinor"] for s in data["splits"]}
    assert splits == {payer.id: 60000, u2.id: 60000}


def test_update_expense_forbidden_for_non_payer(client, auth_headers, db):
    headers, payer = auth_headers(username="upd3", email="upd3@example.com")
    other_headers, _ = auth_headers(username="upd4", email="upd4@example.com")
    trip = _make_trip(db, payer, [payer])
    created = _make_expense(client, headers, trip.id, amount=10000)
    expense_id = _data(created)["id"]
    resp = client.patch(
        f"/v1/api/personal-expenses/{expense_id}",
        json={"description": "hack"},
        headers=other_headers,
    )
    assert resp.status_code == 403


def test_update_expense_not_found(client, auth_headers):
    headers, _ = auth_headers(username="upd5", email="upd5@example.com")
    resp = client.patch(
        "/v1/api/personal-expenses/nope", json={"description": "x"},
        headers=headers,
    )
    assert resp.status_code == 404


def test_delete_expense_ok_removes_splits(client, auth_headers, db):
    headers, payer = auth_headers(username="dele", email="dele@example.com")
    trip = _make_trip(db, payer, [payer])
    created = _make_expense(client, headers, trip.id, amount=30000)
    expense_id = _data(created)["id"]
    assert db.query(ExpenseSplit).filter(
        ExpenseSplit.expense_id == expense_id).count() == 1
    resp = client.delete(
        f"/v1/api/personal-expenses/{expense_id}", headers=headers
    )
    assert resp.status_code == 200, resp.text
    assert _data(resp)["deleted"] is True
    assert db.get(Expense, expense_id) is None
    assert db.query(ExpenseSplit).filter(
        ExpenseSplit.expense_id == expense_id).count() == 0


def test_delete_expense_forbidden_for_non_payer(client, auth_headers, db):
    headers, payer = auth_headers(username="dele2", email="dele2@example.com")
    other_headers, _ = auth_headers(username="dele3", email="dele3@example.com")
    trip = _make_trip(db, payer, [payer])
    created = _make_expense(client, headers, trip.id, amount=30000)
    expense_id = _data(created)["id"]
    resp = client.delete(
        f"/v1/api/personal-expenses/{expense_id}", headers=other_headers
    )
    assert resp.status_code == 403


def test_delete_expense_not_found(client, auth_headers):
    headers, _ = auth_headers(username="dele4", email="dele4@example.com")
    assert client.delete(
        "/v1/api/personal-expenses/nope", headers=headers
    ).status_code == 404


def test_budget_overview_four_categories(client, auth_headers, db):
    headers, payer = auth_headers(username="bud", email="bud@example.com")
    _, u2 = auth_headers(username="bud2", email="bud2@example.com")
    trip = _make_trip(db, payer, [payer, u2])
    ids = [payer.id, u2.id]
    _make_expense(client, headers, trip.id, amount=100000, category="Ăn uống", split_with=ids)
    _make_expense(client, headers, trip.id, amount=200000, category="Di chuyển", split_with=ids)
    _make_expense(client, headers, trip.id, amount=300000, category="Lưu trú", split_with=ids)
    _make_expense(client, headers, trip.id, amount=400000, category="Hoạt động", split_with=ids)
    resp = client.get(f"/v1/api/personal-expenses/budget?tripId={trip.id}", headers=headers)
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["total"] == 1000000
    assert data["perPerson"] == 500000
    assert data["byCategory"] == {
        "Ăn uống": 100000, "Di chuyển": 200000,
        "Hoạt động": 400000, "Khác": 300000,  # Lưu trú gộp vào Khác
    }


def test_budget_empty_trip(client, auth_headers, db):
    headers, payer = auth_headers(username="bud3", email="bud3@example.com")
    trip = _make_trip(db, payer, [payer])
    resp = client.get(f"/v1/api/personal-expenses/budget?tripId={trip.id}", headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["total"] == 0
    assert _data(resp)["perPerson"] == 0


def test_budget_missing_trip_id_422(client, auth_headers):
    headers, _ = auth_headers(username="bud4", email="bud4@example.com")
    assert client.get("/v1/api/personal-expenses/budget", headers=headers).status_code == 422


# ============================================================== settlements
def test_settlements_real_numbers_via_api(client, auth_headers, db):
    """SỐ THẬT qua API: 1 người trả 9.868.104 cho 12 người → 11 khoản nợ,
    mỗi khoản 822.342 VND."""
    members = _user_ids(auth_headers, 12, prefix="m")
    payer_headers, payer = members[0]
    users = [u for _, u in members]
    trip = _make_trip(db, payer, users)
    ids = [u.id for u in users]
    resp = _make_expense(
        client, payer_headers, trip.id, amount=9868104, split_with=ids,
    )
    assert resp.status_code == 200, resp.text
    resp = client.get(f"/v1/api/settlements?tripId={trip.id}", headers=payer_headers)
    assert resp.status_code == 200, resp.text
    debts = _data(resp)
    assert len(debts) == 11
    assert all(d["amount"] == 822342 for d in debts)
    assert all(d["toUserId"] == payer.id for d in debts)


def test_settlements_empty_trip(client, auth_headers, db):
    headers, payer = auth_headers(username="set0", email="set0@example.com")
    trip = _make_trip(db, payer, [payer])
    resp = client.get(f"/v1/api/settlements?tripId={trip.id}", headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp) == []


def test_settlements_non_member_403(client, auth_headers, db):
    headers, payer = auth_headers(username="setnm", email="setnm@example.com")
    outsider_headers, _ = auth_headers(username="setnm2", email="setnm2@example.com")
    trip = _make_trip(db, payer, [payer])
    resp = client.get(f"/v1/api/settlements?tripId={trip.id}", headers=outsider_headers)
    assert resp.status_code == 403


def test_settlements_missing_trip_id_422(client, auth_headers):
    headers, _ = auth_headers(username="set1", email="set1@example.com")
    assert client.get("/v1/api/settlements", headers=headers).status_code == 422


def test_settlements_unauthorized(client):
    assert client.get("/v1/api/settlements?tripId=trip-1").status_code == 401


def test_post_settlements_saves_and_replaces_pending(client, auth_headers, db):
    headers, payer = auth_headers(username="sets", email="sets@example.com")
    _, u2 = auth_headers(username="sets2", email="sets2@example.com")
    trip = _make_trip(db, payer, [payer, u2])
    _make_expense(client, headers, trip.id, amount=100000, split_with=[payer.id, u2.id])
    resp = client.post("/v1/api/settlements", json={"tripId": trip.id}, headers=headers)
    assert resp.status_code == 200, resp.text
    debts = _data(resp)
    assert len(debts) == 1
    assert debts[0]["amountMinor"] == 50000
    assert debts[0]["status"] == "pending"
    assert db.query(SettlementRecord).filter(
        SettlementRecord.trip_id == trip.id).count() == 1
    # Tính lại: record pending cũ bị xóa, chỉ còn 1 record mới.
    resp2 = client.post("/v1/api/settlements", json={"tripId": trip.id}, headers=headers)
    assert resp2.status_code == 200, resp2.text
    assert db.query(SettlementRecord).filter(
        SettlementRecord.trip_id == trip.id).count() == 1


def test_post_settlements_confirm_paid(client, auth_headers, db):
    headers, payer = auth_headers(username="setp", email="setp@example.com")
    _, u2 = auth_headers(username="setp2", email="setp2@example.com")
    trip = _make_trip(db, payer, [payer, u2])
    _make_expense(client, headers, trip.id, amount=100000, split_with=[payer.id, u2.id])
    created = client.post("/v1/api/settlements", json={"tripId": trip.id}, headers=headers)
    settlement_id = _data(created)[0]["id"]
    resp = client.post(
        "/v1/api/settlements",
        json={"settlementId": settlement_id, "paid": True},
        headers=headers,
    )
    assert resp.status_code == 200, resp.text
    assert _data(resp)["status"] == "paid"
    assert db.get(SettlementRecord, settlement_id).status == "paid"


def test_post_settlements_confirm_not_found(client, auth_headers):
    headers, _ = auth_headers(username="setp3", email="setp3@example.com")
    resp = client.post(
        "/v1/api/settlements",
        json={"settlementId": "nope", "paid": True},
        headers=headers,
    )
    assert resp.status_code == 404


def test_post_settlements_no_body_422(client, auth_headers):
    headers, _ = auth_headers(username="setp4", email="setp4@example.com")
    assert client.post("/v1/api/settlements", json={}, headers=headers).status_code == 422


# ==================================================================== wallet
def test_wallet_ok(client, auth_headers, db):
    headers, payer = auth_headers(username="wal", email="wal@example.com")
    _, u2 = auth_headers(username="wal2", email="wal2@example.com")
    trip = _make_trip(db, payer, [payer, u2])
    _make_expense(client, headers, trip.id, amount=100000, category="Ăn uống",
                  split_with=[payer.id, u2.id])
    _make_expense(client, headers, trip.id, amount=50000, category="Di chuyển",
                  split_with=[payer.id, u2.id])
    resp = client.get(f"/v1/api/wallet?tripId={trip.id}", headers=headers)
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert len(data["expenses"]) == 2
    assert data["categorySummary"] == {"Ăn uống": 100000, "Di chuyển": 50000}
    assert data["currencySummary"] == {"VND": 150000}
    # Nợ đã tối giản: u2 nợ payer 75.000.
    assert data["debts"] == [
        {"fromUserId": u2.id, "toUserId": payer.id, "amount": 75000}
    ]


def test_wallet_unauthorized(client):
    assert client.get("/v1/api/wallet").status_code == 401


def test_wallet_converted_mock_rate(client, auth_headers, db):
    headers, payer = auth_headers(username="walc", email="walc@example.com")
    trip = _make_trip(db, payer, [payer])
    _make_expense(client, headers, trip.id, amount=2500000)
    resp = client.get("/v1/api/wallet/converted?currency=USD", headers=headers)
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["totalVnd"] == 2500000
    assert data["convertedAmount"] == 100.0  # 2.500.000 / 25.000 (MOCK)
    assert data["rate"] == 25000
    assert "MOCK" in (data.get("note") or "")


def test_wallet_converted_unknown_currency_400(client, auth_headers):
    headers, _ = auth_headers(username="walc2", email="walc2@example.com")
    assert client.get(
        "/v1/api/wallet/converted?currency=XXX", headers=headers
    ).status_code == 400


def test_wallet_reminders_lists_pending(client, auth_headers, db):
    headers, payer = auth_headers(username="walr", email="walr@example.com")
    _, u2 = auth_headers(username="walr2", email="walr2@example.com")
    trip = _make_trip(db, payer, [payer, u2])
    _make_expense(client, headers, trip.id, amount=80000, split_with=[payer.id, u2.id])
    client.post("/v1/api/settlements", json={"tripId": trip.id}, headers=headers)
    resp = client.get("/v1/api/wallet/reminders", headers=headers)
    assert resp.status_code == 200, resp.text
    assert resp.json()["meta"]["total"] == 1
    assert _data(resp)[0]["status"] == "pending"
    assert _data(resp)[0]["amountMinor"] == 40000


def test_wallet_reminders_unauthorized(client):
    assert client.get("/v1/api/wallet/reminders").status_code == 401


# ======================================================================== me
def test_me_stars_ok(client, auth_headers, db):
    headers, user = auth_headers(username="star", email="star@example.com")
    # award_stars tôn trọng giới hạn 50 sao/ngày nên cộng 40 → đủ 40.
    award_stars(db, user.id, 40, "test")
    db.commit()
    resp = client.get("/v1/api/me/stars", headers=headers)
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["balance"] == 40
    assert len(data["transactions"]) == 1
    assert data["transactions"][0]["amount"] == 40


def test_me_stars_unauthorized(client):
    assert client.get("/v1/api/me/stars").status_code == 401


def test_me_stars_exchange_ok(client, auth_headers, db):
    headers, user = auth_headers(username="star2", email="star2@example.com")
    # award_stars cộng tối đa 50 sao/ngày (DAILY_STAR_CAP) nên cộng 100
    # chỉ được 50; đổi 40 → còn 10.
    award_stars(db, user.id, 100, "test")
    db.commit()
    resp = client.post("/v1/api/me/stars/exchange", json={"amount": 40}, headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["balance"] == 10
    assert _data(resp)["exchanged"] == 40
    assert "MẶC ĐỊNH DEMO" in (_data(resp).get("note") or "")


def test_me_stars_exchange_insufficient_402(client, auth_headers):
    headers, _ = auth_headers(username="star3", email="star3@example.com")
    resp = client.post("/v1/api/me/stars/exchange", json={"amount": 10}, headers=headers)
    assert resp.status_code == 402


def test_me_stars_exchange_invalid_amount_422(client, auth_headers):
    headers, _ = auth_headers(username="star4", email="star4@example.com")
    assert client.post(
        "/v1/api/me/stars/exchange", json={"amount": 0}, headers=headers
    ).status_code == 422


def test_me_ai_credits_ok(client, auth_headers, db):
    headers, user = auth_headers(username="ai", email="ai@example.com")
    award_ai_credits(db, user.id, 7, "test")
    db.commit()
    resp = client.get("/v1/api/me/ai-credits", headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["balance"] == 7


def test_me_ai_credit_transactions_ok(client, auth_headers, db):
    headers, user = auth_headers(username="ai2", email="ai2@example.com")
    award_ai_credits(db, user.id, 3, "test")
    db.commit()
    resp = client.get("/v1/api/me/ai-credits/transactions", headers=headers)
    assert resp.status_code == 200, resp.text
    assert resp.json()["meta"]["total"] == 1
    assert _data(resp)[0]["amount"] == 3


def test_me_ai_credits_unauthorized(client):
    assert client.get("/v1/api/me/ai-credits").status_code == 401


def test_me_subscription_free(client, auth_headers):
    headers, _ = auth_headers(username="sub", email="sub@example.com")
    resp = client.get("/v1/api/me/subscription", headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["isPro"] is False
    assert _data(resp)["proUntil"] is None


def test_me_subscription_pro_days_left(client, auth_headers, db):
    from datetime import datetime, timedelta, timezone

    headers, user = auth_headers(username="sub2", email="sub2@example.com")
    user.is_pro = True
    user.pro_until = datetime.now(timezone.utc) + timedelta(days=10)
    db.commit()
    resp = client.get("/v1/api/me/subscription", headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["isPro"] is True
    assert _data(resp)["proDaysLeft"] in (9, 10)


def test_me_tracks_create_with_segment_distances(client, auth_headers):
    headers, _ = auth_headers(username="trk", email="trk@example.com")
    resp = client.post("/v1/api/me/tracks", json={
        "day": "2026-12-04",
        "segments": [{"distanceM": 1500}, {"distanceM": 2500}],
        "visits": [{"name": "Hồ Gươm", "lat": 21.0285, "lng": 105.8542}],
    }, headers=headers)
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["distanceM"] == 4000
    assert data["day"] == "2026-12-04"
    assert len(data["visits"]) == 1


def test_me_tracks_create_computes_distance_from_points(client, auth_headers):
    headers, _ = auth_headers(username="trk2", email="trk2@example.com")
    resp = client.post("/v1/api/me/tracks", json={
        "day": "2026-12-04",
        "segments": [{"points": [[21.0, 105.8], [21.01, 105.81]]}],
        "visits": [],
    }, headers=headers)
    assert resp.status_code == 200, resp.text
    # ~1,5 km giữa 2 điểm cách nhau 0,01 độ.
    assert 1000 < _data(resp)["distanceM"] < 2000


def test_me_tracks_list_and_unauthorized(client, auth_headers):
    headers, _ = auth_headers(username="trk3", email="trk3@example.com")
    client.post("/v1/api/me/tracks", json={
        "day": "2026-12-04", "segments": [], "visits": [],
    }, headers=headers)
    resp = client.get("/v1/api/me/tracks", headers=headers)
    assert resp.status_code == 200, resp.text
    assert resp.json()["meta"]["total"] == 1
    assert client.get("/v1/api/me/tracks").status_code == 401


def test_me_tracks_bad_day_422(client, auth_headers):
    headers, _ = auth_headers(username="trk4", email="trk4@example.com")
    resp = client.post("/v1/api/me/tracks", json={
        "day": "không phải ngày", "segments": [], "visits": [],
    }, headers=headers)
    assert resp.status_code == 422


def test_me_quest_runs_empty_defensive(client, auth_headers, db):
    """Khi chạy độc lập module chi tiêu (chưa có bảng quest_runs): trả [] kèm note.
    Khi chạy full suite (bảng quest_runs đã tồn tại): kiểm tra lượt chơi thật."""
    import uuid

    from app.database import Base

    headers, user = auth_headers(username="qst", email="qst@example.com")
    table = Base.metadata.tables.get("quest_runs")
    if table is None:
        resp = client.get("/v1/api/me/quest-runs", headers=headers)
        assert resp.status_code == 200, resp.text
        assert _data(resp) == []
        assert "quest_runs" in (resp.json().get("meta") or {}).get("note", "")
        return
    db.execute(table.insert().values(
        id=uuid.uuid4().hex, user_id=user.id, quest_id="quest-1",
        state='{"visited": [], "answers": {}}', status="playing",
    ))
    db.commit()
    resp = client.get("/v1/api/me/quest-runs", headers=headers)
    assert resp.status_code == 200, resp.text
    assert resp.json()["meta"]["total"] == 1
    assert _data(resp)[0]["quest_id"] == "quest-1"


def test_me_privacy_zones_create_and_list(client, auth_headers):
    headers, _ = auth_headers(username="prz", email="prz@example.com")
    resp = client.post("/v1/api/me/privacy-zones", json={
        "name": "Nhà riêng", "lat": 21.0, "lng": 105.8, "radiusM": 200,
    }, headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["radiusM"] == 200
    resp = client.get("/v1/api/me/privacy-zones", headers=headers)
    assert resp.json()["meta"]["total"] == 1
    assert _data(resp)[0]["name"] == "Nhà riêng"


def test_me_privacy_zones_bad_lat_422(client, auth_headers):
    headers, _ = auth_headers(username="prz2", email="prz2@example.com")
    resp = client.post("/v1/api/me/privacy-zones", json={
        "name": "x", "lat": 200, "lng": 105.8, "radiusM": 100,
    }, headers=headers)
    assert resp.status_code == 422


def test_me_privacy_zones_unauthorized(client):
    assert client.get("/v1/api/me/privacy-zones").status_code == 401


# =================================================================== passport
def test_passport_empty_defensive(client, auth_headers, db):
    """Khi chạy độc lập module chi tiêu (chưa có bảng checkins): hộ chiếu rỗng kèm note.
    Khi chạy full suite: check-in đã xác thực phải tính được stamps + tỉnh
    (tra city từ bảng places); visitedWards vẫn rỗng vì chưa có dữ liệu phường/xã."""
    import uuid
    from datetime import datetime, timezone

    from app.database import Base
    from app.trips_places_models import Place

    headers, user = auth_headers(username="pas", email="pas@example.com")
    table = Base.metadata.tables.get("checkins")
    if table is None:
        resp = client.get("/v1/api/passport", headers=headers)
        assert resp.status_code == 200, resp.text
        data = _data(resp)
        assert data["visitedWards"] == []
        assert data["provinces"] == []
        assert data["stamps"] == 0
        assert "checkins" in (resp.json().get("meta") or {}).get("note", "")
        return
    db.add(Place(id="place-1", name="Hồ Hoàn Kiếm", city="Hà Nội"))
    db.execute(table.insert().values(
        id=uuid.uuid4().hex, user_id=user.id, place_id="place-1",
        caption="", photo_urls="[]", photo_source="camera",
        location_verified=True, stars_awarded=5, visibility="public",
        ratings="{}", created_at=datetime.now(timezone.utc),
    ))
    db.commit()
    resp = client.get("/v1/api/passport", headers=headers)
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["stamps"] == 1
    assert data["provinces"] == ["Hà Nội"]
    assert data["visitedWards"] == []


def test_passport_timeline_map_locations_empty(client, auth_headers):
    headers, _ = auth_headers(username="pas2", email="pas2@example.com")
    for path in ("/v1/api/passport/timeline", "/v1/api/passport/map",
                 "/v1/api/passport/locations-map"):
        resp = client.get(path, headers=headers)
        assert resp.status_code == 200, resp.text
    assert _data(client.get("/v1/api/passport/timeline", headers=headers)) == []
    assert _data(client.get("/v1/api/passport/map", headers=headers)) == {"points": []}
    assert _data(client.get("/v1/api/passport/locations-map", headers=headers)) == {"locations": []}


def test_passport_unauthorized(client):
    assert client.get("/v1/api/passport").status_code == 401


def test_passport_other_user_ok_and_not_found(client, auth_headers):
    headers, _ = auth_headers(username="pas3", email="pas3@example.com")
    _, other = auth_headers(username="pas4", email="pas4@example.com")
    resp = client.get(f"/v1/api/passport/users/{other.id}", headers=headers)
    assert resp.status_code == 200, resp.text
    assert _data(resp)["stamps"] == 0
    resp = client.get("/v1/api/passport/users/no-such-user", headers=headers)
    assert resp.status_code == 404


# ================================================================== referrals
def test_referral_apply_ok(client, auth_headers, db):
    _, owner = auth_headers(
        username="refown", email="refown@example.com", referral_code="ABC123"
    )
    headers, user = auth_headers(username="refuse", email="refuse@example.com")
    resp = client.post(
        "/v1/api/referrals/apply-code", json={"code": "abc123"}, headers=headers
    )
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["success"] is True
    assert data["code"] == "ABC123"
    assert data["expiresAt"] is not None
    assert "sao thưởng" in (data.get("note") or "")
    row = db.query(Referral).filter(Referral.code == "ABC123").first()
    assert row is not None
    assert row.owner_id == owner.id
    assert row.used_by_id == user.id
    assert row.used_at is not None


def test_referral_apply_unknown_code_404(client, auth_headers):
    headers, _ = auth_headers(username="ref404", email="ref404@example.com")
    resp = client.post(
        "/v1/api/referrals/apply-code", json={"code": "ZZZZZZ"}, headers=headers
    )
    assert resp.status_code == 404


def test_referral_apply_own_code_400(client, auth_headers):
    headers, _ = auth_headers(
        username="refown2", email="refown2@example.com", referral_code="OWN123"
    )
    resp = client.post(
        "/v1/api/referrals/apply-code", json={"code": "OWN123"}, headers=headers
    )
    assert resp.status_code == 400


def test_referral_apply_code_already_used_409(client, auth_headers):
    auth_headers(
        username="refown3", email="refown3@example.com", referral_code="ONE123"
    )
    headers1, _ = auth_headers(username="refu1", email="refu1@example.com")
    headers2, _ = auth_headers(username="refu2", email="refu2@example.com")
    assert client.post(
        "/v1/api/referrals/apply-code", json={"code": "ONE123"}, headers=headers1
    ).status_code == 200
    resp = client.post(
        "/v1/api/referrals/apply-code", json={"code": "ONE123"}, headers=headers2
    )
    assert resp.status_code == 409


def test_referral_apply_second_code_409(client, auth_headers):
    auth_headers(username="refown4", email="refown4@example.com", referral_code="AAA111")
    auth_headers(username="refown5", email="refown5@example.com", referral_code="BBB222")
    headers, _ = auth_headers(username="refu3", email="refu3@example.com")
    assert client.post(
        "/v1/api/referrals/apply-code", json={"code": "AAA111"}, headers=headers
    ).status_code == 200
    resp = client.post(
        "/v1/api/referrals/apply-code", json={"code": "BBB222"}, headers=headers
    )
    assert resp.status_code == 409


def test_referral_apply_unauthorized(client):
    assert client.post(
        "/v1/api/referrals/apply-code", json={"code": "ABC123"}
    ).status_code == 401


def test_referral_status_ok(client, auth_headers):
    _, owner = auth_headers(
        username="refst", email="refst@example.com", referral_code="STAT99"
    )
    headers, user = auth_headers(username="refst2", email="refst2@example.com")
    client.post(
        "/v1/api/referrals/apply-code", json={"code": "STAT99"}, headers=headers
    )
    owner_headers, _ = auth_headers(user=owner)
    resp = client.get("/v1/api/referrals/status", headers=owner_headers)
    assert resp.status_code == 200, resp.text
    data = _data(resp)
    assert data["myCode"] == "STAT99"
    assert data["expiresAt"] is not None
    assert len(data["usedBy"]) == 1
    assert data["usedBy"][0]["userId"] == user.id


def test_referral_status_unauthorized(client):
    assert client.get("/v1/api/referrals/status").status_code == 401


# ============================================================ router exports
def test_routers_exported():
    assert len(routers) == 7
    prefixes = sorted(r.prefix for r in routers)
    assert prefixes == [
        "/v1/api/expenses",
        "/v1/api/me",
        "/v1/api/passport",
        "/v1/api/personal-expenses",
        "/v1/api/referrals",
        "/v1/api/settlements",
        "/v1/api/wallet",
    ]
