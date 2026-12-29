"""Schemas cụm D: tiền bạc (expenses, settlements, wallet, referrals, me, passport).

Mọi shape là THIẾT KẾ CỦA NHÓM theo thiết kế API docs/API_CONTRACT.md mục 2.11–2.14,
2.26, 2.27, 2.31 — chưa kiểm chứng bằng dữ liệu thật. JSON trả về dạng
camelCase qua CamelModel (xem app/schemas_base.py).
"""
from datetime import date as date_type
from datetime import datetime
from typing import Literal

from pydantic import ConfigDict, Field

from app.schemas_base import CamelModel

ExpenseCategory = Literal[
    "Ăn uống", "Di chuyển", "Lưu trú", "Hoạt động", "Mua sắm", "Khác",
]


# ------------------------------------------------------------------ expenses
class ExpenseSplitOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    expense_id: str
    user_id: str
    share_minor: int
    share: int | None = None
    settled: bool = False


class ExpenseOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    trip_id: str
    payer_id: str
    amount_minor: int
    amount: int | None = None
    currency: str = "VND"
    description: str = ""
    category: str = "Khác"
    date: date_type
    receipt_url: str | None = None
    created_at: datetime | None = None
    splits: list[ExpenseSplitOut] = []


class ExpenseCreate(CamelModel):
    trip_id: str
    amount: int = Field(gt=0)
    currency: str = "VND"
    description: str = ""
    category: ExpenseCategory = "Khác"
    date: date_type
    split_with: list[str] = Field(default_factory=list)
    receipt_id: str | None = None


class ExpenseUpdate(CamelModel):
    amount: int | None = Field(default=None, gt=0)
    currency: str | None = None
    description: str | None = None
    category: ExpenseCategory | None = None
    date: date_type | None = None


class ReceiptScanOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    user_id: str
    image_url: str
    amount_minor: int | None = None
    description: str | None = None
    category: str | None = None
    confidence: float = 0.0
    created_at: datetime | None = None
    note: str | None = None


class BudgetOverviewOut(CamelModel):
    """Bổ sung + THIẾT KẾ CỦA NHÓM: thiết kế API 2.12 ghi endpoint trả BudgetOverview
    chưa xác định — bổ sung GET /personal-expenses/budget."""

    total: int
    per_person: int
    by_category: dict[str, int]
    member_count: int = 0


# ---------------------------------------------------------------- settlements
class SettlementDebtOut(CamelModel):
    """Một khoản nợ đã tối giản: fromUserId nợ toUserId amount (VND)."""

    from_user_id: str
    to_user_id: str
    amount: int


class SettlementRecordOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    trip_id: str
    from_user_id: str
    to_user_id: str
    amount_minor: int
    amount: int | None = None
    status: str = "pending"
    created_at: datetime | None = None


class SettlementRequest(CamelModel):
    """POST /settlements — 2 hành vi (THIẾT KẾ CỦA NHÓM theo tên endpoint):
    {tripId} → tính lại + lưu SettlementRecord; {settlementId, paid: true}
    → xác nhận đã trả 1 khoản."""

    trip_id: str | None = None
    settlement_id: str | None = None
    paid: bool | None = None


# ---------------------------------------------------------------------- wallet
class WalletOut(CamelModel):
    expenses: list[ExpenseOut] = []
    debts: list[SettlementDebtOut] = []
    category_summary: dict[str, int] = {}
    currency_summary: dict[str, int] = {}


class WalletConvertedOut(CamelModel):
    currency: str
    total_vnd: int
    converted_amount: float
    rate: float
    note: str | None = None


# -------------------------------------------------------------------------- me
class StarTransactionOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    user_id: str
    amount: int
    reason: str = ""
    ref_type: str | None = None
    ref_id: str | None = None
    created_at: datetime | None = None


class StarWalletOut(CamelModel):
    balance: int
    transactions: list[StarTransactionOut] = []
    total: int = 0
    skip: int = 0
    limit: int = 20


class StarExchangeRequest(CamelModel):
    amount: int = Field(gt=0)


class StarExchangeOut(CamelModel):
    balance: int
    exchanged: int
    note: str | None = None


class AiCreditTransactionOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    user_id: str
    amount: int
    reason: str = ""
    ref_type: str | None = None
    ref_id: str | None = None
    created_at: datetime | None = None


class AiCreditWalletOut(CamelModel):
    balance: int


class SubscriptionOut(CamelModel):
    is_pro: bool = False
    pro_until: datetime | None = None
    pro_days_left: int | None = None


class TrackDayOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    user_id: str
    day: date_type
    distance_m: int = 0
    segments: list = []
    visits: list = []


class TrackDayCreate(CamelModel):
    """segments[]: mỗi segment THIẾT KẾ CỦA NHÓM có thể có `distanceM` hoặc
    `points` [[lat, lng], ...] — server tự tính distance_m nếu thiếu."""

    day: date_type
    distance_m: int | None = Field(default=None, ge=0)
    segments: list = []
    visits: list = []


class PrivacyZoneOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    user_id: str
    name: str = ""
    lat: float
    lng: float
    radius_m: int
    created_at: datetime | None = None


class PrivacyZoneCreate(CamelModel):
    name: str = ""
    lat: float = Field(ge=-90, le=90)
    lng: float = Field(ge=-180, le=180)
    radius_m: int = Field(gt=0)


# -------------------------------------------------------------------- passport
class PassportOut(CamelModel):
    visited_wards: list[str] = []
    provinces: list[str] = []
    stamps: int = 0
    note: str | None = None


class PassportTimelineItem(CamelModel):
    ward: str | None = None
    province: str | None = None
    place_name: str | None = None
    lat: float | None = None
    lng: float | None = None
    visited_at: datetime | None = None


# ------------------------------------------------------------------- referrals
class ReferralApplyRequest(CamelModel):
    code: str


class ReferralStatusOut(CamelModel):
    success: bool = True
    code: str | None = None
    expires_at: datetime | None = None
    my_code: str | None = None
    used_by: list[dict] = []
    note: str | None = None


class ReferralOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    code: str
    owner_id: str
    used_by_id: str | None = None
    used_at: datetime | None = None
    created_at: datetime | None = None

