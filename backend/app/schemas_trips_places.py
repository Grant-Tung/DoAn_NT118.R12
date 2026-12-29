"""Schema Pydantic cụm B (trips + places + foods + routes).

Mọi schema kế thừa CamelModel nên JSON trả về dạng camelCase
(startDate, inviteCode, reviewCount, ...).
Mọi shape đều là THIẾT KẾ CỦA NHÓM theo thiết kế API docs/API_CONTRACT.md
mục 2.3, 2.4, 2.5, 2.36 — chưa kiểm chứng bằng dữ liệu thật.
"""
import json
from datetime import date, datetime

from pydantic import ConfigDict, Field, field_validator, model_validator

from app.schemas_base import CamelModel


def _parse_json_list(value):
    if value is None:
        return []
    if isinstance(value, list):
        return value
    try:
        parsed = json.loads(value)
        return parsed if isinstance(parsed, list) else []
    except (TypeError, ValueError):
        return []


def _parse_json_dict(value):
    if value is None:
        return {}
    if isinstance(value, dict):
        return value
    try:
        parsed = json.loads(value)
        return parsed if isinstance(parsed, dict) else {}
    except (TypeError, ValueError):
        return {}


# ---------------------------------------------------------------- trips
class DestinationCreate(CamelModel):
    """1 điểm đến trong body tạo trip (THIẾT KẾ CỦA NHÓM)."""

    place_id: str | None = None
    name: str | None = None
    day_index: int = 1
    order_index: int = 0
    start_time: str | None = None
    price_minor: int | None = None
    note: str | None = None


class TripCreate(CamelModel):
    """Tạo trip — tốn 10 sao (xem router). THIẾT KẾ CỦA NHÓM theo thiết kế API"""

    title: str = Field(min_length=1, max_length=200)
    destinations: list[DestinationCreate] = []
    start_date: date | None = None
    end_date: date | None = None
    # Thiết kế API ghi "budget?" — nhận cả `budget` lẫn `budgetMinor`
    # (số nguyên VND); router ưu tiên `budget` nếu có.
    budget: int | None = None
    budget_minor: int | None = None
    currency: str = "VND"
    visibility: str = "private"

    @model_validator(mode="after")
    def end_not_before_start(self):
        if self.start_date and self.end_date and self.end_date < self.start_date:
            raise ValueError("Ngày kết thúc phải sau ngày bắt đầu")
        return self


class TripUpdate(CamelModel):
    """Sửa trip — mọi field tùy chọn. THIẾT KẾ CỦA NHÓM."""

    title: str | None = Field(default=None, min_length=1, max_length=200)
    start_date: date | None = None
    end_date: date | None = None
    budget: int | None = None
    budget_minor: int | None = None
    currency: str | None = None
    status: str | None = None
    visibility: str | None = None
    destinations: list[DestinationCreate] | None = None

    @field_validator("status")
    @classmethod
    def status_allowed(cls, value):
        if value is not None and value not in ("upcoming", "ongoing", "done"):
            raise ValueError("status phải là upcoming/ongoing/done")
        return value

    @field_validator("visibility")
    @classmethod
    def visibility_allowed(cls, value):
        if value is not None and value not in ("private", "public"):
            raise ValueError("visibility phải là private/public")
        return value


class TripDestinationOut(CamelModel):
    model_config = ConfigDict(from_attributes=True, populate_by_name=True)

    id: str
    trip_id: str
    place_id: str | None = None
    name: str
    day_index: int
    order_index: int
    start_time: str | None = None
    price_minor: int | None = None
    note: str | None = None


class TripMemberOut(CamelModel):
    model_config = ConfigDict(from_attributes=True, populate_by_name=True)

    id: str
    trip_id: str
    user_id: str
    role: str
    joined_at: datetime | None = None


class TripStatsOut(CamelModel):
    member_count: int
    destination_count: int
    total_cost: int  # tổng price_minor của các destination (VND)


class TripOut(CamelModel):
    model_config = ConfigDict(from_attributes=True, populate_by_name=True)

    id: str
    owner_id: str
    title: str
    start_date: date | None = None
    end_date: date | None = None
    budget_minor: int | None = None
    currency: str
    status: str
    visibility: str
    invite_code: str
    created_at: datetime | None = None
    updated_at: datetime | None = None


class TripDetailOut(TripOut):
    destinations: list[TripDestinationOut] = []
    members: list[TripMemberOut] = []
    stats: TripStatsOut | None = None
    # Bổ sung (additive): ảnh bìa = ảnh của điểm đến đầu tiên có ảnh
    # (báo cáo §4: trip Huế fallback mặc định demo vì thiếu coverImage).
    # None khi không có điểm đến nào có ảnh.
    cover_image: str | None = None


