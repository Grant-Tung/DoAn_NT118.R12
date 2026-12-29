"""Router cụm D: tiền bạc — expenses, personal-expenses, settlements,
wallet, me, passport, referrals.

Mọi endpoint, method và shape đều là THIẾT KẾ CỦA NHÓM theo thiết kế API
docs/API_CONTRACT.md mục 2.11–2.14, 2.26, 2.27, 2.31 — chưa kiểm chứng
bằng dữ liệu thật.

Lệch khỏi thiết kế API / ghi chú quan trọng (ghi rõ):
- POST /expenses/receipt-scan là MOCK OCR: chưa có OCR thật, luôn trả
  amount/description/category null + confidence 0.0.
- GET /personal-expenses/budget là endpoint Bổ sung (thiết kế API 2.12 ghi
  endpoint trả BudgetOverview chưa xác định).
- POST /settlements có 2 hành vi: {tripId} tính lại + lưu; {settlementId,
  paid: true} xác nhận đã trả — hành vi thứ 2 là THIẾT KẾ CỦA NHÓM theo tên endpoint.
- GET /wallet/converted dùng BẢNG TỶ GIÁ MOCK cố định trong code, tỷ giá
  không phải thật.
- POST /me/stars/exchange là MẶC ĐỊNH DEMO: chưa biết đổi sao lấy gì
  (StarExchangeTerms chưa rõ) nên chỉ trừ sao + ghi transaction "exchange".
- GET /me/quest-runs và GET /passport* đọc PHÒNG THỦ từ bảng của cụm khác
  ("quest_runs" cụm E, "checkins" cụm C) nếu có trong metadata; không có
  thì trả rỗng kèm meta note.
- POST /referrals/apply-code KHÔNG cộng sao thưởng (số sao thưởng chưa
  biết — ghi rõ trong response note).
- GET /referrals/status: expiresAt = ngày tạo user + 30 ngày là MẶC ĐỊNH DEMO.
"""
import json
import math
import os
from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, File, HTTPException, Query, UploadFile
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.config import settings
from app.database import Base, get_db
from app.deps import get_current_user, pagination
from app.economy_models import (
    AiCreditTransaction,
    StarTransaction,
)
from app.envelope import ok, page
from app.money_models import (
    BUDGET_CATEGORIES,
    BUDGET_CATEGORY_MAP,
    Expense,
    ExpenseSplit,
    PrivacyZone,
    ReceiptScan,
    Referral,
    SettlementRecord,
    TrackDay,
)
from app.schemas_money import (
    AiCreditTransactionOut,
    AiCreditWalletOut,
    BudgetOverviewOut,
    ExpenseCreate,
    ExpenseOut,
    ExpenseSplitOut,
    ExpenseUpdate,
    PassportOut,
    PassportTimelineItem,
    PrivacyZoneCreate,
    PrivacyZoneOut,
    ReceiptScanOut,
    ReferralApplyRequest,
    ReferralStatusOut,
    SettlementDebtOut,
    SettlementRecordOut,
    SettlementRequest,
    StarExchangeOut,
    StarExchangeRequest,
    StarTransactionOut,
    StarWalletOut,
    SubscriptionOut,
    TrackDayCreate,
    TrackDayOut,
    WalletConvertedOut,
    WalletOut,
)
from app.services_stars import (
    deduct_stars,
    get_ai_credit_balance,
    get_star_balance,
)
from app.user_model import User, new_uuid

# ------------------------------------------------------------------ helpers
MOCK_NOTE = "MOCK — chưa có OCR thật"

# MOCK — bảng tỷ giá cố định, KHÔNG phải tỷ giá thật. Số VND cần để đổi
# 1 đơn vị ngoại tệ (vd: 1 USD = 25.000 VND). Đối chiếu khi có dữ liệu thật.
MOCK_FX_RATES_VND_PER_UNIT = {
    "VND": 1,
    "USD": 25000,
    "EUR": 27000,
    "GBP": 32000,
    "JPY": 170,
    "KRW": 19,
    "THB": 720,
    "SGD": 18600,
    "AUD": 16300,
    "CAD": 18200,
    "TWD": 800,
    "RUB": 280,
    "INR": 300,
}

# MẶC ĐỊNH DEMO — mã giới thiệu hết hạn sau 30 ngày kể từ ngày tạo user
# (màn Cài đặt hiện "còn 3 ngày" — thiết kế API). Chưa kiểm chứng.
REFERRAL_VALID_DAYS = 30


def _dump(model):
    return model.model_dump(by_alias=True, mode="json")


def _expense_out(expense: Expense, db: Session) -> dict:
    splits = (
        db.query(ExpenseSplit)
        .filter(ExpenseSplit.expense_id == expense.id)
        .order_by(ExpenseSplit.created_at)
        .all()
    )
    data = _dump(ExpenseOut.model_validate(expense))
    data["splits"] = [
        _dump(ExpenseSplitOut.model_validate(s)) for s in splits
    ]
    return data


def _settlement_out(row: SettlementRecord) -> dict:
    return _dump(SettlementRecordOut.model_validate(row))


def _table(name: str):
    """Bảng của cụm khác nếu đã đăng ký trong metadata, không thì None."""
    return Base.metadata.tables.get(name)


def _trip_exists(db: Session, trip_id: str) -> bool | None:
    """True/False nếu bảng trips tồn tại, None nếu chưa có bảng (bỏ qua)."""
    table = _table("trips")
    if table is None or "id" not in table.columns:
        return None
    try:
        return (
            db.query(func.count())
            .select_from(table)
            .filter(table.columns["id"] == trip_id)
            .scalar()
            or 0
        ) > 0
    except Exception:
        return None


