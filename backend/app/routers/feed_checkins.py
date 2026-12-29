"""Router cụm C: feed + checkins + posts + content-comments + reviews +
city-stories + following/moments + location-images.

Mọi endpoint, method và shape đều là THIẾT KẾ CỦA NHÓM theo thiết kế API
docs/API_CONTRACT.md mục 2.6 (checkins), 2.7 (feed), 2.8 (posts),
2.9 (content-comments), 2.10 (reviews), 2.44 (city-stories),
2.45 (following/moments), 2.52 (location-images) — chưa kiểm chứng
bằng dữ liệu thật.

Lệch / bổ sung khỏi thiết kế API (ghi rõ):
- POST/DELETE /checkins/{id}/like, /posts/{id}/like: Bổ sung (thiết kế API
  không liệt kê path like, chỉ có model CheckinLikeResult).
- POST /reviews/{id}/helpful: chỉ đếm, CHƯA cộng sao vì
  công thức thưởng "5 lượt hữu ích" chưa biết.
- POST/DELETE /following/{userId}: cần cho moments hoạt động.
- GET /feed/events: trả [] kèm meta note (sự kiện trong feed thuộc
  cụm system — làm phòng thủ).
- GET /checkins/videos: lọc photo_urls chứa ".mp4"; quyền PRO chưa
  kiểm chứng (thiết kế mục 11 ghi video là quyền PRO).
- GET /checkins/visited-wards: THIẾT KẾ CỦA NHÓM — suy từ check-in có
  location_verified; ward lấy từ cột city của bảng places nếu có,
  không có thì dùng place_id.
- GET /feed/for-your: thuật toán xếp hạng thật chưa biết, đang dùng
  mới-nhất-tạm (Post + Checkin gộp, sắp xếp created_at giảm dần).
- POST /checkins: TUYỆT ĐỐI KHÔNG dùng "+10 sao" (10 sao là phí mở
  trip mới). Thưởng qua checkin_stars_for() + award_stars()
  (tự giới hạn 50 sao/ngày).
- GET /reviews/eligibility: quy tắc MẶC ĐỊNH DEMO — đủ điều kiện nếu
  user đã check-in tại target đó (bảng checkins của chính cụm) HOẶC
  đã có activity order (bảng activity_orders chưa có thì bỏ qua).
"""
import json
import os
import uuid
from datetime import datetime, timezone

from fastapi import (
    APIRouter,
    Depends,
    File,
    Form,
    HTTPException,
    Query,
    UploadFile,
)
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.config import settings
from app.database import Base, get_db
from app.deps import get_current_user, pagination
from app.envelope import ok, page
from app.feed_checkins_models import (
    Checkin,
    CheckinLike,
    CityStory,
    CityStoryLike,
    Comment,
    FeedHide,
    Follow,
    LocationImage,
    Post,
    PostLike,
    Review,
    ReviewHelpful,
    _dump_json,
)
from app.schemas_feed_checkins import (
    CheckinContextOut,
    CheckinCreate,
    CheckinOut,
    CityStoryGroupOut,
    CityStoryOut,
    CommentCountOut,
    CommentCreate,
    CommentOut,
    FeedFeedbackCreate,
    FeedImpressionsCreate,
    FeedItemOut,
    FollowOut,
    LikeResultOut,
    LocationImageOut,
    PostCreate,
    PostOut,
    ReviewCreate,
    ReviewEligibilityOut,
    ReviewHelpfulOut,
    ReviewOut,
    VisitedWardOut,
)
from app.services_stars import award_stars, checkin_stars_for
from app.user_model import User, new_uuid

router_checkins = APIRouter(prefix="/v1/api/checkins", tags=["checkins"])
router_feed = APIRouter(prefix="/v1/api/feed", tags=["feed"])
router_posts = APIRouter(prefix="/v1/api/posts", tags=["posts"])
router_comments = APIRouter(prefix="/v1/api/content-comments", tags=["content-comments"])
router_reviews = APIRouter(prefix="/v1/api/reviews", tags=["reviews"])
router_city_stories = APIRouter(prefix="/v1/api/city-stories", tags=["city-stories"])
router_following = APIRouter(prefix="/v1/api/following", tags=["following"])
router_location_images = APIRouter(
    prefix="/v1/api/location-images", tags=["location-images"]
)

routers = [
    router_checkins,
    router_feed,
    router_posts,
    router_comments,
    router_reviews,
    router_city_stories,
    router_following,
    router_location_images,
]


def _dump(model) -> dict:
    return model.model_dump(by_alias=True, mode="json")


def _checkin_out(db: Session, c: Checkin) -> dict:
    likes = db.query(func.count(CheckinLike.id)).filter(
        CheckinLike.checkin_id == c.id,
    ).scalar() or 0
    return _dump(CheckinOut(
        id=c.id, user_id=c.user_id, place_id=c.place_id, trip_id=c.trip_id,
        activity_id=c.activity_id, caption=c.caption, photo_urls=c.photos(),
        photo_source=c.photo_source, location_verified=c.location_verified,
        stars_awarded=c.stars_awarded, visibility=c.visibility,
        ratings=c.ratings_dict(), like_count=int(likes), created_at=c.created_at,
    ))


