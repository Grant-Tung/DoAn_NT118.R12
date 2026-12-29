"""Models cụm D: tiền bạc — expenses, settlements, wallet, referrals, me, passport.

Mọi shape là THIẾT KẾ CỦA NHÓM theo thiết kế API docs/API_CONTRACT.md mục 2.11
(expenses/quét hóa đơn), 2.12 (personal-expenses), 2.13 (settlements),
2.14 (wallet), 2.26 (me), 2.27 (passport), 2.31 (referrals) — chưa kiểm
chứng bằng dữ liệu thật.

Tiền: số nguyên VND (amount_minor). id: chuỗi UUID hex (new_uuid).
Khóa ngoại sang bảng cụm khác chỉ dùng chuỗi ForeignKey, không import
model cụm khác, không relationship sang cụm khác.
"""
import json
from datetime import date

from sqlalchemy import (
    Boolean,
    Column,
    Date,
    DateTime,
    Float,
    ForeignKey,
    Integer,
    String,
    Text,
)
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func

from app.database import Base
from app.user_model import new_uuid

# 6 nhóm chi phí theo thiết kế API (THIẾT KẾ CỦA NHÓM).
EXPENSE_CATEGORIES = (
    "Ăn uống",
    "Di chuyển",
    "Lưu trú",
    "Hoạt động",
    "Mua sắm",
    "Khác",
)

# 4 nhóm trong bảng phân bổ ngân sách ở đầu tab Lịch trình (giao diện,
# thiết kế API): Lưu trú + Mua sắm + Khác gộp vào "Khác".
# THIẾT KẾ CỦA NHÓM — đối chiếu lại khi có dữ liệu thật.
BUDGET_CATEGORY_MAP = {
    "Ăn uống": "Ăn uống",
    "Di chuyển": "Di chuyển",
    "Hoạt động": "Hoạt động",
    "Lưu trú": "Khác",
    "Mua sắm": "Khác",
    "Khác": "Khác",
}
BUDGET_CATEGORIES = ("Ăn uống", "Di chuyển", "Hoạt động", "Khác")


class Expense(Base):
    """Một khoản chi trong trip. THIẾT KẾ CỦA NHÓM (thiết kế API)."""

    __tablename__ = "expenses"

    id = Column(String, primary_key=True, default=new_uuid)
    trip_id = Column(String, ForeignKey("trips.id"), nullable=False, index=True)
    payer_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    amount_minor = Column(Integer, nullable=False)
    currency = Column(String, default="VND", nullable=False)
    description = Column(String, default="", nullable=False)
    category = Column(String, default="Khác", nullable=False)
    date = Column(Date, nullable=False)
    receipt_url = Column(String, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())

    splits = relationship(
        "ExpenseSplit", back_populates="expense", cascade="all, delete-orphan"
    )

    @property
    def amount(self) -> int:
        """Bí danh cho amount_minor (thiết kế API dùng tên `amount`)."""
        return self.amount_minor


class ExpenseSplit(Base):
    """Phần mỗi người phải trả trong 1 Expense (Splitwise). THIẾT KẾ CỦA NHÓM."""

    __tablename__ = "expense_splits"

    id = Column(String, primary_key=True, default=new_uuid)
    expense_id = Column(
        String, ForeignKey("expenses.id"), nullable=False, index=True
    )
    user_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    share_minor = Column(Integer, nullable=False)
    settled = Column(Boolean, default=False, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    expense = relationship("Expense", back_populates="splits")

    @property
    def share(self) -> int:
        return self.share_minor


class ReceiptScan(Base):
    """Kết quả 1 lần quét hóa đơn. THIẾT KẾ CỦA NHÓM (thiết kế API).

    MOCK OCR: chưa có OCR thật nên amount/description/category luôn null
    và confidence = 0.0 — xem router POST /expenses/receipt-scan.
    """

    __tablename__ = "receipt_scans"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    image_url = Column(String, nullable=False)
    amount_minor = Column(Integer, nullable=True)
    description = Column(String, nullable=True)
    category = Column(String, nullable=True)
    confidence = Column(Float, default=0.0, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class SettlementRecord(Base):
    """Một khoản nợ đã tối giản của 1 trip, đã lưu DB. THIẾT KẾ CỦA NHÓM (2.13)."""

    __tablename__ = "settlement_records"

    id = Column(String, primary_key=True, default=new_uuid)
    trip_id = Column(String, ForeignKey("trips.id"), nullable=False, index=True)
    from_user_id = Column(
        String, ForeignKey("users.id"), nullable=False, index=True
    )
    to_user_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    amount_minor = Column(Integer, nullable=False)
    status = Column(String, default="pending", nullable=False)  # pending | paid
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())

    @property
    def amount(self) -> int:
        return self.amount_minor


class Referral(Base):
    """Một lượt nhập mã giới thiệu thành công. THIẾT KẾ CỦA NHÓM (thiết kế API).

    code: mã của chủ mã (User.referral_code). Mỗi mã chỉ dùng được 1 lần
    (code unique) — THIẾT KẾ CỦA NHÓM theo tên endpoint + màn Cài đặt hiện hạn dùng.
    """

    __tablename__ = "referrals"

    id = Column(String, primary_key=True, default=new_uuid)
    code = Column(String, unique=True, index=True, nullable=False)
    owner_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    used_by_id = Column(String, ForeignKey("users.id"), nullable=True, index=True)
    used_at = Column(DateTime(timezone=True), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class PrivacyZone(Base):
    """Vùng riêng tư: khu vực ẩn vị trí khi ghi track. THIẾT KẾ CỦA NHÓM (2.26)."""

    __tablename__ = "privacy_zones"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    name = Column(String, nullable=False, default="")
    lat = Column(Float, nullable=False)
    lng = Column(Float, nullable=False)
    radius_m = Column(Integer, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class TrackDay(Base):
    """Một ngày track GPS của user. THIẾT KẾ CỦA NHÓM (thiết kế API).

    segments/visits lưu dạng JSON text (danh sách dict do client gửi).
    """

    __tablename__ = "track_days"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    day = Column(Date, nullable=False, index=True)
    distance_m = Column(Integer, default=0, nullable=False)
    segments = Column(Text, default="[]", nullable=False)
    visits = Column(Text, default="[]", nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    @property
    def segments_list(self) -> list:
        try:
            return json.loads(self.segments or "[]")
        except (ValueError, TypeError):
            return []

    @property
    def visits_list(self) -> list:
        try:
            return json.loads(self.visits or "[]")
        except (ValueError, TypeError):
            return []

    @property
    def date_value(self) -> date:
        return self.day