def _is_trip_member(db: Session, trip_id: str, user_id: str) -> bool:
    """True nếu là member — hoặc nếu bảng trip_members chưa tồn tại
    (phòng thủ như cụm A: chưa có bảng thì bỏ qua kiểm tra)."""
    table = _table("trip_members")
    if table is None:
        return True
    if "trip_id" not in table.columns or "user_id" not in table.columns:
        return True
    try:
        count = (
            db.query(func.count())
            .select_from(table)
            .filter(
                table.columns["trip_id"] == trip_id,
                table.columns["user_id"] == user_id,
            )
            .scalar()
            or 0
        )
        return count > 0
    except Exception:
        return True


def _trip_members(db: Session, trip_id: str) -> list[str]:
    """Danh sách user_id member của trip (rỗng nếu chưa có bảng)."""
    table = _table("trip_members")
    if table is None:
        return []
    if "trip_id" not in table.columns or "user_id" not in table.columns:
        return []
    try:
        rows = (
            db.query(table.columns["user_id"])
            .filter(table.columns["trip_id"] == trip_id)
            .all()
        )
        return [r[0] for r in rows]
    except Exception:
        return []


def _check_trip_access(db: Session, trip_id: str, user_id: str) -> None:
    exists = _trip_exists(db, trip_id)
    if exists is False:
        raise HTTPException(status_code=404, detail="Không tìm thấy trip")
    if not _is_trip_member(db, trip_id, user_id):
        raise HTTPException(status_code=403, detail="Bạn không phải thành viên trip này")


def _split_shares(amount: int, participants: list[str], payer_id: str) -> dict[str, int]:
    """Chia đều amount cho participants; phần dư do chia không hết dồn
    cho người trả (payer), nếu payer không nằm trong participants thì dồn
    cho người đầu tiên. Tổng các phần luôn bằng amount."""
    participants = list(dict.fromkeys(participants))
    if not participants:
        participants = [payer_id]
    n = len(participants)
    base = amount // n
    remainder = amount - base * n
    shares = {uid: base for uid in participants}
    if remainder:
        target = payer_id if payer_id in shares else participants[0]
        shares[target] += remainder
    return shares


# ------------------------------------------------------- thuật toán Splitwise
def compute_balances(expenses_with_splits) -> dict[str, int]:
    """Số dư ròng mỗi người: đã trả − phải trả (dương = được nhận lại).

    expenses_with_splits: iterable các tuple (Expense, [ExpenseSplit]).
    Hàm pure — dùng chung cho GET/POST /settlements và GET /wallet.
    """
    balances: dict[str, int] = {}
    for expense, splits in expenses_with_splits:
        balances[expense.payer_id] = balances.get(expense.payer_id, 0) + expense.amount_minor
        for split in splits:
            balances[split.user_id] = (
                balances.get(split.user_id, 0) - split.share_minor
            )
    return {uid: bal for uid, bal in balances.items() if bal != 0}


def simplify_debts(balances: dict[str, int]) -> list[dict]:
    """Thuật toán tham lam tối thiểu giao dịch (greedy min-cash-flow):
    lặp lấy người nợ nhiều nhất trả cho người được nhận nhiều nhất tới
    khi hết nợ. Trả [{fromUserId, toUserId, amount}] (amount: int VND).

    Hàm pure — có test riêng với số thật 9.868.104 VND / 12 người.
    """
    debtors = sorted(
        ((uid, -bal) for uid, bal in balances.items() if bal < 0),
        key=lambda item: item[1],
        reverse=True,
    )
    creditors = sorted(
        ((uid, bal) for uid, bal in balances.items() if bal > 0),
        key=lambda item: item[1],
        reverse=True,
    )
    result: list[dict] = []
    i = j = 0
    while i < len(debtors) and j < len(creditors):
        debtor_id, owe = debtors[i]
        creditor_id, claim = creditors[j]
        amount = min(owe, claim)
        if amount > 0:
            result.append({
                "fromUserId": debtor_id,
                "toUserId": creditor_id,
                "amount": amount,
            })
        owe -= amount
        claim -= amount
        if owe == 0:
            i += 1
        else:
            debtors[i] = (debtor_id, owe)
        if claim == 0:
            j += 1
        else:
            creditors[j] = (creditor_id, claim)
    return result


def _trip_expenses_with_splits(db: Session, trip_id: str):
    expenses = (
        db.query(Expense).filter(Expense.trip_id == trip_id).all()
    )
    out = []
    for expense in expenses:
        splits = (
            db.query(ExpenseSplit)
            .filter(ExpenseSplit.expense_id == expense.id)
            .all()
        )
        out.append((expense, splits))
    return out


def _simplified_debts(db: Session, trip_id: str) -> list[dict]:
    balances = compute_balances(_trip_expenses_with_splits(db, trip_id))
    return simplify_debts(balances)