def _post_out(db: Session, p: Post) -> dict:
    likes = db.query(func.count(PostLike.id)).filter(
        PostLike.post_id == p.id,
    ).scalar() or 0
    return _dump(PostOut(
        id=p.id, user_id=p.user_id, text=p.text, photo_urls=p.photos(),
        video_urls=p.videos(), place_id=p.place_id, trip_id=p.trip_id,
        like_count=int(likes), created_at=p.created_at,
    ))


def _review_out(db: Session, r: Review) -> dict:
    helpful = db.query(func.count(ReviewHelpful.id)).filter(
        ReviewHelpful.review_id == r.id,
    ).scalar() or 0
    return _dump(ReviewOut(
        id=r.id, user_id=r.user_id, target_type=r.target_type,
        target_id=r.target_id, scores=r.scores_dict(), text=r.text,
        photo_urls=r.photos(), helpful_count=int(helpful), created_at=r.created_at,
    ))


def _story_out(db: Session, s: CityStory) -> dict:
    likes = db.query(func.count(CityStoryLike.id)).filter(
        CityStoryLike.story_id == s.id,
    ).scalar() or 0
    return _dump(CityStoryOut(
        id=s.id, city=s.city, title=s.title, image_url=s.image_url,
        place_id=s.place_id, author_id=s.author_id, like_count=int(likes),
        created_at=s.created_at,
    ))


def _following_ids(db: Session, user_id: str) -> list[str]:
    return [
        row[0] for row in db.query(Follow.following_id).filter(
            Follow.follower_id == user_id,
        ).all()
    ]


def _place_cover_image(db: Session, place_id: str) -> str | None:
    """Ảnh đầu tiên của 1 place: Place.images[0] (qua _place_row phòng
    thủ); nếu rỗng thì ảnh đầu trong bảng location_images. None khi
    place không có ảnh nào."""
    place = _place_row(db, place_id)
    if place:
        try:
            images = json.loads(place.get("images") or "[]")
        except (TypeError, ValueError):
            images = []
        if isinstance(images, list) and images:
            return str(images[0])
    table = Base.metadata.tables.get("location_images")
    if table is None or "place_id" not in table.columns:
        return None
    try:
        row = (
            db.query(table)
            .filter(table.columns["place_id"] == place_id)
            .order_by(table.columns["created_at"])
            .first()
        )
    except Exception:
        return None
    if row is None:
        return None
    return getattr(row, "url", None) or None


def _trip_member_count(db: Session, trip_id: str) -> int:
    """Số thành viên của trip: đếm dòng bảng trip_members có trip_id
    khớp — đọc phòng thủ qua Base.metadata, không import model cụm B
    (cùng quy tắc _count_user_trips ở routers/auth_users.py:184).
    Bảng chưa có thì trả 1; trip không có member nào thì trả 1 (ít
    nhất có người tạo trip)."""
    members = Base.metadata.tables.get("trip_members")
    if members is None or "trip_id" not in members.columns:
        return 1
    try:
        count = db.query(func.count(members.columns["id"])).filter(
            members.columns["trip_id"] == trip_id,
        ).scalar() or 0
    except Exception:
        return 1
    return max(int(count), 1)


def _trip_summary(db: Session, trip_id: str | None) -> dict | None:
    """Tóm tắt trip cho feed: {id, title, coverImage, memberCount} —
    coverImage là ảnh của điểm đến đầu tiên có ảnh (cùng quy tắc
    _trip_cover_image cụm B). Đọc phòng thủ qua Base.metadata, không
    import model cụm B. None khi trip_id rỗng hoặc trip không tồn tại."""
    if not trip_id:
        return None
    trips = Base.metadata.tables.get("trips")
    if trips is None or "id" not in trips.columns:
        return None
    try:
        row = db.query(trips).filter(trips.columns["id"] == trip_id).first()
    except Exception:
        return None
    if row is None:
        return None
    cover = None
    dests = Base.metadata.tables.get("trip_destinations")
    if dests is not None and "trip_id" in dests.columns:
        try:
            dest_rows = (
                db.query(dests)
                .filter(dests.columns["trip_id"] == trip_id)
                .order_by(
                    dests.columns["day_index"], dests.columns["order_index"],
                )
                .all()
            )
        except Exception:
            dest_rows = []
        for dest in dest_rows:
            place_id = getattr(dest, "place_id", None)
            if not place_id:
                continue
            cover = _place_cover_image(db, place_id)
            if cover:
                break
    return {
        "id": str(getattr(row, "id")),
        "title": getattr(row, "title", "") or "",
        "coverImage": cover,
        "memberCount": _trip_member_count(db, trip_id),
    }


