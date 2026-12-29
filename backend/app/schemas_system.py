"""Schema cụm F (system). Mọi shape đều là THIẾT KẾ CỦA NHÓM theo thiết kế API
docs/API_CONTRACT.md — chưa kiểm chứng bằng dữ liệu thật.
JSON trả về dạng camelCase qua CamelModel (xem app/schemas_base.py).
"""
from datetime import datetime
from typing import Literal

from pydantic import ConfigDict, Field

from app.schemas_base import CamelModel


# ---------------------------------------------------------------- notifications
class NotificationOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    user_id: str
    type: str
    title: str
    body: str = ""
    ref_type: str | None = None
    ref_id: str | None = None
    is_read: bool = False
    created_at: datetime | None = None


class UnreadCountOut(CamelModel):
    count: int


# ---------------------------------------------------------------- devices
class DeviceCreate(CamelModel):
    fcm_token: str
    platform: Literal["android", "ios"] = "android"


class DeviceOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    user_id: str
    fcm_token: str
    platform: str
    created_at: datetime | None = None


# ---------------------------------------------------------------- files
class UploadedFileOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    user_id: str
    filename: str
    url: str
    size_bytes: int
    mime_type: str | None = None
    created_at: datetime | None = None


# ---------------------------------------------------------------- saved
class SavedPlaceCreate(CamelModel):
    place_id: str
    category_id: str | None = None
    note: str | None = None


class SavedPlaceRemove(CamelModel):
    place_id: str


class SavedPlaceOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    user_id: str
    place_id: str
    category_id: str | None = None
    note: str | None = None
    created_at: datetime | None = None


class SavedPostCreate(CamelModel):
    post_id: str


class SavedPostOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    user_id: str
    post_id: str
    created_at: datetime | None = None


class SavedCategoryCreate(CamelModel):
    name: str = Field(min_length=1)


class SavedCategoryOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    user_id: str
    name: str
    created_at: datetime | None = None


# ---------------------------------------------------------------- events
class EventCreate(CamelModel):
    title: str = Field(min_length=1)
    description: str = ""
    city: str = ""
    place_id: str | None = None
    start_time: datetime
    end_time: datetime


class EventAttend(CamelModel):
    status: Literal["going", "interested"] = "going"


class EventAttendeeOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    event_id: str
    user_id: str
    status: str
    created_at: datetime | None = None


class EventOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    creator_id: str
    title: str
    description: str = ""
    city: str = ""
    place_id: str | None = None
    start_time: datetime
    end_time: datetime
    created_at: datetime | None = None
    # Số người tham gia (đếm từ bảng event_attendees; 0 nếu chưa có ai).
    # Client (events_models.dart) đã parse sẵn attendeeCount nhưng server
    # trước đây không trả nên card list không hiện số — router tự điền
    # qua _event_out/_event_out_list (xem routers/system.py).
    attendee_count: int = 0


# ---------------------------------------------------------------- meetups
class MeetupCreate(CamelModel):
    title: str = Field(min_length=1)
    description: str = ""
    lat: float
    lng: float
    time: datetime


class MeetupOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    creator_id: str
    title: str
    description: str = ""
    lat: float
    lng: float
    time: datetime
    created_at: datetime | None = None


# ---------------------------------------------------------------- contributions
class ContributionCreate(CamelModel):
    maps_url: str
    place_id: str | None = None


class ContributionOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    user_id: str
    maps_url: str
    place_id: str | None = None
    status: str
    created_at: datetime | None = None


# ---------------------------------------------------------------- place-edit-suggestions
class PlaceEditSuggestionCreate(CamelModel):
    place_id: str
    field: str
    suggested_value: str = ""


class PlaceEditSuggestionOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    user_id: str
    place_id: str
    field: str
    suggested_value: str = ""
    status: str
    created_at: datetime | None = None


# ---------------------------------------------------------------- social-location
class SocialLocationJobCreate(CamelModel):
    url: str


class SocialLocationJobOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    user_id: str
    url: str
    status: str
    # Cột DB là JSON text — router parse thành list trước khi trả về.
    candidates: str = "[]"
    created_at: datetime | None = None


# ---------------------------------------------------------------- reports
class ReportCreate(CamelModel):
    target_type: str
    target_id: str
    reason: str = ""


# ---------------------------------------------------------------- goong / weather / search (THIẾT KẾ CỦA NHÓM, MOCK)
class GoongPredictionOut(CamelModel):
    place_id: str
    name: str
    address: str = ""


class GoongPlaceOut(CamelModel):
    place_id: str
    name: str
    address: str = ""
    lat: float | None = None
    lng: float | None = None
    type: str | None = None
