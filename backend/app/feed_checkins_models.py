"""Model module bảng tin: feed + checkins + posts + comments + reviews + city-stories
+ following/moments + location-images.

Mọi model, shape đều là THIẾT KẾ API theo thiết kế API docs/API_CONTRACT.md
mục 2.6 (checkins), 2.7 (feed), 2.8 (posts), 2.9 (content-comments),
2.10 (reviews), 2.44 (city-stories), 2.45 (following/moments),
2.52 (location-images) — chưa kiểm chứng bằng dữ liệu thật.

FK sang bảng cụm khác chỉ dùng chuỗi ForeignKey("ten_bang.id"),
KHÔNG import model cụm khác (vd: places của module chuyến đi).
"""
import json
from datetime import datetime

from sqlalchemy import (
    Boolean,
    Column,
    DateTime,
    ForeignKey,
    Integer,
    String,
    Text,
    UniqueConstraint,
)
from sqlalchemy.sql import func

from app.database import Base
from app.user_model import new_uuid


def _dump_json(value) -> str:
    # Cẩn thận: {} là falsy nên không dùng `value or []` (sẽ biến {} thành []).
    return json.dumps(value if value is not None else [], ensure_ascii=False)


def _load_json(raw, default):
    if raw is None:
        return default
    try:
        return json.loads(raw)
    except Exception:
        return default


class Checkin(Base):
    """Check-in tại 1 địa điểm.

    THIẾT KẾ API: ratings lưu JSON {overall, food, price, space, service};
    photo_urls lưu JSON list URL đã upload qua /files/upload.
    stars_awarded là số sao THỰC cộng (đã qua giới hạn 50 sao/ngày),
    tính bằng checkin_stars_for() — TUYỆT ĐỐI KHÔNG dùng "+10 sao"
    (10 sao là phí mở trip mới).
    """

    __tablename__ = "checkins"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    # place_id KHÔNG dùng ForeignKey("places.id"): bảng places thuộc module chuyến đi,
    # khi chạy test module bảng tin độc lập (chưa import model module chuyến đi) thì
    # Base.metadata.create_all() lỗi NoReferencedTableError. Tính toàn vẹn
    # được kiểm tra phòng thủ trong code (_place_exists_defensive) khi bảng
    # places tồn tại; xem tài liệu module.
    place_id = Column(String, index=True, nullable=False)
    trip_id = Column(String, nullable=True)
    activity_id = Column(String, nullable=True)
    caption = Column(Text, default="")
    photo_urls = Column(Text, default="[]")  # JSON list[str]
    photo_source = Column(String, default="camera")  # "camera" / "library"
    location_verified = Column(Boolean, default=False)
    stars_awarded = Column(Integer, default=0)
    visibility = Column(String, default="public")  # "public" / "private"
    ratings = Column(Text, default="{}")  # JSON {overall, food, price, space, service}
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())

    def photos(self) -> list:
        return _load_json(self.photo_urls, [])

    def ratings_dict(self) -> dict:
        return _load_json(self.ratings, {})


class CheckinLike(Base):
    """Tim check-in. thiết kế API không liệt kê endpoint like
    cho check-in (chỉ có model CheckinLikeResult trong thiết kế)."""

    __tablename__ = "checkin_likes"

    id = Column(String, primary_key=True, default=new_uuid)
    checkin_id = Column(String, ForeignKey("checkins.id"), index=True, nullable=False)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    __table_args__ = (UniqueConstraint("checkin_id", "user_id"),)


class Post(Base):
    """Bài đăng — đi qua nút "Viết bài" trên Profile (theo giao diện
    giao diện hồ sơ), KHÔNG qua menu nút + (thiết kế API)."""

    __tablename__ = "posts"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    text = Column(Text, default="")
    photo_urls = Column(Text, default="[]")  # JSON list[str]
    video_urls = Column(Text, default="[]")  # JSON list[str]
    place_id = Column(String, nullable=True)
    trip_id = Column(String, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())

    def photos(self) -> list:
        return _load_json(self.photo_urls, [])

    def videos(self) -> list:
        return _load_json(self.video_urls, [])