def _place_exists_defensive(db: Session, place_id: str) -> None:
    """Kiểm tra place tồn tại PHÒNG THỦ: nếu bảng "places" (cụm B) có
    trong Base.metadata.tables thì kiểm tra, không có → bỏ qua kiểm tra.
    Bảng places thuộc cụm B; cụm C chỉ tham chiếu bằng chuỗi, không import."""
    table = Base.metadata.tables.get("places")
    if table is None:
        return
    try:
        row = db.query(table).filter(table.columns["id"] == place_id).first()
    except Exception:
        return
    if row is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy địa điểm")


def _place_row(db: Session, place_id: str) -> dict | None:
    """Đọc 1 dòng bảng places (cụm B) phòng thủ, trả dict cột → giá trị
    (chỉ lấy các cột dạng str/int/float/bool/datetime). Không có bảng → None."""
    table = Base.metadata.tables.get("places")
    if table is None or "id" not in table.columns:
        return None
    try:
        row = db.query(table).filter(table.columns["id"] == place_id).first()
    except Exception:
        return None
    if row is None:
        return None
    out = {}
    for col in table.columns:
        try:
            value = getattr(row, col.name)
        except Exception:
            continue
        if isinstance(value, (str, int, float, bool)) or value is None:
            out[col.name] = value
        elif isinstance(value, datetime):
            out[col.name] = value.isoformat()
    return out


# ---------------------------------------------------------------- checkins
@router_checkins.post("")
def create_checkin(
    payload: CheckinCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Tạo check-in. Thưởng sao theo bảng MẶC ĐỊNH DEMO trong services_stars:
    camera+verified=5, camera=3, library+verified=2, library=1 — KHÔNG
    dùng "+10 sao" (10 sao là phí mở trip mới). award_stars() tự giới
    hạn 50 sao/ngày; hết hạn mức thì stars_awarded=0."""
    _place_exists_defensive(db, payload.place_id)
    checkin = Checkin(
        user_id=current_user.id,
        place_id=payload.place_id,
        trip_id=payload.trip_id,
        activity_id=payload.activity_id,
        caption=payload.caption or "",
        photo_urls=_dump_json(payload.photos),
        photo_source=payload.photo_source,
        location_verified=payload.location_verified,
        visibility=payload.visibility,
        ratings=_dump_json(
            payload.ratings.model_dump(exclude_none=True) if payload.ratings else {}
        ),
    )
    db.add(checkin)
    db.flush()
    # Tính sao: checkin_stars_for(photo_source, location_verified).
    stars = checkin_stars_for(payload.photo_source, payload.location_verified)
    awarded = award_stars(
        db, current_user.id, stars, "checkin",
        ref_type="checkin", ref_id=checkin.id,
    )
    checkin.stars_awarded = awarded
    db.commit()
    db.refresh(checkin)
    return ok(_checkin_out(db, checkin))


@router_checkins.get("")
def list_checkins(
    place_id: str | None = Query(default=None, alias="placeId"),
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    query = db.query(Checkin).order_by(Checkin.created_at.desc())
    if place_id:
        query = query.filter(Checkin.place_id == place_id)
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_checkin_out(db, c) for c in rows], total, skip, limit)


@router_checkins.get("/mine")
def my_checkins(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    query = db.query(Checkin).filter(Checkin.user_id == current_user.id).order_by(
        Checkin.created_at.desc()
    )
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_checkin_out(db, c) for c in rows], total, skip, limit)


@router_checkins.get("/feed")
def checkin_feed(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Feed check-in: check-in công khai mới nhất (THIẾT KẾ CỦA NHÓM)."""
    skip, limit = pg
    query = db.query(Checkin).filter(Checkin.visibility == "public").order_by(
        Checkin.created_at.desc()
    )
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_checkin_out(db, c) for c in rows], total, skip, limit)


@router_checkins.get("/following")
def checkin_following(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    ids = _following_ids(db, current_user.id)
    if not ids:
        return page([], 0, skip, limit)
    query = db.query(Checkin).filter(
        Checkin.user_id.in_(ids), Checkin.visibility == "public",
    ).order_by(Checkin.created_at.desc())
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_checkin_out(db, c) for c in rows], total, skip, limit)