def _haversine_m(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    r = 6371000.0
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dlambda = math.radians(lng2 - lng1)
    a = (
        math.sin(dphi / 2) ** 2
        + math.cos(p1) * math.cos(p2) * math.sin(dlambda / 2) ** 2
    )
    return 2 * r * math.asin(math.sqrt(a))


def _segment_distance_m(segment: dict) -> float:
    """Độ dài 1 segment: ưu tiên field distanceM/distance_m, nếu không có
    thì tính haversine qua danh sách points [[lat, lng], ...]. THIẾT KẾ CỦA NHÓM."""
    if isinstance(segment, dict):
        raw = segment.get("distanceM", segment.get("distance_m"))
        if isinstance(raw, (int, float)) and raw > 0:
            return float(raw)
        points = segment.get("points") or []
        total = 0.0
        for a, b in zip(points, points[1:]):
            try:
                total += _haversine_m(float(a[0]), float(a[1]), float(b[0]), float(b[1]))
            except (TypeError, ValueError, IndexError):
                continue
        return total
    return 0.0


def _referral_expires_at(user: User) -> datetime | None:
    """MẶC ĐỊNH DEMO: mã hết hạn 30 ngày sau ngày tạo user (thiết kế API 2.31)."""
    if user.created_at is None:
        return None
    created = user.created_at
    if created.tzinfo is None:
        created = created.replace(tzinfo=timezone.utc)
    return created + timedelta(days=REFERRAL_VALID_DAYS)


def _checkins_rows(db: Session, user_id: str | None):
    """Đọc PHÒNG THỦ bảng "checkins" (cụm C): trả list dict các cột có
    mặt, hoặc None nếu bảng chưa tồn tại. Tên cột thật chưa biết nên chỉ
    dùng các cột nào có trong metadata."""
    table = _table("checkins")
    if table is None:
        return None
    cols = table.columns
    if "user_id" not in cols:
        return None
    try:
        query = db.query(table)
        if user_id is not None:
            query = query.filter(cols["user_id"] == user_id)
        if "created_at" in cols:
            query = query.order_by(cols["created_at"].desc())
        rows = query.all()
    except Exception:
        return []
    out = []
    for row in rows:
        item = {}
        for name in (
            "ward", "ward_name", "province", "province_name", "city",
            "place_name", "name", "lat", "latitude", "lng", "longitude",
            "place_id",
        ):
            if name in cols:
                item[name] = getattr(row, name)
        for name in ("created_at", "visited_at"):
            if name in cols:
                value = getattr(row, name)
                item["visited_at"] = value
                break
        out.append(item)
    # Bổ sung tích hợp: tra thành phố từ bảng places (cụm B) theo place_id
    # để passport tính được provinces (ward vẫn chưa có dữ liệu ở đâu).
    _enrich_city_from_places(db, out)
    return out


def _enrich_city_from_places(db: Session, items: list[dict]) -> None:
    """Tra city theo place_id từ bảng places (cụm B) nếu bảng tồn tại."""
    places_table = _table("places")
    if places_table is None or "city" not in places_table.columns:
        return
    place_ids = {item.get("place_id") for item in items if item.get("place_id")}
    if not place_ids:
        return
    try:
        rows = (
            db.query(places_table)
            .filter(places_table.columns["id"].in_(place_ids))
            .all()
        )
    except Exception:
        return
    city_by_id = {row.id: row.city for row in rows}
    for item in items:
        city = city_by_id.get(item.get("place_id"))
        if city and not item.get("city"):
            item["city"] = city


def _passport_from_checkins(entries: list[dict] | None) -> dict:
    """Tính passport từ check-in: visitedWards/provinces/stamps. THIẾT KẾ CỦA NHÓM."""
    if entries is None:
        return {
            "visitedWards": [],
            "provinces": [],
            "stamps": 0,
            "note": "Bảng checkins chưa tồn tại — trả hộ chiếu rỗng",
        }
    wards = []
    provinces = []
    for item in entries:
        ward = item.get("ward") or item.get("ward_name")
        if ward and ward not in wards:
            wards.append(ward)
        province = item.get("province") or item.get("province_name") or item.get("city")
        if province and province not in provinces:
            provinces.append(province)
    return {
        "visitedWards": wards,
        "provinces": provinces,
        "stamps": len(entries),
        "note": None,
    }


# ============================================================ expenses (OCR)
router_expenses = APIRouter(prefix="/v1/api/expenses", tags=["expenses"])


@router_expenses.post("/receipt-scan")
async def receipt_scan(
    file: UploadFile = File(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Quét hóa đơn bằng ảnh. MOCK OCR — chưa có OCR thật: file chỉ được
    lưu lại, amount/description/category luôn null, confidence 0.0.
    THIẾT KẾ CỦA NHÓM (thiết kế API)."""
    content = await file.read()
    max_bytes = settings.MAX_UPLOAD_MB * 1024 * 1024
    if len(content) == 0:
        raise HTTPException(status_code=400, detail="File ảnh trống")
    if len(content) > max_bytes:
        raise HTTPException(status_code=413, detail="File ảnh quá lớn")
    receipts_dir = os.path.join(settings.UPLOAD_DIR, "receipts")
    os.makedirs(receipts_dir, exist_ok=True)
    ext = os.path.splitext(file.filename or "")[1].lower()
    if ext not in {".jpg", ".jpeg", ".png", ".webp", ".heic"}:
        ext = ".jpg"
    filename = f"{new_uuid()}{ext}"
    with open(os.path.join(receipts_dir, filename), "wb") as out:
        out.write(content)
    scan = ReceiptScan(
        user_id=current_user.id,
        image_url=f"/uploads/receipts/{filename}",
        amount_minor=None,
        description=None,
        category=None,
        confidence=0.0,
    )
    db.add(scan)
    db.commit()
    db.refresh(scan)
    data = _dump(ReceiptScanOut.model_validate(scan))
    data["note"] = MOCK_NOTE
    return ok(data)


@router_expenses.get("/receipt-scan/me")
def my_receipt_scans(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
    skip_limit: tuple[int, int] = Depends(pagination),
):
    """Lịch sử quét hóa đơn của tôi. THIẾT KẾ CỦA NHÓM (thiết kế API)."""
    skip, limit = skip_limit
    query = (
        db.query(ReceiptScan)
        .filter(ReceiptScan.user_id == current_user.id)
        .order_by(ReceiptScan.created_at.desc())
    )
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    items = []
    for row in rows:
        data = _dump(ReceiptScanOut.model_validate(row))
        data["note"] = MOCK_NOTE
        items.append(data)
    return page(items, total, skip, limit)


# ======================================================= personal-expenses
router_personal = APIRouter(prefix="/v1/api/personal-expenses", tags=["personal-expenses"])


@router_personal.get("")
def list_personal_expenses(
    trip_id: str | None = Query(default=None, alias="tripId"),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
    skip_limit: tuple[int, int] = Depends(pagination),
):
    """Danh sách chi phí, lọc theo trip. THIẾT KẾ CỦA NHÓM (thiết kế API).
    Không có tripId → chỉ chi phí do tôi trả."""
    skip, limit = skip_limit
    if trip_id:
        _check_trip_access(db, trip_id, current_user.id)
        query = db.query(Expense).filter(Expense.trip_id == trip_id)
    else:
        query = db.query(Expense).filter(Expense.payer_id == current_user.id)
    query = query.order_by(Expense.date.desc(), Expense.created_at.desc())
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_expense_out(r, db) for r in rows], total, skip, limit)


@router_personal.get("/budget")
def expense_budget(
    trip_id: str = Query(alias="tripId"),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Bổ sung + THIẾT KẾ CỦA NHÓM: thiết kế API 2.12 ghi endpoint trả BudgetOverview
    chưa xác định — bổ sung endpoint này. Bảng phân bổ 4 nhóm (Ăn uống /
    Di chuyển / Hoạt động / Khác) theo giao diện ở đầu tab Lịch trình;
    Lưu trú + Mua sắm gộp vào "Khác". perPerson = total / số member
    (rỗng nếu chưa biết member thì chia cho số người đã tham gia chi)."""
    _check_trip_access(db, trip_id, current_user.id)
    expenses = db.query(Expense).filter(Expense.trip_id == trip_id).all()
    total = sum(e.amount_minor for e in expenses)
    by_category = {name: 0 for name in BUDGET_CATEGORIES}
    for e in expenses:
        by_category[BUDGET_CATEGORY_MAP.get(e.category, "Khác")] += e.amount_minor
    members = _trip_members(db, trip_id)
    participants = {e.payer_id for e in expenses}
    for e in expenses:
        for s in db.query(ExpenseSplit).filter(
            ExpenseSplit.expense_id == e.id
        ).all():
            participants.add(s.user_id)
    member_count = len(members) if members else len(participants)
    per_person = total // member_count if member_count else 0
    return ok(_dump(BudgetOverviewOut(
        total=total,
        per_person=per_person,
        by_category=by_category,
        member_count=member_count,
    )))


@router_personal.post("")
def create_personal_expense(
    payload: ExpenseCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Thêm 1 chi phí + chia đều cho splitWith (rỗng = chỉ mình tôi).
    Phần dư do chia không hết dồn cho người trả. Chỉ member của trip mới
    được thêm (kiểm tra bảng trip_members nếu có — phòng thủ như cụm A).
    THIẾT KẾ CỦA NHÓM (thiết kế API)."""
    _check_trip_access(db, payload.trip_id, current_user.id)
    receipt_url = None
    if payload.receipt_id:
        scan = db.get(ReceiptScan, payload.receipt_id)
        if scan is None:
            raise HTTPException(status_code=404, detail="Không tìm thấy hóa đơn đã quét")
        receipt_url = scan.image_url
    participants = payload.split_with or [current_user.id]
    for uid in participants:
        if db.get(User, uid) is None:
            raise HTTPException(
                status_code=404, detail=f"Không tìm thấy người dùng {uid}"
            )
    expense = Expense(
        trip_id=payload.trip_id,
        payer_id=current_user.id,
        amount_minor=payload.amount,
        currency=payload.currency,
        description=payload.description,
        category=payload.category,
        date=payload.date,
        receipt_url=receipt_url,
    )
    db.add(expense)
    db.flush()
    shares = _split_shares(payload.amount, participants, current_user.id)
    for uid, share in shares.items():
        db.add(ExpenseSplit(
            expense_id=expense.id, user_id=uid, share_minor=share,
        ))
    db.commit()
    db.refresh(expense)
    return ok(_expense_out(expense, db))


@router_personal.patch("/{expense_id}")
def update_personal_expense(
    expense_id: str,
    payload: ExpenseUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Sửa 1 chi phí — chỉ người trả mới sửa được. Nếu đổi amount thì
    chia lại đều cho những người đã tham gia split cũ. THIẾT KẾ CỦA NHÓM."""
    expense = db.get(Expense, expense_id)
    if expense is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy chi phí")
    if expense.payer_id != current_user.id:
        raise HTTPException(
            status_code=403, detail="Chỉ người trả mới được sửa chi phí này"
        )
    data = payload.model_dump(exclude_unset=True)
    if "amount" in data and data["amount"] is not None:
        expense.amount_minor = data["amount"]
    if "currency" in data and data["currency"] is not None:
        expense.currency = data["currency"]
    if "description" in data and data["description"] is not None:
        expense.description = data["description"]
    if "category" in data and data["category"] is not None:
        expense.category = data["category"]
    if "date" in data and data["date"] is not None:
        expense.date = data["date"]
    if "amount" in data and data["amount"] is not None:
        # Chia lại đều theo người tham gia split cũ.
        old_splits = (
            db.query(ExpenseSplit)
            .filter(ExpenseSplit.expense_id == expense.id)
            .all()
        )
        participants = [s.user_id for s in old_splits] or [expense.payer_id]
        shares = _split_shares(expense.amount_minor, participants, expense.payer_id)
        for split in old_splits:
            split.share_minor = shares.get(split.user_id, 0)
    db.commit()
    db.refresh(expense)
    return ok(_expense_out(expense, db))


@router_personal.delete("/{expense_id}")
def delete_personal_expense(
    expense_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Xóa 1 chi phí — chỉ người trả mới xóa được; xóa cả split của nó.
    THIẾT KẾ CỦA NHÓM."""
    expense = db.get(Expense, expense_id)
    if expense is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy chi phí")
    if expense.payer_id != current_user.id:
        raise HTTPException(
            status_code=403, detail="Chỉ người trả mới được xóa chi phí này"
        )
    db.delete(expense)
    db.commit()
    return ok({"deleted": True, "id": expense_id})


# ============================================================== settlements
router_settlements = APIRouter(prefix="/v1/api/settlements", tags=["settlements"])


@router_settlements.get("")
def get_settlements(
    trip_id: str = Query(alias="tripId"),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Quyết toán của 1 trip: chạy thuật toán Splitwise trên expense của
    trip, trả danh sách khoản nợ đã tối giản — KHÔNG lưu DB, tính trực
    tiếp. THIẾT KẾ CỦA NHÓM (thiết kế API)."""
    _check_trip_access(db, trip_id, current_user.id)
    debts = _simplified_debts(db, trip_id)
    return ok([_dump(SettlementDebtOut.model_validate(d)) for d in debts])


@router_settlements.post("")
def create_or_confirm_settlement(
    payload: SettlementRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """2 hành vi (THIẾT KẾ CỦA NHÓM theo tên endpoint):
    - {tripId}: tính lại quyết toán + LƯU thành SettlementRecord (xóa
      record pending cũ của trip rồi lưu mới).
    - {settlementId, paid: true}: xác nhận đã trả 1 khoản → status "paid".
    """
    if payload.settlement_id:
        record = db.get(SettlementRecord, payload.settlement_id)
        if record is None:
            raise HTTPException(status_code=404, detail="Không tìm thấy khoản quyết toán")
        if payload.paid is not True:
            raise HTTPException(
                status_code=400, detail="Chỉ hỗ trợ xác nhận đã trả (paid: true)"
            )
        if (
            record.from_user_id != current_user.id
            and record.to_user_id != current_user.id
        ):
            raise HTTPException(
                status_code=403, detail="Bạn không liên quan tới khoản quyết toán này"
            )
        record.status = "paid"
        db.commit()
        db.refresh(record)
        return ok(_settlement_out(record))
    if payload.trip_id:
        _check_trip_access(db, payload.trip_id, current_user.id)
        debts = _simplified_debts(db, payload.trip_id)
        db.query(SettlementRecord).filter(
            SettlementRecord.trip_id == payload.trip_id,
            SettlementRecord.status == "pending",
        ).delete()
        rows = []
        for debt in debts:
            row = SettlementRecord(
                trip_id=payload.trip_id,
                from_user_id=debt["fromUserId"],
                to_user_id=debt["toUserId"],
                amount_minor=debt["amount"],
                status="pending",
            )
            db.add(row)
            rows.append(row)
        db.commit()
        for row in rows:
            db.refresh(row)
        return ok([_settlement_out(r) for r in rows])
    raise HTTPException(
        status_code=422, detail="Thiếu tripId hoặc settlementId"
    )


# ==================================================================== wallet
router_wallet = APIRouter(prefix="/v1/api/wallet", tags=["wallet"])


@router_wallet.get("")
def get_wallet(
    trip_id: str | None = Query(default=None, alias="tripId"),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Ví của tôi: expenses, debts, tổng theo nhóm/tiền tệ.
    THIẾT KẾ CỦA NHÓM (thiết kế API)."""
    if trip_id:
        _check_trip_access(db, trip_id, current_user.id)
        expenses = db.query(Expense).filter(Expense.trip_id == trip_id).all()
        debts = _simplified_debts(db, trip_id)
    else:
        expenses = (
            db.query(Expense)
            .filter(Expense.payer_id == current_user.id)
            .order_by(Expense.date.desc())
            .all()
        )
        pending = (
            db.query(SettlementRecord)
            .filter(
                SettlementRecord.status == "pending",
                (
                    (SettlementRecord.from_user_id == current_user.id)
                    | (SettlementRecord.to_user_id == current_user.id)
                ),
            )
            .all()
        )
        debts = [
            {
                "fromUserId": r.from_user_id,
                "toUserId": r.to_user_id,
                "amount": r.amount_minor,
            }
            for r in pending
        ]
    category_summary: dict[str, int] = {}
    currency_summary: dict[str, int] = {}
    for e in expenses:
        category_summary[e.category] = category_summary.get(e.category, 0) + e.amount_minor
        currency_summary[e.currency] = currency_summary.get(e.currency, 0) + e.amount_minor
    return ok(_dump(WalletOut(
        expenses=[_expense_out(e, db) for e in expenses],
        debts=[SettlementDebtOut.model_validate(d) for d in debts],
        category_summary=category_summary,
        currency_summary=currency_summary,
    )))


@router_wallet.get("/converted")
def get_wallet_converted(
    currency: str = Query(default="USD"),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Ví quy đổi sang 1 tiền tệ khác bằng BẢNG TỶ GIÁ MOCK cố định trong
    code — tỷ giá không phải thật. THIẾT KẾ CỦA NHÓM (thiết kế API)."""
    code = currency.strip().upper()
    if code not in MOCK_FX_RATES_VND_PER_UNIT:
        raise HTTPException(
            status_code=400, detail=f"Không hỗ trợ tiền tệ {code}"
        )
    total_vnd = (
        db.query(func.coalesce(func.sum(Expense.amount_minor), 0))
        .filter(Expense.payer_id == current_user.id)
        .scalar()
        or 0
    )
    rate = float(MOCK_FX_RATES_VND_PER_UNIT[code])
    converted = round(int(total_vnd) / rate, 2) if rate else 0.0
    return ok(_dump(WalletConvertedOut(
        currency=code,
        total_vnd=int(total_vnd),
        converted_amount=converted,
        rate=rate,
        note="MOCK — tỷ giá cố định trong code, không phải tỷ giá thật",
    )))


@router_wallet.get("/reminders")
def get_wallet_reminders(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
    skip_limit: tuple[int, int] = Depends(pagination),
):
    """Danh sách nhắc nợ: SettlementRecord pending của các trip tôi tham
    gia (tôi nợ người khác hoặc người khác nợ tôi). THIẾT KẾ CỦA NHÓM (2.14)."""
    skip, limit = skip_limit
    query = (
        db.query(SettlementRecord)
        .filter(
            SettlementRecord.status == "pending",
            (
                (SettlementRecord.from_user_id == current_user.id)
                | (SettlementRecord.to_user_id == current_user.id)
            ),
        )
        .order_by(SettlementRecord.created_at.desc())
    )
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_settlement_out(r) for r in rows], total, skip, limit)


# ======================================================================== me
router_me = APIRouter(prefix="/v1/api/me", tags=["me"])


@router_me.get("/stars")
def get_my_stars(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
    skip_limit: tuple[int, int] = Depends(pagination),
):
    """Ví sao của tôi: số dư + lịch sử giao dịch (phân trang).
    THIẾT KẾ CỦA NHÓM (thiết kế API)."""
    skip, limit = skip_limit
    query = (
        db.query(StarTransaction)
        .filter(StarTransaction.user_id == current_user.id)
        .order_by(StarTransaction.created_at.desc())
    )
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    data = _dump(StarWalletOut(
        balance=get_star_balance(db, current_user.id),
        transactions=[StarTransactionOut.model_validate(r) for r in rows],
        total=total,
        skip=skip,
        limit=limit,
    ))
    return ok(data, meta={"total": total, "skip": skip, "limit": limit})


@router_me.post("/stars/exchange")
def exchange_stars(
    payload: StarExchangeRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Đổi sao. MẶC ĐỊNH DEMO: chưa biết đổi sao lấy gì (StarExchangeTerms
    chưa rõ) nên chỉ trừ sao + ghi transaction lý do "exchange". Không đủ
    sao → 402. THIẾT KẾ CỦA NHÓM (thiết kế API)."""
    success = deduct_stars(
        db, current_user.id, payload.amount, "exchange",
        ref_type="star_exchange",
    )
    if not success:
        raise HTTPException(status_code=402, detail="Không đủ sao để đổi")
    db.commit()
    return ok(_dump(StarExchangeOut(
        balance=get_star_balance(db, current_user.id),
        exchanged=payload.amount,
        note=(
            "MẶC ĐỊNH DEMO — chưa biết đổi sao lấy quyền lợi gì "
            "(StarExchangeTerms chưa rõ); chỉ trừ sao + ghi transaction."
        ),
    )))


@router_me.get("/ai-credits")
def get_my_ai_credits(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Ví AI credits của tôi. THIẾT KẾ CỦA NHÓM (thiết kế API)."""
    return ok(_dump(AiCreditWalletOut(
        balance=get_ai_credit_balance(db, current_user.id),
    )))


@router_me.get("/ai-credits/transactions")
def get_my_ai_credit_transactions(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
    skip_limit: tuple[int, int] = Depends(pagination),
):
    """Lịch sử giao dịch AI credits (phân trang). THIẾT KẾ CỦA NHÓM (2.26)."""
    skip, limit = skip_limit
    query = (
        db.query(AiCreditTransaction)
        .filter(AiCreditTransaction.user_id == current_user.id)
        .order_by(AiCreditTransaction.created_at.desc())
    )
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    items = [_dump(AiCreditTransactionOut.model_validate(r)) for r in rows]
    return page(items, total, skip, limit)


@router_me.get("/subscription")
def get_my_subscription(
    current_user: User = Depends(get_current_user),
):
    """Gói PRO của tôi. THIẾT KẾ CỦA NHÓM (thiết kế API)."""
    pro_days_left = None
    if current_user.pro_until is not None:
        until = current_user.pro_until
        if until.tzinfo is None:
            until = until.replace(tzinfo=timezone.utc)
        delta = until - datetime.now(timezone.utc)
        pro_days_left = max(0, delta.days)
    return ok(_dump(SubscriptionOut(
        is_pro=bool(current_user.is_pro),
        pro_until=current_user.pro_until,
        pro_days_left=pro_days_left,
    )))


@router_me.get("/tracks")
def list_my_tracks(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
    skip_limit: tuple[int, int] = Depends(pagination),
):
    """Các track GPS tôi đã ghi (theo ngày). THIẾT KẾ CỦA NHÓM (thiết kế API)."""
    skip, limit = skip_limit
    query = (
        db.query(TrackDay)
        .filter(TrackDay.user_id == current_user.id)
        .order_by(TrackDay.day.desc())
    )
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_track_out(r) for r in rows], total, skip, limit)


def _track_out(row: TrackDay) -> dict:
    return _dump(TrackDayOut(
        id=row.id,
        user_id=row.user_id,
        day=row.day,
        distance_m=row.distance_m,
        segments=row.segments_list,
        visits=row.visits_list,
    ))


@router_me.post("/tracks")
def create_track(
    payload: TrackDayCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Upload track GPS 1 ngày. distance_m = tổng độ dài segments nếu
    client không gửi (tính từ distanceM từng segment, hoặc haversine qua
    points). THIẾT KẾ CỦA NHÓM (thiết kế API)."""
    distance_m = payload.distance_m
    if distance_m is None:
        distance_m = int(sum(_segment_distance_m(s) for s in payload.segments))
    row = TrackDay(
        user_id=current_user.id,
        day=payload.day,
        distance_m=distance_m,
        segments=json.dumps(payload.segments, ensure_ascii=False),
        visits=json.dumps(payload.visits, ensure_ascii=False),
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return ok(_track_out(row))


@router_me.get("/quest-runs")
def list_my_quest_runs(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
    skip_limit: tuple[int, int] = Depends(pagination),
):
    """Lượt chơi quest của tôi. PHÒNG THỦ: bảng "quest_runs" thuộc cụm E —
    nếu có trong metadata thì trả lượt chơi của tôi, không có thì trả []
    kèm meta note. THIẾT KẾ CỦA NHÓM (thiết kế API)."""
    skip, limit = skip_limit
    table = _table("quest_runs")
    if table is None or "user_id" not in table.columns:
        return ok([], meta={"note": "Bảng quest_runs chưa tồn tại — trả danh sách rỗng"})
    try:
        query = db.query(table).filter(table.columns["user_id"] == current_user.id)
        if "created_at" in table.columns:
            query = query.order_by(table.columns["created_at"].desc())
        total = query.count()
        rows = query.offset(skip).limit(limit).all()
    except Exception:
        return ok([], meta={"note": "Không đọc được bảng quest_runs — trả danh sách rỗng"})
    items = []
    for row in rows:
        item = {}
        for column in table.columns:
            value = getattr(row, column.name)
            if isinstance(value, datetime):
                value = value.isoformat()
            item[column.name] = value
        items.append(item)
    return page(items, total, skip, limit)


@router_me.get("/privacy-zones")
def list_my_privacy_zones(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
    skip_limit: tuple[int, int] = Depends(pagination),
):
    """Vùng riêng tư của tôi. THIẾT KẾ CỦA NHÓM (thiết kế API)."""
    skip, limit = skip_limit
    query = (
        db.query(PrivacyZone)
        .filter(PrivacyZone.user_id == current_user.id)
        .order_by(PrivacyZone.created_at.desc())
    )
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    items = [_dump(PrivacyZoneOut.model_validate(r)) for r in rows]
    return page(items, total, skip, limit)


@router_me.post("/privacy-zones")
def create_privacy_zone(
    payload: PrivacyZoneCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Thêm 1 vùng riêng tư. THIẾT KẾ CỦA NHÓM (thiết kế API)."""
    zone = PrivacyZone(
        user_id=current_user.id,
        name=payload.name,
        lat=payload.lat,
        lng=payload.lng,
        radius_m=payload.radius_m,
    )
    db.add(zone)
    db.commit()
    db.refresh(zone)
    return ok(_dump(PrivacyZoneOut.model_validate(zone)))


# =================================================================== passport
router_passport = APIRouter(prefix="/v1/api/passport", tags=["passport"])


@router_passport.get("")
def get_my_passport(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Hộ chiếu của tôi. THIẾT KẾ CỦA NHÓM (thiết kế API): tính PHÒNG THỦ từ
    bảng "checkins" (cụm C) nếu có (nơi đã check-in có location_verified)
    — không có bảng thì trả rỗng kèm meta note."""
    entries = _checkins_rows(db, current_user.id)
    data = _passport_from_checkins(entries)
    meta = {"note": data["note"]} if data.get("note") else None
    return ok(_dump(PassportOut(**{k: v for k, v in data.items() if k != "note"})), meta=meta)


@router_passport.get("/timeline")
def get_passport_timeline(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
    skip_limit: tuple[int, int] = Depends(pagination),
):
    """Timeline hộ chiếu (theo thời gian đã đến từng nơi). THIẾT KẾ CỦA NHÓM (2.27)."""
    skip, limit = skip_limit
    entries = _checkins_rows(db, current_user.id)
    if entries is None:
        return ok([], meta={"note": "Bảng checkins chưa tồn tại — trả danh sách rỗng"})
    items = []
    for item in entries:
        visited_at = item.get("visited_at")
        if isinstance(visited_at, str):
            try:
                visited_at = datetime.fromisoformat(visited_at)
            except ValueError:
                visited_at = None
        items.append(_dump(PassportTimelineItem(
            ward=item.get("ward") or item.get("ward_name"),
            province=item.get("province") or item.get("province_name") or item.get("city"),
            place_name=item.get("place_name") or item.get("name"),
            lat=item.get("lat", item.get("latitude")),
            lng=item.get("lng", item.get("longitude")),
            visited_at=visited_at,
        )))
    total = len(items)
    return page(items[skip:skip + limit], total, skip, limit)


@router_passport.get("/map")
def get_passport_map(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Bản đồ hộ chiếu (điểm đã đến trên bản đồ). THIẾT KẾ CỦA NHÓM (2.27)."""
    entries = _checkins_rows(db, current_user.id)
    if entries is None:
        return ok({"points": []}, meta={"note": "Bảng checkins chưa tồn tại — trả danh sách rỗng"})
    points = [
        {
            "lat": item.get("lat", item.get("latitude")),
            "lng": item.get("lng", item.get("longitude")),
            "name": item.get("place_name") or item.get("name")
            or item.get("ward") or item.get("ward_name"),
            "ward": item.get("ward") or item.get("ward_name"),
            "province": item.get("province") or item.get("province_name") or item.get("city"),
        }
        for item in entries
    ]
    return ok({"points": points})


@router_passport.get("/locations-map")
def get_passport_locations_map(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Bản đồ vị trí đã đến. THIẾT KẾ CỦA NHÓM (thiết kế API) — cùng nguồn
    dữ liệu checkins như /passport/map, định dạng theo vị trí."""
    entries = _checkins_rows(db, current_user.id)
    if entries is None:
        return ok({"locations": []}, meta={"note": "Bảng checkins chưa tồn tại — trả danh sách rỗng"})
    locations = [
        {
            "lat": item.get("lat", item.get("latitude")),
            "lng": item.get("lng", item.get("longitude")),
            "name": item.get("place_name") or item.get("name")
            or item.get("ward") or item.get("ward_name"),
            "visitedAt": (
                item["visited_at"].isoformat()
                if isinstance(item.get("visited_at"), datetime)
                else item.get("visited_at")
            ),
        }
        for item in entries
    ]
    return ok({"locations": locations})


@router_passport.get("/users/{user_id}")
def get_user_passport(
    user_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Hộ chiếu công khai của user khác (cùng logic, lọc theo user_id).
    THIẾT KẾ CỦA NHÓM (thiết kế API)."""
    if db.get(User, user_id) is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy người dùng")
    entries = _checkins_rows(db, user_id)
    data = _passport_from_checkins(entries)
    meta = {"note": data["note"]} if data.get("note") else None
    return ok(_dump(PassportOut(**{k: v for k, v in data.items() if k != "note"})), meta=meta)


# ================================================================== referrals
router_referrals = APIRouter(prefix="/v1/api/referrals", tags=["referrals"])


@router_referrals.post("/apply-code")
def apply_referral_code(
    payload: ReferralApplyRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Nhập mã giới thiệu của người khác. THIẾT KẾ CỦA NHÓM (thiết kế API).
    KHÔNG cộng sao thưởng — số sao thưởng chưa biết (ghi rõ trong note).
    Mã sai → 404; mã của mình → 400; mã đã dùng / đã nhập mã rồi → 409."""
    code = payload.code.strip().upper()
    if not code:
        raise HTTPException(status_code=400, detail="Mã giới thiệu trống")
    owner = (
        db.query(User).filter(User.referral_code == code).first()
    )
    if owner is None:
        raise HTTPException(status_code=404, detail="Mã giới thiệu không tồn tại")
    if owner.id == current_user.id:
        raise HTTPException(
            status_code=400, detail="Không thể nhập mã giới thiệu của chính mình"
        )
    already_used = (
        db.query(Referral).filter(Referral.code == code).first()
    )
    if already_used is not None:
        raise HTTPException(status_code=409, detail="Mã giới thiệu này đã được dùng")
    my_previous = (
        db.query(Referral)
        .filter(Referral.used_by_id == current_user.id)
        .first()
    )
    if my_previous is not None:
        raise HTTPException(status_code=409, detail="Bạn đã nhập mã giới thiệu rồi")
    referral = Referral(
        code=code,
        owner_id=owner.id,
        used_by_id=current_user.id,
        used_at=datetime.now(timezone.utc),
    )
    db.add(referral)
    db.commit()
    db.refresh(referral)
    return ok(_dump(ReferralStatusOut(
        success=True,
        code=code,
        expires_at=_referral_expires_at(owner),
        note=(
            "THIẾT KẾ CỦA NHÓM — chưa cộng sao thưởng: số sao thưởng khi nhập mã "
            "chưa biết, đối chiếu khi có dữ liệu thật."
        ),
    )))


@router_referrals.get("/status")
def get_referral_status(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Trạng thái giới thiệu của tôi: mã của tôi, ai đã nhập mã tôi, hạn
    dùng. THIẾT KẾ CỦA NHÓM (thiết kế API). expiresAt là MẶC ĐỊNH DEMO: mã hết
    hạn 30 ngày sau ngày tạo user."""
    rows = (
        db.query(Referral)
        .filter(Referral.owner_id == current_user.id)
        .order_by(Referral.created_at.desc())
        .all()
    )
    used_by = []
    for row in rows:
        if row.used_by_id:
            user = db.get(User, row.used_by_id)
            used_by.append({
                "userId": row.used_by_id,
                "username": user.username if user else None,
                "displayName": user.display_name if user else None,
                "usedAt": row.used_at.isoformat() if row.used_at else None,
            })
    return ok(_dump(ReferralStatusOut(
        success=True,
        code=current_user.referral_code,
        expires_at=_referral_expires_at(current_user),
        my_code=current_user.referral_code,
        used_by=used_by,
        note=(
            "MẶC ĐỊNH DEMO — expiresAt = ngày tạo tài khoản + 30 ngày; "
            "số sao thưởng chưa biết nên không cộng sao."
        ),
    )))


# ------------------------------------------------------------------- exports
routers = [
    router_expenses,
    router_personal,
    router_settlements,
    router_wallet,
    router_me,
    router_passport,
    router_referrals,
]

# Router gộp để test cụm độc lập dùng build_client(router, db) theo
# CONVENTIONS.md mục 7 (main app gắn qua routers_registry ở bước tích hợp).
router = APIRouter()
for _sub in routers:
    router.include_router(_sub)
