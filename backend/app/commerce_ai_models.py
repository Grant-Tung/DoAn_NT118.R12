"""Model cụm E: thương mại + AI (marketplace, AI trip, assistant, quests,
book, partner).

Mọi model/shape đều là THIẾT KẾ CỦA NHÓM theo thiết kế API docs/API_CONTRACT.md
mục 2.15–2.25, 2.32, 2.37, 2.38 — chưa kiểm chứng bằng dữ liệu thật.
Tiền: số nguyên VND (price_minor / total_minor). id: chuỗi UUID hex.
"""
import json
from datetime import datetime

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
from sqlalchemy.sql import func

from app.database import Base
from app.user_model import new_uuid


def dumps_json(value) -> str:
    """Serialize dict/list -> Text JSON (mặc định rỗng hợp lệ)."""
    return json.dumps(value, ensure_ascii=False)


def loads_json(raw, default):
    if raw is None:
        return default
    if isinstance(raw, (dict, list)):
        return raw
    try:
        return json.loads(raw)
    except (ValueError, TypeError):
        return default


class Activity(Base):
    """Hoạt động/tour/vé để đặt (marketplace). THIẾT KẾ CỦA NHÓM."""

    __tablename__ = "activities"

    id = Column(String, primary_key=True, default=new_uuid)
    partner_id = Column(String, ForeignKey("users.id"), nullable=True, index=True)
    title = Column(String, nullable=False)
    description = Column(Text, default="")
    city = Column(String, default="")
    place_id = Column(String, nullable=True, index=True)
    price_minor = Column(Integer, nullable=False, default=0)  # VND
    currency = Column(String, default="VND")
    rating = Column(Float, default=0.0)
    review_count = Column(Integer, default=0)
    images = Column(Text, default="[]")  # JSON list[str]
    category = Column(String, default="")
    duration_minutes = Column(Integer, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())


class ActivityOrder(Base):
    """Đơn đặt hoạt động. THIẾT KẾ CỦA NHÓM."""

    __tablename__ = "activity_orders"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    activity_id = Column(String, ForeignKey("activities.id"), nullable=False, index=True)
    date = Column(Date, nullable=False)
    quantity = Column(Integer, nullable=False, default=1)
    total_minor = Column(Integer, nullable=False, default=0)  # VND
    status = Column(String, default="pending")  # pending/confirmed/redeemed/cancelled
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())


class Hotel(Base):
    """Khách sạn (marketplace / partner). THIẾT KẾ CỦA NHÓM."""

    __tablename__ = "hotels"

    id = Column(String, primary_key=True, default=new_uuid)
    partner_id = Column(String, ForeignKey("users.id"), nullable=True, index=True)
    name = Column(String, nullable=False)
    city = Column(String, default="")
    address = Column(String, default="")
    price_minor = Column(Integer, nullable=False, default=0)  # VND / đêm
    rating = Column(Float, default=0.0)
    review_count = Column(Integer, default=0)
    images = Column(Text, default="[]")  # JSON list[str]
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())


class HotelBooking(Base):
    """Đơn đặt khách sạn. THIẾT KẾ CỦA NHÓM."""

    __tablename__ = "hotel_bookings"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    hotel_id = Column(String, ForeignKey("hotels.id"), nullable=False, index=True)
    check_in = Column(Date, nullable=False)
    check_out = Column(Date, nullable=False)
    rooms = Column(Integer, nullable=False, default=1)
    guests = Column(Integer, nullable=False, default=1)
    total_minor = Column(Integer, nullable=False, default=0)  # VND
    status = Column(String, default="pending")
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())


class CartItem(Base):
    """1 món trong giỏ marketplace. THIẾT KẾ CỦA NHÓM."""

    __tablename__ = "marketplace_cart_items"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    item_id = Column(String, nullable=False, index=True)
    item_type = Column(String, nullable=False)  # activity | hotel
    quantity = Column(Integer, nullable=False, default=1)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class ChatConversation(Base):
    """Hội thoại chat marketplace / partner. THIẾT KẾ CỦA NHÓM."""

    __tablename__ = "chat_conversations"

    id = Column(String, primary_key=True, default=new_uuid)
    type = Column(String, default="marketplace")  # marketplace | partner
    user_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    partner_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    title = Column(String, default="")
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())