@router_checkins.get("/context")
def checkin_context(
    place_id: str | None = Query(default=None, alias="placeId"),
    lat: float | None = Query(default=None),
    lon: float | None = Query(default=None),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Ngữ cảnh check-in: địa điểm + gợi ý xung quanh.

    THIẾT KẾ CỦA NHÓM: nearby lấy từ bảng places (cụm B) nếu có, không có thì [].
    lat/lon hiện chưa dùng để lọc (chưa có tọa độ trong bảng places
    của cụm B khi chạy độc lập) — ghi rõ để đối chiếu dữ liệu."""
    place = _place_row(db, place_id) if place_id else None
    nearby = []
    table = Base.metadata.tables.get("places")
    if table is not None:
        try:
            rows = db.query(table).limit(5).all()
            for row in rows:
                if place_id and getattr(row, "id", None) == place_id:
                    continue
                item = _place_row(db, getattr(row, "id", ""))
                if item:
                    nearby.append(item)
        except Exception:
            nearby = []
    return ok(_dump(CheckinContextOut(place=place, nearby_places=nearby)))


@router_checkins.get("/events/{event_id}")
def checkins_by_event(
    event_id: str,
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Check-in thuộc 1 sự kiện. THIẾT KẾ CỦA NHÓM: Checkin không có cột
    event_id trong thiết kế API — tạm trả [] (sự kiện thuộc cụm system)."""
    skip, limit = pg
    return page([], 0, skip, limit)


@router_checkins.get("/locations/{location_id}")
def checkins_by_location(
    location_id: str,
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Check-in tại 1 vị trí. THIẾT KẾ CỦA NHÓM: location_id ở đây hiểu là
    place_id (chưa phân biệt location/place trong thiết kế)."""
    skip, limit = pg
    query = db.query(Checkin).filter(Checkin.place_id == location_id).order_by(
        Checkin.created_at.desc()
    )
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_checkin_out(db, c) for c in rows], total, skip, limit)


@router_checkins.get("/places/{place_id}")
def checkins_by_place(
    place_id: str,
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    query = db.query(Checkin).filter(Checkin.place_id == place_id).order_by(
        Checkin.created_at.desc()
    )
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_checkin_out(db, c) for c in rows], total, skip, limit)


@router_checkins.get("/trips/{trip_id}")
def checkins_by_trip(
    trip_id: str,
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    query = db.query(Checkin).filter(Checkin.trip_id == trip_id).order_by(
        Checkin.created_at.desc()
    )
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_checkin_out(db, c) for c in rows], total, skip, limit)


@router_checkins.get("/users/{user_id}")
def checkins_by_user(
    user_id: str,
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    query = db.query(Checkin).filter(Checkin.user_id == user_id).order_by(
        Checkin.created_at.desc()
    )
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_checkin_out(db, c) for c in rows], total, skip, limit)


@router_checkins.get("/videos")
def checkin_videos(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Check-in dạng video: lọc photo_urls chứa ".mp4".

    THIẾT KẾ CỦA NHÓM: thiết kế API không tách cột video cho check-in nên lọc trên
    photo_urls. Quyền PRO chưa kiểm chứng (thiết kế mục 11 ghi video
    trong memory là quyền PRO) — endpoint hiện không chặn non-PRO.
    """
    skip, limit = pg
    rows = (
        db.query(Checkin)
        .filter(Checkin.visibility == "public")
        .order_by(Checkin.created_at.desc())
        .all()
    )
    videos = [c for c in rows if any(".mp4" in (u or "") for u in c.photos())]
    total = len(videos)
    return page(
        [_checkin_out(db, c) for c in videos[skip:skip + limit]], total, skip, limit,
    )


@router_checkins.get("/visited-wards")
def visited_wards(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Danh sách xã/phường đã đến (phục vụ Passport).

    THIẾT KẾ CỦA NHÓM: suy từ check-in có location_verified=True; ward lấy từ
    cột city của bảng places nếu có, không có thì dùng place_id.
    Chưa có bảng wards/provinces riêng — cần đối chiếu dữ liệu."""
    rows = (
        db.query(Checkin)
        .filter(
            Checkin.user_id == current_user.id,
            Checkin.location_verified == True,  # noqa: E712
        )
        .order_by(Checkin.created_at.desc())
        .all()
    )
    seen = {}
    for c in rows:
        if c.place_id in seen:
            continue
        place = _place_row(db, c.place_id)
        ward = (place or {}).get("city") or c.place_id
        seen[c.place_id] = _dump(VisitedWardOut(
            ward=str(ward), place_id=c.place_id, visited_at=c.created_at,
        ))
    return ok(list(seen.values()))


@router_checkins.post("/{checkin_id}/like")
def like_checkin(
    checkin_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Tim check-in. thiết kế API không liệt kê path like."""
    checkin = db.get(Checkin, checkin_id)
    if checkin is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy check-in")
    existing = db.query(CheckinLike).filter(
        CheckinLike.checkin_id == checkin_id,
        CheckinLike.user_id == current_user.id,
    ).first()
    if existing is not None:
        raise HTTPException(status_code=409, detail="Đã thích check-in này")
    db.add(CheckinLike(checkin_id=checkin_id, user_id=current_user.id))
    db.commit()
    count = db.query(func.count(CheckinLike.id)).filter(
        CheckinLike.checkin_id == checkin_id,
    ).scalar() or 0
    return ok(_dump(LikeResultOut(liked=True, like_count=int(count))))


@router_checkins.delete("/{checkin_id}/like")
def unlike_checkin(
    checkin_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Bỏ tim check-in. Bổ sung."""
    like = db.query(CheckinLike).filter(
        CheckinLike.checkin_id == checkin_id,
        CheckinLike.user_id == current_user.id,
    ).first()
    if like is None:
        raise HTTPException(status_code=404, detail="Chưa thích check-in này")
    db.delete(like)
    db.commit()
    count = db.query(func.count(CheckinLike.id)).filter(
        CheckinLike.checkin_id == checkin_id,
    ).scalar() or 0
    return ok(_dump(LikeResultOut(liked=False, like_count=int(count))))


# ---------------------------------------------------------------- feed
@router_feed.get("/for-your")
def feed_for_you(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Feed "Dành cho bạn": gộp Post + Checkin mới nhất, sắp xếp
    created_at giảm dần.

    THIẾT KẾ CỦA NHÓM: thuật toán xếp hạng thật chưa biết (thiết kế API: "xếp hạng
    do server quyết — thuật toán chưa biết"), đang dùng mới-nhất-tạm.
    Bài đã bị ẩn qua /feed/feedback (action hide/hide_author) được loại.
    """
    skip, limit = pg
    hides = db.query(FeedHide).filter(FeedHide.user_id == current_user.id).all()
    hidden_ids = {h.content_id for h in hides if h.action == "hide"}
    hidden_authors = {h.content_id for h in hides if h.action == "hide_author"}
    items = []
    for p in db.query(Post).order_by(Post.created_at.desc()).limit(200).all():
        if p.id in hidden_ids or p.user_id in hidden_authors:
            continue
        items.append(_dump(FeedItemOut(
            kind="post", id=p.id, user_id=p.user_id, text=p.text,
            photo_urls=p.photos(), place_id=p.place_id,
            trip_id=p.trip_id, trip=_trip_summary(db, p.trip_id),
            created_at=p.created_at,
        )))
    for c in db.query(Checkin).filter(
        Checkin.visibility == "public",
    ).order_by(Checkin.created_at.desc()).limit(200).all():
        if c.id in hidden_ids or c.user_id in hidden_authors:
            continue
        items.append(_dump(FeedItemOut(
            kind="checkin", id=c.id, user_id=c.user_id, caption=c.caption,
            photo_urls=c.photos(), place_id=c.place_id,
            trip_id=c.trip_id, trip=_trip_summary(db, c.trip_id),
            created_at=c.created_at,
        )))
    items.sort(key=lambda it: it.get("createdAt") or "", reverse=True)
    total = len(items)
    return page(items[skip:skip + limit], total, skip, limit)


@router_feed.get("/events")
def feed_events(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Sự kiện trong feed — các sự kiện SẮP TỚI từ bảng events (cụm
    system), xếp theo giờ bắt đầu, tối đa 10. Trước đây cụm C trả []
    kèm meta note vì chưa nối bảng events; nay đọc bảng thật (phòng thủ:
    bảng chưa có thì trả [] kèm meta note như cũ)."""
    try:
        from app.system_models import Event

        now = datetime.now(timezone.utc)
        events = (
            db.query(Event)
            .filter(Event.start_time >= now)
            .order_by(Event.start_time.asc())
            .limit(10)
            .all()
        )
        return ok([
            {
                "id": e.id,
                "title": e.title,
                "kind": "event",
                "city": e.city or "",
                "startTime": e.start_time.isoformat() if e.start_time else None,
                "placeId": e.place_id,
            }
            for e in events
        ])
    except Exception:
        db.rollback()
        return ok([], meta={
            "note": "Không đọc được bảng events — trả danh sách rỗng",
        })


@router_feed.post("/feedback")
def feed_feedback(
    payload: FeedFeedbackCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    db.add(FeedHide(
        user_id=current_user.id,
        content_id=payload.content_id,
        action=payload.action,
    ))
    db.commit()
    return ok({"ok": True})


@router_feed.post("/impressions")
def feed_impressions(
    payload: FeedImpressionsCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Ghi nhận đã xem: chỉ log số lượng, không lưu chi tiết từng
    contentId (THIẾT KẾ CỦA NHÓM — phục vụ xếp hạng, chưa biết server thật lưu gì)."""
    return ok({"ok": True}, meta={"count": len(payload.content_ids)})


# ---------------------------------------------------------------- posts
@router_posts.get("")
def list_posts(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    query = db.query(Post).order_by(Post.created_at.desc())
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_post_out(db, p) for p in rows], total, skip, limit)


@router_posts.post("")
def create_post(
    payload: PostCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Đăng bài — đi qua nút "Viết bài" trên Profile (giao diện hồ sơ),
    KHÔNG qua menu nút +."""
    if not (payload.text or "").strip() and not payload.photos and not payload.videos:
        raise HTTPException(
            status_code=422, detail="Bài đăng cần có nội dung, ảnh hoặc video",
        )
    post = Post(
        user_id=current_user.id,
        text=payload.text or "",
        photo_urls=_dump_json(payload.photos),
        video_urls=_dump_json(payload.videos),
        place_id=payload.place_id,
        trip_id=payload.trip_id,
    )
    db.add(post)
    db.commit()
    db.refresh(post)
    return ok(_post_out(db, post))


@router_posts.get("/feed")
def post_feed(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    query = db.query(Post).order_by(Post.created_at.desc())
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_post_out(db, p) for p in rows], total, skip, limit)


@router_posts.get("/following")
def post_following(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    ids = _following_ids(db, current_user.id)
    if not ids:
        return page([], 0, skip, limit)
    query = db.query(Post).filter(Post.user_id.in_(ids)).order_by(
        Post.created_at.desc()
    )
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_post_out(db, p) for p in rows], total, skip, limit)


@router_posts.post("/{post_id}/like")
def like_post(
    post_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Tim bài đăng. Bổ sung."""
    post = db.get(Post, post_id)
    if post is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy bài đăng")
    existing = db.query(PostLike).filter(
        PostLike.post_id == post_id,
        PostLike.user_id == current_user.id,
    ).first()
    if existing is not None:
        raise HTTPException(status_code=409, detail="Đã thích bài đăng này")
    db.add(PostLike(post_id=post_id, user_id=current_user.id))
    db.commit()
    count = db.query(func.count(PostLike.id)).filter(
        PostLike.post_id == post_id,
    ).scalar() or 0
    return ok(_dump(LikeResultOut(liked=True, like_count=int(count))))


@router_posts.delete("/{post_id}/like")
def unlike_post(
    post_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Bỏ tim bài đăng. Bổ sung."""
    like = db.query(PostLike).filter(
        PostLike.post_id == post_id,
        PostLike.user_id == current_user.id,
    ).first()
    if like is None:
        raise HTTPException(status_code=404, detail="Chưa thích bài đăng này")
    db.delete(like)
    db.commit()
    count = db.query(func.count(PostLike.id)).filter(
        PostLike.post_id == post_id,
    ).scalar() or 0
    return ok(_dump(LikeResultOut(liked=False, like_count=int(count))))


# ---------------------------------------------------------------- content-comments
@router_comments.get("")
def list_comments(
    content_id: str = Query(..., alias="contentId"),
    content_type: str = Query(..., alias="contentType"),
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    query = db.query(Comment).filter(
        Comment.content_id == content_id,
        Comment.content_type == content_type,
    ).order_by(Comment.created_at.asc())
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_dump(CommentOut.model_validate(r)) for r in rows], total, skip, limit)


@router_comments.post("")
def create_comment(
    payload: CommentCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if not payload.text.strip():
        raise HTTPException(status_code=422, detail="Bình luận không được để trống")
    comment = Comment(
        content_id=payload.content_id,
        content_type=payload.content_type,
        user_id=current_user.id,
        text=payload.text,
    )
    db.add(comment)
    db.commit()
    db.refresh(comment)
    return ok(_dump(CommentOut.model_validate(comment)))


@router_comments.get("/count")
def count_comments(
    content_id: str = Query(..., alias="contentId"),
    content_type: str = Query(..., alias="contentType"),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    count = db.query(func.count(Comment.id)).filter(
        Comment.content_id == content_id,
        Comment.content_type == content_type,
    ).scalar() or 0
    return ok(_dump(CommentCountOut(count=int(count))))


# ---------------------------------------------------------------- reviews
@router_reviews.post("")
def create_review(
    payload: ReviewCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    review = Review(
        user_id=current_user.id,
        target_type=payload.target_type,
        target_id=payload.target_id,
        scores=_dump_json(payload.scores),
        text=payload.text or "",
        photo_urls=_dump_json(payload.photos),
    )
    db.add(review)
    db.commit()
    db.refresh(review)
    return ok(_review_out(db, review))


@router_reviews.get("")
def list_reviews(
    target_type: str | None = Query(default=None, alias="targetType"),
    target_id: str | None = Query(default=None, alias="targetId"),
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    query = db.query(Review).order_by(Review.created_at.desc())
    if target_type:
        query = query.filter(Review.target_type == target_type)
    if target_id:
        query = query.filter(Review.target_id == target_id)
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_review_out(db, r) for r in rows], total, skip, limit)


@router_reviews.get("/places/{place_id}")
def reviews_by_place(
    place_id: str,
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    query = db.query(Review).filter(
        Review.target_type == "place", Review.target_id == place_id,
    ).order_by(Review.created_at.desc())
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_review_out(db, r) for r in rows], total, skip, limit)


@router_reviews.get("/activity-bookings/{booking_id}")
def reviews_by_booking(
    booking_id: str,
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Đánh giá của 1 lần đặt hoạt động. THIẾT KẾ CỦA NHÓM: target_id ở đây
    hiểu là id booking (target_type="activity")."""
    skip, limit = pg
    query = db.query(Review).filter(
        Review.target_type == "activity", Review.target_id == booking_id,
    ).order_by(Review.created_at.desc())
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_review_out(db, r) for r in rows], total, skip, limit)


@router_reviews.get("/eligibility")
def review_eligibility(
    target_id: str = Query(..., alias="targetId"),
    target_type: str = Query(..., alias="targetType"),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Kiểm tra đủ điều kiện đánh giá không.

    Quy tắc MẶC ĐỊNH DEMO (ghi rõ): đủ điều kiện nếu user đã check-in
    tại target đó (bảng checkins của chính cụm) HOẶC đã có activity
    order (bảng activity_orders chưa có thì bỏ qua kiểm tra này).
    Chưa check-in → {eligible: false, reason: "Bạn cần check-in hoặc
    đặt hoạt động trước"}.
    """
    eligible = False
    if target_type == "place":
        hit = db.query(Checkin).filter(
            Checkin.user_id == current_user.id,
            Checkin.place_id == target_id,
        ).first()
        eligible = hit is not None
    elif target_type == "activity":
        hit = db.query(Checkin).filter(
            Checkin.user_id == current_user.id,
            Checkin.activity_id == target_id,
        ).first()
        eligible = hit is not None
        # Bảng activity_orders thuộc cụm khác — nếu có thì kiểm tra thêm.
        table = Base.metadata.tables.get("activity_orders")
        if table is not None and "user_id" in table.columns:
            try:
                cols = table.columns
                q = db.query(table).filter(cols["user_id"] == current_user.id)
                if "activity_id" in cols:
                    q = q.filter(cols["activity_id"] == target_id)
                if q.first() is not None:
                    eligible = True
            except Exception:
                pass
    if eligible:
        return ok(_dump(ReviewEligibilityOut(eligible=True)))
    return ok(_dump(ReviewEligibilityOut(
        eligible=False,
        reason="Bạn cần check-in hoặc đặt hoạt động trước",
    )))


@router_reviews.get("/feed")
def review_feed(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    query = db.query(Review).order_by(Review.created_at.desc())
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_review_out(db, r) for r in rows], total, skip, limit)


@router_reviews.get("/users/me")
def my_reviews(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    query = db.query(Review).filter(Review.user_id == current_user.id).order_by(
        Review.created_at.desc()
    )
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_review_out(db, r) for r in rows], total, skip, limit)


@router_reviews.get("/users/me/profile")
def my_reviews_profile(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Đánh giá hiển thị trên hồ sơ của tôi — THIẾT KẾ CỦA NHÓM: cùng dữ liệu
    với /reviews/users/me (chưa biết khác biệt thật khi đối chiếu)."""
    skip, limit = pg
    query = db.query(Review).filter(Review.user_id == current_user.id).order_by(
        Review.created_at.desc()
    )
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_review_out(db, r) for r in rows], total, skip, limit)


@router_reviews.post("/{review_id}/helpful")
def mark_review_helpful(
    review_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Đánh dấu review "hữu ích". chỉ đếm, CHƯA cộng sao:
    thiết kế mục 11 ghi review đạt 5 lượt hữu ích được thưởng sao nhưng
    công thức thưởng chưa biết, nên endpoint này không cộng sao."""
    review = db.get(Review, review_id)
    if review is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy đánh giá")
    existing = db.query(ReviewHelpful).filter(
        ReviewHelpful.review_id == review_id,
        ReviewHelpful.user_id == current_user.id,
    ).first()
    if existing is not None:
        raise HTTPException(status_code=409, detail="Đã đánh dấu hữu ích rồi")
    db.add(ReviewHelpful(review_id=review_id, user_id=current_user.id))
    db.commit()
    count = db.query(func.count(ReviewHelpful.id)).filter(
        ReviewHelpful.review_id == review_id,
    ).scalar() or 0
    return ok(_dump(ReviewHelpfulOut(helpful=True, helpful_count=int(count))))


# ---------------------------------------------------------------- city-stories
@router_city_stories.get("")
def list_city_stories(
    city: str | None = Query(default=None),
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    query = db.query(CityStory).order_by(CityStory.created_at.desc())
    if city:
        query = query.filter(CityStory.city == city)
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page([_story_out(db, s) for s in rows], total, skip, limit)


@router_city_stories.get("/feed")
def city_story_feed(
    city: str | None = Query(default=None),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Feed stories: nhóm theo thành phố (CityStoryGroup — THIẾT KẾ CỦA NHÓM)."""
    query = db.query(CityStory).order_by(CityStory.created_at.desc())
    if city:
        query = query.filter(CityStory.city == city)
    groups: dict[str, list] = {}
    for s in query.all():
        groups.setdefault(s.city, []).append(_story_out(db, s))
    return ok([_dump(CityStoryGroupOut(city=c, stories=items))
               for c, items in groups.items()])


@router_city_stories.get("/{story_id}")
def get_city_story(
    story_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    story = db.get(CityStory, story_id)
    if story is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy story")
    return ok(_story_out(db, story))


@router_city_stories.post("/{story_id}/like")
def like_city_story(
    story_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    story = db.get(CityStory, story_id)
    if story is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy story")
    existing = db.query(CityStoryLike).filter(
        CityStoryLike.story_id == story_id,
        CityStoryLike.user_id == current_user.id,
    ).first()
    if existing is not None:
        raise HTTPException(status_code=409, detail="Đã thích story này")
    db.add(CityStoryLike(story_id=story_id, user_id=current_user.id))
    db.commit()
    count = db.query(func.count(CityStoryLike.id)).filter(
        CityStoryLike.story_id == story_id,
    ).scalar() or 0
    return ok(_dump(LikeResultOut(liked=True, like_count=int(count))))


# ---------------------------------------------------------------- following / moments
@router_following.post("/{user_id}")
def follow_user(
    user_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Theo dõi 1 người dùng. cần cho moments hoạt động."""
    if user_id == current_user.id:
        raise HTTPException(status_code=400, detail="Không thể theo dõi chính mình")
    target = db.get(User, user_id)
    if target is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy người dùng")
    existing = db.query(Follow).filter(
        Follow.follower_id == current_user.id,
        Follow.following_id == user_id,
    ).first()
    if existing is not None:
        raise HTTPException(status_code=409, detail="Đã theo dõi người dùng này")
    follow = Follow(follower_id=current_user.id, following_id=user_id)
    db.add(follow)
    db.commit()
    db.refresh(follow)
    return ok(_dump(FollowOut.model_validate(follow)))


@router_following.delete("/{user_id}")
def unfollow_user(
    user_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Bỏ theo dõi. Bổ sung."""
    follow = db.query(Follow).filter(
        Follow.follower_id == current_user.id,
        Follow.following_id == user_id,
    ).first()
    if follow is None:
        raise HTTPException(status_code=404, detail="Chưa theo dõi người dùng này")
    db.delete(follow)
    db.commit()
    return ok({"ok": True})


@router_following.get("/moments")
def following_moments(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Moments: post + check-in mới của người tôi follow (THIẾT KẾ CỦA NHÓM)."""
    skip, limit = pg
    ids = _following_ids(db, current_user.id)
    if not ids:
        return page([], 0, skip, limit)
    items = []
    for p in db.query(Post).filter(Post.user_id.in_(ids)).order_by(
        Post.created_at.desc()
    ).limit(200).all():
        items.append(_dump(FeedItemOut(
            kind="post", id=p.id, user_id=p.user_id, text=p.text,
            photo_urls=p.photos(), place_id=p.place_id, created_at=p.created_at,
        )))
    for c in db.query(Checkin).filter(
        Checkin.user_id.in_(ids), Checkin.visibility == "public",
    ).order_by(Checkin.created_at.desc()).limit(200).all():
        items.append(_dump(FeedItemOut(
            kind="checkin", id=c.id, user_id=c.user_id, caption=c.caption,
            photo_urls=c.photos(), place_id=c.place_id, created_at=c.created_at,
        )))
    items.sort(key=lambda it: it.get("createdAt") or "", reverse=True)
    total = len(items)
    return page(items[skip:skip + limit], total, skip, limit)


@router_following.post("/moments/read")
def read_moments(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Đánh dấu đã xem moments — THIẾT KẾ CỦA NHÓM: không lưu trạng thái riêng
    (chưa biết server thật lưu gì), chỉ trả {ok: true}."""
    return ok({"ok": True})


# ---------------------------------------------------------------- location-images
@router_location_images.get("")
def list_location_images(
    place_id: str | None = Query(default=None, alias="placeId"),
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    query = db.query(LocationImage).order_by(LocationImage.created_at.desc())
    if place_id:
        query = query.filter(LocationImage.place_id == place_id)
    total = query.count()
    rows = query.offset(skip).limit(limit).all()
    return page(
        [_dump(LocationImageOut.model_validate(r)) for r in rows], total, skip, limit,
    )


@router_location_images.post("")
def upload_location_image(
    place_id: str = Form(..., alias="placeId"),
    file: UploadFile = File(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Thêm ảnh cho 1 địa điểm (multipart `file` + `placeId` — THIẾT KẾ CỦA NHÓM).
    Lưu vào <UPLOAD_DIR>/places/<uuid>.<ext>, trả {url} dạng
    /uploads/places/<tên file>. Không hardcode base URL."""
    content = file.file.read()
    max_bytes = settings.MAX_UPLOAD_MB * 1024 * 1024
    if len(content) > max_bytes:
        raise HTTPException(
            status_code=413,
            detail=f"Ảnh vượt quá {settings.MAX_UPLOAD_MB} MB",
        )
    ext = os.path.splitext(file.filename or "")[1].lower().lstrip(".")
    if ext not in ("png", "jpg", "jpeg", "webp", "gif"):
        ext = "jpg"
    filename = f"{uuid.uuid4().hex}.{ext}"
    place_dir = os.path.join(settings.UPLOAD_DIR, "places")
    os.makedirs(place_dir, exist_ok=True)
    with open(os.path.join(place_dir, filename), "wb") as fh:
        fh.write(content)
    url = f"/uploads/places/{filename}"
    row = LocationImage(place_id=place_id, url=url, user_id=current_user.id)
    db.add(row)
    db.commit()
    db.refresh(row)
    return ok(_dump(LocationImageOut.model_validate(row)))


# Router gộp (để main.py / test dùng 1 biến `router` duy nhất).
# Đặt ở CUỐI file: include_router copy route tại lúc gọi, nên phải chạy
# sau khi mọi decorator @router_* đã đăng ký xong.
router = APIRouter()
for _r in routers:
    router.include_router(_r)
