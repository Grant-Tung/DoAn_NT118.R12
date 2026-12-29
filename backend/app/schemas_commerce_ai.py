"""Schema cụm E: thương mại + AI.

Mọi shape đều là THIẾT KẾ CỦA NHÓM theo thiết kế API docs/API_CONTRACT.md
mục 2.15–2.25, 2.32, 2.37, 2.38 — chưa kiểm chứng bằng dữ liệu thật.
Kế thừa CamelModel nên JSON dùng camelCase.
"""
from datetime import date, datetime
from typing import Any

from pydantic import BaseModel, ConfigDict, Field

from app.schemas_base import CamelModel


# ------------------------------------------------------------------ AI trips
class AiTripEligibilityOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)
    eligible: bool
    reason: str | None = None
    credits_needed: int = 0


class AiTripGenerateRequest(CamelModel):
    destinations: list[str] = Field(default_factory=list)
    dates: Any = None
    budget: int | None = None
    preferences: dict[str, Any] | None = None


class AiTripJobOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)
    id: str
    user_id: str
    status: str
    request: dict[str, Any] = {}
    result: dict[str, Any] | None = None
    created_at: datetime | None = None


# ------------------------------------------------------------------ Assistant
class AssistantConversationCreate(CamelModel):
    message: str | None = None
    context: dict[str, Any] | None = None


class AssistantMessageCreate(CamelModel):
    text: str


class AssistantTurnOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)
    id: str
    thread_id: str
    role: str
    text: str
    proposal: dict[str, Any] | None = None
    created_at: datetime | None = None


class AssistantThreadOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)
    id: str
    user_id: str
    title: str
    turns: list[AssistantTurnOut] = []
    created_at: datetime | None = None
    updated_at: datetime | None = None


class AssistantProfileOut(CamelModel):
    # MOCK — hồ sơ trợ lý Grunt (chưa có dữ liệu thật).
    name: str = "Grunt"
    role: str = "Trợ lý du lịch"
    avatar_url: str | None = None
    description: str = "Mình là Grunt, trợ lý du lịch của TravelPlanner."
    capabilities: list[str] = [
        "Gợi ý địa điểm",
        "Gợi ý lịch trình",
        "Gợi ý quán ăn",
    ]


class AssistantProposalOut(CamelModel):
    # MOCK — proposal mẫu (chưa có dữ liệu thật).
    id: str
    type: str  # food | itinerary | place
    title: str
    description: str = ""
    data: dict[str, Any] = {}


# ------------------------------------------------------------------ Marketplace
class ActivityOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)
    id: str
    partner_id: str | None = None
    title: str
    description: str = ""
    city: str = ""
    place_id: str | None = None
    price_minor: int = 0
    currency: str = "VND"
    rating: float = 0.0
    review_count: int = 0
    images: list[str] = []
    category: str = ""
    duration_minutes: int | None = None


class ActivityCreate(CamelModel):
    title: str
    description: str = ""
    city: str = ""
    place_id: str | None = None
    price_minor: int = 0
    currency: str = "VND"
    category: str = ""
    duration_minutes: int | None = None
    images: list[str] = []


class ActivityOrderCreate(CamelModel):
    activity_id: str
    date: date
    quantity: int = Field(default=1, ge=1)


class ActivityOrderOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)
    id: str
    user_id: str
    activity_id: str
    activity_title: str | None = None
    date: date
    quantity: int
    total_minor: int
    status: str
    created_at: datetime | None = None


class HotelOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)
    id: str
    partner_id: str | None = None
    name: str
    city: str = ""
    address: str = ""
    price_minor: int = 0
    rating: float = 0.0
    review_count: int = 0
    images: list[str] = []


class HotelCreate(CamelModel):
    name: str
    city: str = ""
    address: str = ""
    price_minor: int = 0
    images: list[str] = []


class HotelBookingCreate(CamelModel):
    hotel_id: str
    check_in: date
    check_out: date
    rooms: int = Field(default=1, ge=1)
    guests: int = Field(default=1, ge=1)


class HotelBookingOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)
    id: str
    user_id: str
    hotel_id: str
    hotel_name: str | None = None
    check_in: date
    check_out: date
    rooms: int
    guests: int
    total_minor: int
    status: str
    created_at: datetime | None = None


