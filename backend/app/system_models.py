"""Model cụm F (system): notifications, devices, files, saved, events,
meetups, contributions, place-edit-suggestions, social-location, reports.

Mọi shape đều là THIẾT KẾ API theo thiết kế API docs/API_CONTRACT.md
(mục 2.28–2.30, 2.33–2.35, 2.39–2.43, 2.47–2.51, 2.53) — chưa kiểm
chứng bằng dữ liệu thật.

QUAN TRỌNG: class Notification PHẢI giữ đúng các cột mà app/notify.py
dùng: user_id, type, title, body, ref_type, ref_id, is_read, created_at.
Các cụm khác gọi notify() sẽ import Notification từ file này.
"""
from sqlalchemy import (
    Boolean,
    Column,
    DateTime,
    Float,
    ForeignKey,
    Integer,
    String,
    Text,
    UniqueConstraint,
)
from sqlalchemy.sql import func

from app.database import Base
from app.user_model import new_uuid


class Notification(Base):
    __tablename__ = "notifications"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    type = Column(String, nullable=False, default="general")
    title = Column(String, nullable=False, default="")
    body = Column(Text, default="")
    ref_type = Column(String, nullable=True)
    ref_id = Column(String, nullable=True)
    is_read = Column(Boolean, default=False, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class Device(Base):
    """Thiết bị đăng ký nhận push (FCM token). Trùng fcm_token của cùng
    user thì không tạo trùng (UniqueConstraint + xử lý ở router)."""

    __tablename__ = "devices"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    fcm_token = Column(String, nullable=False)
    platform = Column(String, nullable=False, default="android")  # android | ios
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    __table_args__ = (UniqueConstraint("user_id", "fcm_token", name="uq_device_user_token"),)


class UploadedFile(Base):
    __tablename__ = "uploaded_files"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    filename = Column(String, nullable=False)
    url = Column(String, nullable=False)  # dạng "/uploads/<uuid>.<ext>"
    size_bytes = Column(Integer, nullable=False, default=0)
    mime_type = Column(String, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class SavedPlace(Base):
    __tablename__ = "saved_places"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    place_id = Column(String, index=True, nullable=False)  # FK chuỗi sang bảng places (module chuyến đi)
    category_id = Column(String, ForeignKey("saved_categories.id"), nullable=True)
    note = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    __table_args__ = (UniqueConstraint("user_id", "place_id", name="uq_saved_place_user_place"),)


class SavedPost(Base):
    __tablename__ = "saved_posts"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    post_id = Column(String, index=True, nullable=False)  # FK chuỗi sang bảng posts (module bảng tin)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    __table_args__ = (UniqueConstraint("user_id", "post_id", name="uq_saved_post_user_post"),)


class SavedCategory(Base):
    __tablename__ = "saved_categories"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    name = Column(String, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    __table_args__ = (UniqueConstraint("user_id", "name", name="uq_saved_category_user_name"),)


class Event(Base):
    __tablename__ = "events"

    id = Column(String, primary_key=True, default=new_uuid)
    creator_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    title = Column(String, nullable=False)
    description = Column(Text, default="")
    city = Column(String, nullable=False, default="")
    place_id = Column(String, nullable=True)  # FK chuỗi sang bảng places (module chuyến đi)
    start_time = Column(DateTime(timezone=True), nullable=False)
    end_time = Column(DateTime(timezone=True), nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())


class EventAttendee(Base):
    __tablename__ = "event_attendees"

    id = Column(String, primary_key=True, default=new_uuid)
    event_id = Column(String, ForeignKey("events.id"), index=True, nullable=False)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    status = Column(String, nullable=False, default="going")  # going | interested
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    __table_args__ = (UniqueConstraint("event_id", "user_id", name="uq_event_attendee"),)


class Meetup(Base):
    __tablename__ = "meetups"

    id = Column(String, primary_key=True, default=new_uuid)
    creator_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    title = Column(String, nullable=False)
    description = Column(Text, default="")
    lat = Column(Float, nullable=False)
    lng = Column(Float, nullable=False)
    time = Column(DateTime(timezone=True), nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())


class Contribution(Base):
    """Đóng góp địa điểm mới (dán link Google Maps). Trạng thái duyệt:
    pending | approved | rejected. THIẾT KẾ API."""

    __tablename__ = "contributions"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    maps_url = Column(String, nullable=False)
    place_id = Column(String, nullable=True)  # FK chuỗi sang bảng places (module chuyến đi)
    status = Column(String, nullable=False, default="pending")
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())


class PlaceEditSuggestion(Base):
    """Đề xuất sửa thông tin 1 địa điểm. THIẾT KẾ API."""

    __tablename__ = "place_edit_suggestions"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    place_id = Column(String, nullable=False)  # FK chuỗi sang bảng places (module chuyến đi)
    field = Column(String, nullable=False)
    suggested_value = Column(Text, nullable=False, default="")
    status = Column(String, nullable=False, default="pending")  # pending | approved | rejected
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())


class SocialLocationJob(Base):
    """Job xử lý link mạng xã hội. candidates là JSON text chứa danh sách
    SocialLocationPlaceCandidate. MOCK: chưa có AI trích địa điểm thật nên
    job được đánh dấu "done" ngay với candidates lấy từ bảng places nếu có,
    không có thì []. THIẾT KẾ API."""

    __tablename__ = "social_location_jobs"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    url = Column(String, nullable=False)
    status = Column(String, nullable=False, default="processing")  # processing | done | failed
    candidates = Column(Text, nullable=False, default="[]")
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())


class Report(Base):
    """Báo cáo vi phạm (bài đăng / người dùng / địa điểm / bình luận...).
    THIẾT KẾ API."""

    __tablename__ = "reports"

    id = Column(String, primary_key=True, default=new_uuid)
    reporter_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    target_type = Column(String, nullable=False)
    target_id = Column(String, nullable=False)
    reason = Column(Text, nullable=False, default="")
    status = Column(String, nullable=False, default="pending")
    created_at = Column(DateTime(timezone=True), server_default=func.now())