class TripInvitationOut(CamelModel):
    model_config = ConfigDict(from_attributes=True, populate_by_name=True)

    id: str
    trip_id: str
    inviter_id: str
    invitee_id: str
    status: str
    created_at: datetime | None = None
    trip_title: str | None = None  # THIẾT KẾ CỦA NHÓM: kèm tên trip cho tiện hiển thị


class TripAccessRequestOut(CamelModel):
    model_config = ConfigDict(from_attributes=True, populate_by_name=True)

    id: str
    trip_id: str
    requester_id: str
    status: str
    message: str | None = None
    created_at: datetime | None = None
    trip_title: str | None = None


class JoinByCodeRequest(CamelModel):
    code: str = Field(min_length=1, max_length=20)


class InvitationCreate(CamelModel):
    """luồng mời cần endpoint này; thiết kế API chỉ liệt kê
    endpoint xem lời mời đang chờ (mục 2.3 ghi chú: không thấy endpoint
    accept/decline riêng trong danh sách trích)."""

    user_id: str = Field(min_length=1)


class AccessRequestCreate(CamelModel):
    """xin vào trip (xem ghi chú ở InvitationCreate)."""

    message: str | None = None


# ---------------------------------------------------------------- places
class PlaceOut(CamelModel):
    model_config = ConfigDict(from_attributes=True, populate_by_name=True)

    id: str
    name: str
    original_name: str | None = None
    address: str | None = None
    city: str | None = None
    category: str | None = None
    sub_type: str | None = None
    rating: float = 0.0
    review_count: int = 0
    lat: float | None = None
    lng: float | None = None
    description: str | None = None
    images: list[str] = []
    created_at: datetime | None = None
    # Chỉ có ở GET /places/{id}: "Có trong N lịch trình".
    trip_count: int | None = None
    # Bổ sung (additive): ảnh bìa = ảnh đầu tiên trong images (None nếu
    # place chưa có ảnh). Flutter đọc coverImage cho hero địa điểm/trip.
    cover_image: str | None = None

    @field_validator("images", mode="before")
    @classmethod
    def images_from_json(cls, value):
        return _parse_json_list(value)

    @model_validator(mode="after")
    def cover_from_images(self):
        if self.cover_image is None and self.images:
            self.cover_image = self.images[0]
        return self


class PlaceAdminUpdate(CamelModel):
    """Body PATCH /v1/api/places/{id} (admin-only, demo).

    Chỉ cho sửa 2 field: mô tả + danh sách ảnh (URL đầy đủ, thay thế toàn
    bộ list cũ). Field nào None thì giữ nguyên. Ảnh mới up trước qua
    POST /files/upload rồi PATCH list URL nhận được.
    """

    description: str | None = Field(default=None, max_length=5000)
    images: list[str] | None = Field(default=None, max_length=20)


class PlaceTileOut(CamelModel):
    """Place gọn nhẹ cho map-tiles (THIẾT KẾ CỦA NHÓM)."""

    model_config = ConfigDict(from_attributes=True, populate_by_name=True)

    id: str
    name: str
    category: str | None = None
    sub_type: str | None = None
    rating: float = 0.0
    lat: float | None = None
    lng: float | None = None


class SubTypeCountOut(CamelModel):
    sub_type: str | None = None
    count: int


# ---------------------------------------------------------------- foods
class FoodOut(CamelModel):
    model_config = ConfigDict(from_attributes=True, populate_by_name=True)

    id: str
    name: str
    city: str | None = None
    description: str | None = None
    ingredients: list[str] = []
    how_to_eat: str | None = None
    variations: dict = {}
    suggested_places: list[str] = []
    rating: float = 0.0
    review_count: int = 0

    @field_validator("ingredients", "suggested_places", mode="before")
    @classmethod
    def list_from_json(cls, value):
        return _parse_json_list(value)

    @field_validator("variations", mode="before")
    @classmethod
    def dict_from_json(cls, value):
        return _parse_json_dict(value)


# ---------------------------------------------------------------- routes
class RouteStopOut(CamelModel):
    """1 điểm dừng trong lộ trình ngày (THIẾT KẾ CỦA NHÓM theo thiết kế API)."""

    model_config = ConfigDict(from_attributes=True, populate_by_name=True)

    id: str
    trip_id: str
    place_id: str | None = None
    name: str
    day_index: int
    order_index: int
    start_time: str | None = None
    price_minor: int | None = None
    note: str | None = None
    lat: float | None = None
    lng: float | None = None


class RouteDayOut(CamelModel):
    trip_id: str
    day: int
    stops: list[RouteStopOut] = []
    # CHƯA CÓ routing thật: polyline luôn [] (ghi rõ trong meta response).
    polyline: list = []