class CartItemCreate(CamelModel):
    item_id: str
    item_type: str  # activity | hotel
    quantity: int = Field(default=1, ge=1)


class CartItemOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)
    id: str
    user_id: str
    item_id: str
    item_type: str
    quantity: int
    title: str | None = None
    price_minor: int | None = None


class CartOut(CamelModel):
    items: list[CartItemOut] = []
    total_minor: int = 0


class ChatMessageCreate(CamelModel):
    text: str


class ChatMessageOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)
    id: str
    conversation_id: str
    sender_id: str
    text: str
    created_at: datetime | None = None


class ChatConversationOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)
    id: str
    type: str
    user_id: str
    partner_id: str
    title: str = ""
    created_at: datetime | None = None
    updated_at: datetime | None = None


# ------------------------------------------------------------------ Quests
class QuestCheckpoint(BaseModel):
    id: str
    name: str
    lat: float | None = None
    lng: float | None = None
    question: str | None = None
    answer: str | None = None
    hint: str | None = None


class QuestOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)
    id: str
    title: str
    description: str = ""
    city: str = ""
    difficulty: str = "easy"
    checkpoints: list[dict[str, Any]] = []
    reward_stars: int = 0
    is_public: bool = True


class QuestDraftCreate(CamelModel):
    title: str = ""
    data: dict[str, Any] = Field(default_factory=dict)
    status: str = "draft"


class QuestDraftUpdate(CamelModel):
    title: str | None = None
    data: dict[str, Any] | None = None
    status: str | None = None


class QuestDraftOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)
    id: str
    owner_id: str
    title: str
    data: dict[str, Any] = {}
    status: str
    created_at: datetime | None = None
    updated_at: datetime | None = None


class QuestRunCreate(CamelModel):
    quest_id: str


class QuestCheckpointAnswer(CamelModel):
    checkpoint_id: str
    answer: str | None = None


class QuestRunOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)
    id: str
    user_id: str
    quest_id: str
    state: dict[str, Any] = {}
    current_checkpoint: str | None = None
    status: str
    started_at: datetime | None = None
    finished_at: datetime | None = None


# ------------------------------------------------------------------ Book
class TravelBookOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)
    id: str
    user_id: str
    stats: dict[str, Any] = {}
    created_at: datetime | None = None


class TravelBookPageCreate(CamelModel):
    layout: str = ""
    slots: list[dict[str, Any]] = Field(default_factory=list)


class TravelBookPageOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)
    id: str
    book_id: str
    layout: str = ""
    slots: list[dict[str, Any]] = []
    created_at: datetime | None = None


# ------------------------------------------------------------------ Book DOCX
class TravelBookDocxExpense(CamelModel):
    """1 khoản chi trong file DOCX xuất từ travel book. THIẾT KẾ CỦA NHÓM."""

    title: str = ""
    category: str = "Khác"
    amount_vnd: int = Field(default=0, ge=0)
    paid_by: str | None = None
    date_label: str | None = None


class TravelBookDocxExportRequest(CamelModel):
    """Nội dung sách client gửi lên để server render file .docx.

    THIẾT KẾ CỦA NHÓM (Đợt 3 — C6): server chỉ render đúng nội dung client gửi,
    không tự suy ra thêm từ DB (sách không gắn trip_id)."""

    title: str = Field(min_length=1, max_length=200)
    date_range: str | None = None
    destinations: list[str] = Field(default_factory=list, max_length=50)
    notes: list[str] = Field(default_factory=list, max_length=100)
    expenses: list[TravelBookDocxExpense] = Field(
        default_factory=list, max_length=500
    )
    memories: list[str] = Field(default_factory=list, max_length=100)


# ------------------------------------------------------------------ Partner
class PartnerProfileOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)
    id: str
    user_id: str
    organization: str = ""
    status: str
    created_at: datetime | None = None


class PartnerOnboardingCreate(CamelModel):
    organization: str
    data: dict[str, Any] = Field(default_factory=dict)


class PartnerOnboardingDraftCreate(CamelModel):
    data: dict[str, Any] = Field(default_factory=dict)
    status: str = "draft"


class PartnerOnboardingDraftOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)
    id: str
    user_id: str
    data: dict[str, Any] = {}
    status: str
    created_at: datetime | None = None


class RedeemRequest(CamelModel):
    order_id: str
