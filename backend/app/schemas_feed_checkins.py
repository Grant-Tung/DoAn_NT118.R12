"""Schema module bảng tin: feed + checkins + posts + comments + reviews +
city-stories + following/moments + location-images.

Mọi shape đều là THIẾT KẾ API theo thiết kế API docs/API_CONTRACT.md
mục 2.6–2.10, 2.44, 2.45, 2.52 — chưa kiểm chứng bằng dữ liệu thật.
JSON trả về dạng camelCase (CamelModel).
"""
from datetime import datetime
from typing import Literal

from pydantic import ConfigDict, Field

from app.schemas_base import CamelModel


# ---------------------------------------------------------------- checkins
class RatingsIn(CamelModel):
    overall: float | None = None
    food: float | None = None
    price: float | None = None
    space: float | None = None
    service: float | None = None


class CheckinCreate(CamelModel):
    place_id: str
    photos: list[str] = Field(default_factory=list)
    caption: str | None = None
    ratings: RatingsIn | None = None
    visibility: Literal["public", "private"] = "public"
    trip_id: str | None = None
    activity_id: str | None = None
    photo_source: Literal["camera", "library"] = "camera"
    location_verified: bool = False


class CheckinOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    user_id: str
    place_id: str
    trip_id: str | None = None
    activity_id: str | None = None
    caption: str | None = None
    photo_urls: list[str] = Field(default_factory=list)
    photo_source: str = "camera"
    location_verified: bool = False
    stars_awarded: int = 0
    visibility: str = "public"
    ratings: dict = Field(default_factory=dict)
    like_count: int = 0
    created_at: datetime | None = None


class CheckinContextOut(CamelModel):
    place: dict | None = None
    nearby_places: list[dict] = Field(default_factory=list)


class VisitedWardOut(CamelModel):
    ward: str
    place_id: str
    visited_at: datetime | None = None


class LikeResultOut(CamelModel):
    liked: bool
    like_count: int


# ---------------------------------------------------------------- feed
class FeedFeedbackCreate(CamelModel):
    content_id: str
    action: Literal["hide", "hide_author", "not_interested"]


class FeedImpressionsCreate(CamelModel):
    content_ids: list[str] = Field(default_factory=list)


class FeedTripRef(CamelModel):
    """Tóm tắt trip đính kèm bài feed chia sẻ trip (additive)."""
    id: str
    title: str
    cover_image: str | None = None
    # Số thành viên trip (đếm bảng trip_members, tối thiểu 1 — báo cáo
    # test 2: Ticket card hiển thị "NGƯỜI ĐI" thay vì hardcode 1).
    member_count: int = 1


class FeedItemOut(CamelModel):
    kind: str  # "post" / "checkin"
    id: str
    user_id: str
    text: str | None = None
    caption: str | None = None
    photo_urls: list[str] = Field(default_factory=list)
    place_id: str | None = None
    # Bổ sung (additive): bài chia sẻ trip thì có tripId + trip
    # {id, title, coverImage} để Flutter render Ticket card thay vì
    # post đánh giá (báo cáo §6.2-7); bài thường thì null.
    trip_id: str | None = None
    trip: FeedTripRef | None = None
    created_at: datetime | None = None


# ---------------------------------------------------------------- posts
class PostCreate(CamelModel):
    text: str | None = None
    photos: list[str] = Field(default_factory=list)
    videos: list[str] = Field(default_factory=list)
    place_id: str | None = None
    trip_id: str | None = None


class PostOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    user_id: str
    text: str | None = None
    photo_urls: list[str] = Field(default_factory=list)
    video_urls: list[str] = Field(default_factory=list)
    place_id: str | None = None
    trip_id: str | None = None
    like_count: int = 0
    created_at: datetime | None = None


# ---------------------------------------------------------------- comments
class CommentCreate(CamelModel):
    content_id: str
    content_type: Literal["post", "checkin", "trip", "place"]
    text: str


class CommentOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    content_id: str
    content_type: str
    user_id: str
    text: str
    created_at: datetime | None = None


class CommentCountOut(CamelModel):
    count: int


# ---------------------------------------------------------------- reviews
class ReviewCreate(CamelModel):
    target_type: Literal["place", "activity"]
    target_id: str
    scores: dict = Field(default_factory=dict)
    text: str | None = None
    photos: list[str] = Field(default_factory=list)


class ReviewOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    user_id: str
    target_type: str
    target_id: str
    scores: dict = Field(default_factory=dict)
    text: str | None = None
    photo_urls: list[str] = Field(default_factory=list)
    helpful_count: int = 0
    created_at: datetime | None = None


class ReviewEligibilityOut(CamelModel):
    eligible: bool
    reason: str | None = None


class ReviewHelpfulOut(CamelModel):
    helpful: bool
    helpful_count: int


# ---------------------------------------------------------------- city-stories
class CityStoryOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    city: str
    title: str | None = None
    image_url: str | None = None
    place_id: str | None = None
    author_id: str | None = None
    like_count: int = 0
    created_at: datetime | None = None


class CityStoryGroupOut(CamelModel):
    city: str
    stories: list[CityStoryOut] = Field(default_factory=list)


# ---------------------------------------------------------------- following
class FollowOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    follower_id: str
    following_id: str
    created_at: datetime | None = None


# ---------------------------------------------------------------- location-images
class LocationImageOut(CamelModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    place_id: str
    url: str
    user_id: str
    created_at: datetime | None = None
