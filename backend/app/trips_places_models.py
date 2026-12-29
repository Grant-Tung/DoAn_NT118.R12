"""Model module chuyến đi: trips + places + foods (+ routes dùng TripDestination).

Mọi shape đều là THIẾT KẾ API theo thiết kế API docs/API_CONTRACT.md
mục 2.3 (trips), 2.4 (places), 2.5 (foods), 2.36 (routes),
chưa kiểm chứng bằng dữ liệu thật.
"""
import json

from sqlalchemy import (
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


def _json_list(value) -> list:
    if value is None:
        return []
    if isinstance(value, list):
        return value
    try:
        parsed = json.loads(value)
        return parsed if isinstance(parsed, list) else []
    except (TypeError, ValueError):
        return []


def _json_dict(value) -> dict:
    if value is None:
        return {}
    if isinstance(value, dict):
        return value
    try:
        parsed = json.loads(value)
        return parsed if isinstance(parsed, dict) else {}
    except (TypeError, ValueError):
        return {}


class Trip(Base):
    __tablename__ = "trips"

    id = Column(String, primary_key=True, default=new_uuid)
    owner_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    title = Column(String, nullable=False, default="")
    start_date = Column(Date, nullable=True)
    end_date = Column(Date, nullable=True)
    budget_minor = Column(Integer, nullable=True)  # VND, số nguyên
    currency = Column(String, default="VND", nullable=False)
    status = Column(String, default="upcoming", nullable=False)  # upcoming/ongoing/done
    visibility = Column(String, default="private", nullable=False)  # private/public
    # Mã mời 6 ký tự A-Z0-9, unique — dùng để join-by-code.
    invite_code = Column(String, unique=True, index=True, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())

    destinations = relationship(
        "TripDestination", back_populates="trip",
        cascade="all, delete-orphan",
    )
    members = relationship(
        "TripMember", back_populates="trip",
        cascade="all, delete-orphan",
    )


class TripDestination(Base):
    __tablename__ = "trip_destinations"

    id = Column(String, primary_key=True, default=new_uuid)
    trip_id = Column(String, ForeignKey("trips.id"), index=True, nullable=False)
    # Điểm đến có thể chỉ là tên (không gắn Place có sẵn) -> nullable.
    place_id = Column(String, ForeignKey("places.id"), index=True, nullable=True)
    name = Column(String, nullable=False, default="")
    day_index = Column(Integer, default=1, nullable=False)
    order_index = Column(Integer, default=0, nullable=False)
    start_time = Column(String, nullable=True)  # THIẾT KẾ API: chuỗi "HH:MM"
    price_minor = Column(Integer, nullable=True)  # VND, số nguyên
    note = Column(Text, nullable=True)

    trip = relationship("Trip", back_populates="destinations")


class TripMember(Base):
    __tablename__ = "trip_members"

    id = Column(String, primary_key=True, default=new_uuid)
    trip_id = Column(String, ForeignKey("trips.id"), index=True, nullable=False)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    role = Column(String, default="member", nullable=False)  # owner/admin/member/viewer
    joined_at = Column(DateTime(timezone=True), server_default=func.now())

    trip = relationship("Trip", back_populates="members")


class TripInvitation(Base):
    __tablename__ = "trip_invitations"

    id = Column(String, primary_key=True, default=new_uuid)
    trip_id = Column(String, ForeignKey("trips.id"), index=True, nullable=False)
    inviter_id = Column(String, ForeignKey("users.id"), nullable=False)
    invitee_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    status = Column(String, default="pending", nullable=False)  # pending/accepted/declined
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class TripAccessRequest(Base):
    __tablename__ = "trip_access_requests"

    id = Column(String, primary_key=True, default=new_uuid)
    trip_id = Column(String, ForeignKey("trips.id"), index=True, nullable=False)
    requester_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    status = Column(String, default="pending", nullable=False)  # pending/approved/rejected
    message = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class Place(Base):
    __tablename__ = "places"

    id = Column(String, primary_key=True, default=new_uuid)
    name = Column(String, nullable=False, default="")
    original_name = Column(String, nullable=True)  # "Tên gốc"
    address = Column(String, nullable=True)
    city = Column(String, index=True, nullable=True)
    # vd: Nhà hàng / Điểm tham quan / Tâm linh / Thiên nhiên / Mua sắm /
    # Khách sạn / Giải trí.
    category = Column(String, index=True, nullable=True)
    sub_type = Column(String, index=True, nullable=True)
    rating = Column(Float, default=0.0)
    review_count = Column(Integer, default=0)
    lat = Column(Float, nullable=True)
    lng = Column(Float, nullable=True)
    description = Column(Text, nullable=True)
    images = Column(Text, default="[]")  # JSON list URL
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class Food(Base):
    __tablename__ = "foods"

    id = Column(String, primary_key=True, default=new_uuid)
    name = Column(String, nullable=False, default="")
    city = Column(String, index=True, nullable=True)
    description = Column(Text, nullable=True)
    ingredients = Column(Text, default="[]")  # JSON list
    how_to_eat = Column(Text, nullable=True)
    variations = Column(Text, default="{}")  # JSON (dict)
    suggested_places = Column(Text, default="[]")  # JSON list
    rating = Column(Float, default=0.0)
    review_count = Column(Integer, default=0)