class PostLike(Base):
    """Tim bài đăng. như CheckinLike."""

    __tablename__ = "post_likes"

    id = Column(String, primary_key=True, default=new_uuid)
    post_id = Column(String, ForeignKey("posts.id"), index=True, nullable=False)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    __table_args__ = (UniqueConstraint("post_id", "user_id"),)


class Comment(Base):
    """Bình luận nội dung (post / checkin / trip / place).

    THIẾT KẾ API: content_type nhận 4 giá trị trên; thiết kế API chỉ nêu
    "bài đăng / check-in / trip..." nên trip/place là thiết kế API mở rộng.
    """

    __tablename__ = "content_comments"

    id = Column(String, primary_key=True, default=new_uuid)
    content_id = Column(String, index=True, nullable=False)
    content_type = Column(String, nullable=False)  # "post"/"checkin"/"trip"/"place"
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    text = Column(Text, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class Review(Base):
    """Đánh giá địa điểm / hoạt động."""

    __tablename__ = "reviews"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    target_type = Column(String, nullable=False)  # "place" / "activity"
    target_id = Column(String, index=True, nullable=False)
    scores = Column(Text, default="{}")  # JSON {overall, food?, price?, space?, service?}
    text = Column(Text, default="")
    photo_urls = Column(Text, default="[]")  # JSON list[str]
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())

    def scores_dict(self) -> dict:
        return _load_json(self.scores, {})

    def photos(self) -> list:
        return _load_json(self.photo_urls, [])


class ReviewHelpful(Base):
    """Lượt "hữu ích" cho review.

    thiết kế mục 11 ghi review đạt 5 lượt "hữu ích" được
    thưởng sao, nhưng endpoint helpful không có trong danh sách trích;
    endpoint này chỉ đếm, CHƯA cộng sao vì công thức thưởng của bản demo.
    """

    __tablename__ = "review_helpful"

    id = Column(String, primary_key=True, default=new_uuid)
    review_id = Column(String, ForeignKey("reviews.id"), index=True, nullable=False)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    __table_args__ = (UniqueConstraint("review_id", "user_id"),)


class Follow(Base):
    """Quan hệ theo dõi — Bổ sung endpoint follow/unfollow để moments
    hoạt động (thiết kế API chỉ có moments + moments/read)."""

    __tablename__ = "follows"

    id = Column(String, primary_key=True, default=new_uuid)
    follower_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    following_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    __table_args__ = (UniqueConstraint("follower_id", "following_id"),)


class CityStory(Base):
    """Story theo thành phố (CityStoryItem / CityStoryGroup — THIẾT KẾ API)."""

    __tablename__ = "city_stories"

    id = Column(String, primary_key=True, default=new_uuid)
    city = Column(String, index=True, nullable=False)
    title = Column(String, default="")
    image_url = Column(String, nullable=True)
    place_id = Column(String, nullable=True)
    author_id = Column(String, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class CityStoryLike(Base):
    """Tim story thành phố (model CityStoryLikeResult — THIẾT KẾ API)."""

    __tablename__ = "city_story_likes"

    id = Column(String, primary_key=True, default=new_uuid)
    story_id = Column(String, ForeignKey("city_stories.id"), index=True, nullable=False)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    __table_args__ = (UniqueConstraint("story_id", "user_id"),)


class LocationImage(Base):
    """Ảnh địa điểm (thiết kế API — THIẾT KẾ API)."""

    __tablename__ = "location_images"

    id = Column(String, primary_key=True, default=new_uuid)
    place_id = Column(String, index=True, nullable=False)
    url = Column(String, nullable=False)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class FeedHide(Base):
    """Phản hồi feed (ẩn bài / ẩn tác giả / không quan tâm) —
    model FeedHide theo thiết kế API"""

    __tablename__ = "feed_hides"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    content_id = Column(String, index=True, nullable=False)
    action = Column(String, nullable=False)  # "hide" / "hide_author" / "not_interested"
    created_at = Column(DateTime(timezone=True), server_default=func.now())
