"""Logic ví sao / AI credits dùng chung.

Quy tắc từ thiết kế (đã biết):
- Mở trip mới tốn 10 sao (TRIP_CREATE_STAR_COST).
- Check-in: tối đa 50 sao/ngày (DAILY_STAR_CAP). Công thức thưởng theo mức
  xác thực CHƯA BIẾT — dùng bảng MẶC ĐỊNH DEMO dưới đây, ghi rõ trong code
  và README, sửa lại khi có dữ liệu thật. TUYỆT ĐỐI KHÔNG dùng "+10 sao"
  cho check-in (10 sao là phí mở trip mới — xem thiết kế).
- AI trip "tốn AI credits" nhưng không nêu số — chi phí lấy từ
  settings.AI_TRIP_CREDIT_COST (mặc định 1, MẶC ĐỊNH DEMO).
"""
from datetime import datetime, timezone

from sqlalchemy import func
from sqlalchemy.orm import Session

from app.config import settings
from app.economy_models import (
    AiCreditTransaction,
    AiCreditWallet,
    StarTransaction,
    StarWallet,
)

# MẶC ĐỊNH DEMO — công thức thưởng check-in (chưa biết công thức thật):
# ảnh chụp trong app + vị trí đã xác thực được nhiều nhất, ảnh thư viện ít hơn.
CHECKIN_STAR_TABLE = {
    ("camera", True): 5,
    ("camera", False): 3,
    ("library", True): 2,
    ("library", False): 1,
}


def checkin_stars_for(photo_source: str, location_verified: bool) -> int:
    return CHECKIN_STAR_TABLE.get((photo_source, location_verified), 1)


def get_or_create_star_wallet(db: Session, user_id: str) -> StarWallet:
    wallet = db.get(StarWallet, user_id)
    if wallet is None:
        wallet = StarWallet(user_id=user_id, balance=0)
        db.add(wallet)
        db.flush()
    return wallet


def get_star_balance(db: Session, user_id: str) -> int:
    wallet = db.get(StarWallet, user_id)
    return wallet.balance if wallet else 0


def _earned_today(db: Session, user_id: str) -> int:
    """Tổng sao đã KIẾM trong ngày hôm nay (UTC) — phục vụ giới hạn 50/ngày.

    Không tính khoản tặng lúc đăng ký (reason="starter"): đó là quà tặng,
    không phải sao kiếm được — nếu tính thì user mới đăng ký sẽ không bao
    giờ nhận được sao check-in trong ngày đầu tiên.
    """
    today = datetime.now(timezone.utc).date()
    start = datetime(today.year, today.month, today.day, tzinfo=timezone.utc)
    total = (
        db.query(func.coalesce(func.sum(StarTransaction.amount), 0))
        .filter(
            StarTransaction.user_id == user_id,
            StarTransaction.amount > 0,
            StarTransaction.reason != "starter",
            StarTransaction.created_at >= start,
        )
        .scalar()
    )
    return int(total or 0)


def award_stars(
    db: Session, user_id: str, amount: int, reason: str,
    ref_type: str | None = None, ref_id: str | None = None,
) -> int:
    """Cộng sao, tôn trọng giới hạn 50 sao/ngày. Trả về số sao thực cộng."""
    if amount <= 0:
        return 0
    remaining = settings.DAILY_STAR_CAP - _earned_today(db, user_id)
    awarded = max(0, min(amount, remaining))
    if awarded == 0:
        return 0
    wallet = get_or_create_star_wallet(db, user_id)
    wallet.balance += awarded
    db.add(StarTransaction(
        user_id=user_id, amount=awarded, reason=reason,
        ref_type=ref_type, ref_id=ref_id,
    ))
    db.flush()
    return awarded


def deduct_stars(
    db: Session, user_id: str, amount: int, reason: str,
    ref_type: str | None = None, ref_id: str | None = None,
) -> bool:
    """Trừ sao. Trả False nếu không đủ số dư (không trừ gì cả)."""
    if amount <= 0:
        return True
    wallet = get_or_create_star_wallet(db, user_id)
    if wallet.balance < amount:
        return False
    wallet.balance -= amount
    db.add(StarTransaction(
        user_id=user_id, amount=-amount, reason=reason,
        ref_type=ref_type, ref_id=ref_id,
    ))
    db.flush()
    return True


def get_or_create_ai_wallet(db: Session, user_id: str) -> AiCreditWallet:
    wallet = db.get(AiCreditWallet, user_id)
    if wallet is None:
        wallet = AiCreditWallet(user_id=user_id, balance=0)
        db.add(wallet)
        db.flush()
    return wallet


def get_ai_credit_balance(db: Session, user_id: str) -> int:
    wallet = db.get(AiCreditWallet, user_id)
    return wallet.balance if wallet else 0


def deduct_ai_credits(
    db: Session, user_id: str, amount: int, reason: str,
    ref_type: str | None = None, ref_id: str | None = None,
) -> bool:
    if amount <= 0:
        return True
    wallet = get_or_create_ai_wallet(db, user_id)
    if wallet.balance < amount:
        return False
    wallet.balance -= amount
    db.add(AiCreditTransaction(
        user_id=user_id, amount=-amount, reason=reason,
        ref_type=ref_type, ref_id=ref_id,
    ))
    db.flush()
    return True


def award_ai_credits(
    db: Session, user_id: str, amount: int, reason: str,
    ref_type: str | None = None, ref_id: str | None = None,
) -> int:
    if amount <= 0:
        return 0
    wallet = get_or_create_ai_wallet(db, user_id)
    wallet.balance += amount
    db.add(AiCreditTransaction(
        user_id=user_id, amount=amount, reason=reason,
        ref_type=ref_type, ref_id=ref_id,
    ))
    db.flush()
    return amount