class ChatMessage(Base):
    """1 tin nhắn trong ChatConversation. THIẾT KẾ CỦA NHÓM."""

    __tablename__ = "chat_messages"

    id = Column(String, primary_key=True, default=new_uuid)
    conversation_id = Column(
        String, ForeignKey("chat_conversations.id"), nullable=False, index=True
    )
    sender_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    text = Column(Text, nullable=False, default="")
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class Quest(Base):
    """Quest công khai. THIẾT KẾ CỦA NHÓM."""

    __tablename__ = "quests"

    id = Column(String, primary_key=True, default=new_uuid)
    title = Column(String, nullable=False)
    description = Column(Text, default="")
    city = Column(String, default="")
    difficulty = Column(String, default="easy")  # easy | medium | hard
    # JSON list[{id, name, lat, lng, question?, answer?, hint?}]
    checkpoints = Column(Text, default="[]")
    reward_stars = Column(Integer, default=0)
    is_public = Column(Boolean, default=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())


class QuestDraft(Base):
    """Bản nháp quest do user dựng (quest-builder). THIẾT KẾ CỦA NHÓM."""

    __tablename__ = "quest_drafts"

    id = Column(String, primary_key=True, default=new_uuid)
    owner_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    title = Column(String, nullable=False, default="")
    data = Column(Text, default="{}")  # JSON — toàn bộ nội dung quest
    status = Column(String, default="draft")  # draft | published
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())


class QuestRun(Base):
    """1 lượt chơi quest. THIẾT KẾ CỦA NHÓM."""

    __tablename__ = "quest_runs"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    quest_id = Column(String, ForeignKey("quests.id"), nullable=False, index=True)
    # JSON state: {visited: [checkpointId...], answers: {checkpointId: answer}}
    state = Column(Text, default='{"visited": [], "answers": {}}')
    current_checkpoint = Column(String, nullable=True)
    status = Column(String, default="playing")  # playing | finished
    started_at = Column(DateTime(timezone=True), server_default=func.now())
    finished_at = Column(DateTime(timezone=True), nullable=True)


class AiTripJob(Base):
    """Job AI tạo lịch trình. THIẾT KẾ CỦA NHÓM."""

    __tablename__ = "ai_trip_jobs"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    status = Column(String, default="running")  # running | done | failed
    request = Column(Text, default="{}")  # JSON yêu cầu tạo trip
    result = Column(Text, nullable=True)  # JSON lịch trình đã tạo
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())


class AssistantThread(Base):
    """Hội thoại với trợ lý AI Grunt. THIẾT KẾ CỦA NHÓM."""

    __tablename__ = "assistant_threads"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    title = Column(String, default="")
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())


class AssistantTurn(Base):
    """1 lượt hỏi-đáp trong AssistantThread. THIẾT KẾ CỦA NHÓM."""

    __tablename__ = "assistant_turns"

    id = Column(String, primary_key=True, default=new_uuid)
    thread_id = Column(
        String, ForeignKey("assistant_threads.id"), nullable=False, index=True
    )
    role = Column(String, nullable=False)  # user | assistant
    text = Column(Text, nullable=False, default="")
    proposal = Column(Text, nullable=True)  # JSON proposal card (nếu có)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class TravelBook(Base):
    """Travel book (sách ảnh du lịch) của 1 user. THIẾT KẾ CỦA NHÓM."""

    __tablename__ = "travel_books"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), nullable=False, unique=True, index=True)
    # JSON {days, places, cities, totalSpent}
    stats = Column(Text, default='{"days": 0, "places": 0, "cities": 0, "totalSpent": 0}')
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())


class TravelBookPage(Base):
    """1 trang của TravelBook. THIẾT KẾ CỦA NHÓM."""

    __tablename__ = "travel_book_pages"

    id = Column(String, primary_key=True, default=new_uuid)
    book_id = Column(String, ForeignKey("travel_books.id"), nullable=False, index=True)
    layout = Column(String, default="")
    slots = Column(Text, default="[]")  # JSON list slot ảnh/chữ
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())


class PartnerProfile(Base):
    """Hồ sơ đối tác của 1 user. THIẾT KẾ CỦA NHÓM."""

    __tablename__ = "partner_profiles"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), nullable=False, unique=True, index=True)
    organization = Column(String, default="")
    status = Column(String, default="pending")  # pending | approved | rejected
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())


class PartnerOnboardingDraft(Base):
    """Bản nháp đăng ký đối tác. THIẾT KẾ CỦA NHÓM."""

    __tablename__ = "partner_onboarding_drafts"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    data = Column(Text, default="{}")  # JSON toàn bộ form đăng ký
    status = Column(String, default="draft")  # draft | submitted
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())
