"""Router cụm B: trips + places + foods + routes.

Mọi endpoint, method và shape đều là THIẾT KẾ CỦA NHÓM theo thiết kế API
docs/API_CONTRACT.md mục 2.3 (trips), 2.4 (places), 2.5 (foods),
2.36 (routes), chưa kiểm chứng bằng dữ liệu thật.

Lệch khỏi thiết kế API (ghi rõ):
- Các endpoint mời / xin vào trip (POST /trips/{id}/invitations,
  POST /trips/invitations/{id}/accept|decline,
  POST /trips/{id}/access-requests,
  POST /trips/access-requests/{id}/approve|reject) là Bổ sung:
  thiết kế API chỉ liệt kê endpoint xem lời mời / yêu cầu đang
  chờ và ghi chú "không thấy endpoint riêng cho accept/decline" —
  luồng mời không thể hoàn thành nếu thiếu chúng.
- GET /routes/day: polyline luôn [] kèm meta note "chưa có routing
  thật" — chưa có provider routing (Goong) nối vào cụm này.
- GET /trips/following: phòng thủ theo bảng "follows" của cụm C —
  nếu bảng chưa tồn tại (chạy độc lập cụm B) trả [] kèm meta note.
- GET /trips/{id}: trip public thì ai (đã đăng nhập) cũng xem được;
  trip private chỉ owner/member.
"""
import json
import math
import random
import string

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.database import Base, get_db
from app.deps import get_current_user, pagination, require_admin
from app.envelope import ok, page
from app.services_stars import deduct_stars
from app.schemas_trips_places import (
    AccessRequestCreate,
    FoodOut,
    InvitationCreate,
    JoinByCodeRequest,
    PlaceAdminUpdate,
    PlaceOut,
    PlaceTileOut,
    RouteDayOut,
    RouteStopOut,
    SubTypeCountOut,
    TripAccessRequestOut,
    TripCreate,
    TripDetailOut,
    TripDestinationOut,
    TripInvitationOut,
    TripMemberOut,
    TripOut,
    TripStatsOut,
    TripUpdate,
)
from app.trips_places_models import (
    Food,
    Place,
    Trip,
    TripAccessRequest,
    TripDestination,
    TripInvitation,
    TripMember,
    _json_list,
)
from app.user_model import User

TRIP_CREATE_STAR_COST = 10  # theo thiết kế: mở trip mới tốn 10 sao.

router_trips = APIRouter(prefix="/v1/api/trips", tags=["trips"])
router_places = APIRouter(prefix="/v1/api/places", tags=["places"])
router_foods = APIRouter(prefix="/v1/api/foods", tags=["foods"])
router_routes = APIRouter(prefix="/v1/api/routes", tags=["routes"])
routers = [router_trips, router_places, router_foods, router_routes]
router = router_trips  # alias: file này xuất nhiều router, router chính là trips.


# ---------------------------------------------------------------- helpers
def _dump(model) -> dict:
    return model.model_dump(by_alias=True, mode="json")


def _new_invite_code(db: Session) -> str:
    """Mã mời 6 ký tự A-Z0-9, unique (thử lại nếu trùng)."""
    alphabet = string.ascii_uppercase + string.digits
    for _ in range(20):
        code = "".join(random.choices(alphabet, k=6))
        if db.query(Trip).filter(Trip.invite_code == code).first() is None:
            return code
    raise HTTPException(status_code=500, detail="Không tạo được mã mời")


def _get_trip_or_404(db: Session, trip_id: str) -> Trip:
    trip = db.get(Trip, trip_id)
    if trip is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy trip")
    return trip


def _member_role(db: Session, trip_id: str, user_id: str) -> str | None:
    member = (
        db.query(TripMember)
        .filter(TripMember.trip_id == trip_id, TripMember.user_id == user_id)
        .first()
    )
    return member.role if member else None


def _require_can_view(db: Session, trip: Trip, user: User) -> None:
    if trip.visibility == "public":
        return
    if trip.owner_id == user.id:
        return
    if _member_role(db, trip.id, user.id) is not None:
        return
    raise HTTPException(status_code=403, detail="Bạn không có quyền xem trip này")


def _require_owner_or_admin(db: Session, trip: Trip, user: User) -> None:
    if trip.owner_id == user.id:
        return
    if _member_role(db, trip.id, user.id) in ("owner", "admin"):
        return
    raise HTTPException(status_code=403, detail="Chỉ owner/admin mới được làm việc này")


def _add_member(db: Session, trip_id: str, user_id: str, role: str = "member") -> TripMember:
    existing = (
        db.query(TripMember)
        .filter(TripMember.trip_id == trip_id, TripMember.user_id == user_id)
        .first()
    )
    if existing is not None:
        return existing
    member = TripMember(trip_id=trip_id, user_id=user_id, role=role)
    db.add(member)
    db.flush()
    return member


def _place_cover_image(db: Session, place_id: str) -> str | None:
    """Ảnh đầu tiên của 1 place: Place.images[0]; nếu rỗng thì ảnh đầu
    trong bảng location_images (cụm C, đọc phòng thủ qua metadata).
    Trả None khi place không có ảnh nào."""
    place = db.get(Place, place_id)
    if place is not None:
        images = _json_list(place.images)
        if images:
            return images[0]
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


def _trip_cover_image(db: Session, trip: Trip) -> str | None:
    """Ảnh bìa trip = ảnh của điểm đến ĐẦU TIÊN (theo day/order) có ảnh.
    Điểm đến đầu không có ảnh thì xét điểm tiếp theo (vd trip Huế:
    sân bay Phú Bài không có ảnh → Meliá Vinpearl Hue)."""
    dests = (
        db.query(TripDestination)
        .filter(TripDestination.trip_id == trip.id)
        .order_by(TripDestination.day_index, TripDestination.order_index)
        .all()
    )
    for dest in dests:
        if not dest.place_id:
            continue
        cover = _place_cover_image(db, dest.place_id)
        if cover:
            return cover
    return None


def _trip_stats(db: Session, trip: Trip) -> TripStatsOut:
    member_count = (
        db.query(func.count(TripMember.id))
        .filter(TripMember.trip_id == trip.id).scalar() or 0
    )
    dests = (
        db.query(TripDestination)
        .filter(TripDestination.trip_id == trip.id).all()
    )
    total_cost = sum(d.price_minor or 0 for d in dests)
    return TripStatsOut(
        member_count=int(member_count),
        destination_count=len(dests),
        total_cost=int(total_cost),
    )


def _trip_detail(db: Session, trip: Trip) -> dict:
    dests = (
        db.query(TripDestination)
        .filter(TripDestination.trip_id == trip.id)
        .order_by(TripDestination.day_index, TripDestination.order_index)
        .all()
    )
    members = (
        db.query(TripMember)
        .filter(TripMember.trip_id == trip.id)
        .order_by(TripMember.joined_at).all()
    )
    detail = TripDetailOut(
        **_dump(TripOut.model_validate(trip)),
        destinations=[_dump(TripDestinationOut.model_validate(d)) for d in dests],
        members=[_dump(TripMemberOut.model_validate(m)) for m in members],
        stats=_dump(_trip_stats(db, trip)),
        cover_image=_trip_cover_image(db, trip),
    )
    return _dump(detail)


def _validate_destinations(db: Session, destinations) -> None:
    """404 nếu destination gắn place_id không tồn tại; 422 nếu
    thiếu cả place_id lẫn name."""
    for dest in destinations:
        if dest.place_id:
            if db.get(Place, dest.place_id) is None:
                raise HTTPException(status_code=404, detail="Không tìm thấy địa điểm")
        elif not dest.name:
            raise HTTPException(
                status_code=422, detail="Điểm đến cần có placeId hoặc name"
            )


def _create_destinations(db: Session, trip_id: str, destinations) -> None:
    for dest in destinations:
        name = dest.name
        if not name and dest.place_id:
            place = db.get(Place, dest.place_id)
            name = place.name if place else ""
        db.add(TripDestination(
            trip_id=trip_id,
            place_id=dest.place_id,
            name=name or "",
            day_index=dest.day_index,
            order_index=dest.order_index,
            start_time=dest.start_time,
            price_minor=dest.price_minor,
            note=dest.note,
        ))


# ---------------------------------------------------------------- trips
@router_trips.get("/following")
def list_following_trips(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Trip của người tôi đang theo dõi (THIẾT KẾ CỦA NHÓM, thiết kế API).

    Phòng thủ: bảng "follows" thuộc cụm C. Nếu bảng chưa có trong
    Base.metadata (chạy độc lập cụm B) thì trả [] kèm meta note.
    """
    skip, limit = pg
    follows_table = Base.metadata.tables.get("follows")
    if follows_table is None:
        return page([], 0, skip, limit) | {
            "meta": {
                "total": 0, "skip": skip, "limit": limit,
                "note": "Bảng follows (cụm C) chưa có — chưa thể xác định người đang theo dõi",
            }
        }
    cols = set(follows_table.c.keys())
    follower_col = next(
        (c for c in ("follower_id", "user_id", "from_user_id") if c in cols), None
    )
    followed_col = next(
        (c for c in ("following_id", "followed_id", "followee_id",
                     "to_user_id", "target_user_id") if c in cols), None
    )
    if follower_col is None or followed_col is None:
        return page([], 0, skip, limit) | {
            "meta": {
                "total": 0, "skip": skip, "limit": limit,
                "note": "Bảng follows có cấu trúc chưa nhận diện được",
            }
        }
    followed_ids = [
        row[0] for row in db.query(follows_table.c[followed_col])
        .filter(follows_table.c[follower_col] == current_user.id).all()
    ]
    if not followed_ids:
        return page([], 0, skip, limit)
    query = db.query(Trip).filter(Trip.owner_id.in_(followed_ids))
    total = query.count()
    trips = query.order_by(Trip.created_at.desc()).offset(skip).limit(limit).all()
    return page([_dump(TripOut.model_validate(t)) for t in trips], total, skip, limit)


@router_trips.get("/invitations/pending")
def list_pending_invitations(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Lời mời vào trip đang chờ tôi trả lời (THIẾT KẾ CỦA NHÓM, thiết kế API)."""
    skip, limit = pg
    query = (
        db.query(TripInvitation)
        .filter(
            TripInvitation.invitee_id == current_user.id,
            TripInvitation.status == "pending",
        )
        .order_by(TripInvitation.created_at.desc())
    )
    total = query.count()
    items = []
    for inv in query.offset(skip).limit(limit).all():
        out = TripInvitationOut.model_validate(inv)
        trip = db.get(Trip, inv.trip_id)
        out.trip_title = trip.title if trip else None
        items.append(_dump(out))
    return page(items, total, skip, limit)


@router_trips.get("/access-requests/pending")
def list_pending_access_requests(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Yêu cầu xin vào trip của tôi đang chờ duyệt (THIẾT KẾ CỦA NHÓM, mục 2.3)."""
    skip, limit = pg
    my_trip_ids = [
        row[0] for row in db.query(TripMember.trip_id)
        .filter(
            TripMember.user_id == current_user.id,
            TripMember.role.in_(("owner", "admin")),
        ).all()
    ]
    owned_ids = [
        row[0] for row in db.query(Trip.id)
        .filter(Trip.owner_id == current_user.id).all()
    ]
    trip_ids = list(set(my_trip_ids) | set(owned_ids))
    if not trip_ids:
        return page([], 0, skip, limit)
    query = (
        db.query(TripAccessRequest)
        .filter(
            TripAccessRequest.trip_id.in_(trip_ids),
            TripAccessRequest.status == "pending",
        )
        .order_by(TripAccessRequest.created_at.desc())
    )
    total = query.count()
    items = []
    for req in query.offset(skip).limit(limit).all():
        out = TripAccessRequestOut.model_validate(req)
        trip = db.get(Trip, req.trip_id)
        out.trip_title = trip.title if trip else None
        items.append(_dump(out))
    return page(items, total, skip, limit)


@router_trips.post("/join-by-code")
def join_by_code(
    payload: JoinByCodeRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Tham gia trip bằng mã mời (THIẾT KẾ CỦA NHÓM, thiết kế API)."""
    code = payload.code.strip().upper()
    trip = db.query(Trip).filter(Trip.invite_code == code).first()
    if trip is None:
        raise HTTPException(status_code=404, detail="Mã mời không đúng")
    if _member_role(db, trip.id, current_user.id) is not None:
        raise HTTPException(status_code=409, detail="Bạn đã là thành viên trip này")
    _add_member(db, trip.id, current_user.id, role="member")
    db.commit()
    db.refresh(trip)
    return ok(_trip_detail(db, trip))


@router_trips.post("/invitations/{invitation_id}/accept")
def accept_invitation(
    invitation_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """chấp nhận lời mời vào trip (xem docstring đầu file)."""
    inv = db.get(TripInvitation, invitation_id)
    if inv is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy lời mời")
    if inv.invitee_id != current_user.id:
        raise HTTPException(status_code=403, detail="Lời mời này không dành cho bạn")
    if inv.status != "pending":
        raise HTTPException(status_code=409, detail="Lời mời đã được xử lý")
    inv.status = "accepted"
    _add_member(db, inv.trip_id, current_user.id, role="member")
    db.commit()
    return ok(_dump(TripInvitationOut.model_validate(inv)))


@router_trips.post("/invitations/{invitation_id}/decline")
def decline_invitation(
    invitation_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """từ chối lời mời vào trip (xem docstring đầu file)."""
    inv = db.get(TripInvitation, invitation_id)
    if inv is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy lời mời")
    if inv.invitee_id != current_user.id:
        raise HTTPException(status_code=403, detail="Lời mời này không dành cho bạn")
    if inv.status != "pending":
        raise HTTPException(status_code=409, detail="Lời mời đã được xử lý")
    inv.status = "declined"
    db.commit()
    return ok(_dump(TripInvitationOut.model_validate(inv)))


@router_trips.post("/access-requests/{request_id}/approve")
def approve_access_request(
    request_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """duyệt yêu cầu xin vào trip (xem docstring đầu file)."""
    req = db.get(TripAccessRequest, request_id)
    if req is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy yêu cầu")
    trip = _get_trip_or_404(db, req.trip_id)
    _require_owner_or_admin(db, trip, current_user)
    if req.status != "pending":
        raise HTTPException(status_code=409, detail="Yêu cầu đã được xử lý")
    req.status = "approved"
    _add_member(db, req.trip_id, req.requester_id, role="member")
    db.commit()
    return ok(_dump(TripAccessRequestOut.model_validate(req)))


@router_trips.post("/access-requests/{request_id}/reject")
def reject_access_request(
    request_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """từ chối yêu cầu xin vào trip (xem docstring đầu file)."""
    req = db.get(TripAccessRequest, request_id)
    if req is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy yêu cầu")
    trip = _get_trip_or_404(db, req.trip_id)
    _require_owner_or_admin(db, trip, current_user)
    if req.status != "pending":
        raise HTTPException(status_code=409, detail="Yêu cầu đã được xử lý")
    req.status = "rejected"
    db.commit()
    return ok(_dump(TripAccessRequestOut.model_validate(req)))


@router_trips.get("")
def list_my_trips(
    status: str | None = Query(default=None),
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Trip của tôi — là owner hoặc member (THIẾT KẾ CỦA NHÓM, thiết kế API)."""
    skip, limit = pg
    if status is not None and status not in ("upcoming", "ongoing", "done"):
        raise HTTPException(status_code=422, detail="status phải là upcoming/ongoing/done")
    member_trip_ids = db.query(TripMember.trip_id).filter(
        TripMember.user_id == current_user.id
    )
    query = db.query(Trip).filter(
        (Trip.owner_id == current_user.id) | (Trip.id.in_(member_trip_ids))
    )
    if status:
        query = query.filter(Trip.status == status)
    total = query.count()
    trips = query.order_by(Trip.created_at.desc()).offset(skip).limit(limit).all()
    return page([_dump(TripOut.model_validate(t)) for t in trips], total, skip, limit)


@router_trips.post("")
def create_trip(
    payload: TripCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Tạo trip mới — TỐN 10 SAO (THIẾT KẾ CỦA NHÓM, thiết kế API + mục 11).

    Không đủ sao -> 402, không tạo trip. Tạo invite_code 6 ký tự unique
    và thêm owner làm TripMember role "owner".
    """
    _validate_destinations(db, payload.destinations)
    if not deduct_stars(
        db, current_user.id, TRIP_CREATE_STAR_COST, "create_trip",
        ref_type="trip",
    ):
        raise HTTPException(status_code=402, detail="Không đủ sao để tạo trip")
    budget = payload.budget if payload.budget is not None else payload.budget_minor
    trip = Trip(
        owner_id=current_user.id,
        title=payload.title,
        start_date=payload.start_date,
        end_date=payload.end_date,
        budget_minor=budget,
        currency=payload.currency or "VND",
        status="upcoming",
        visibility=payload.visibility or "private",
        invite_code=_new_invite_code(db),
    )
    db.add(trip)
    db.flush()
    _add_member(db, trip.id, current_user.id, role="owner")
    _create_destinations(db, trip.id, payload.destinations)
    db.commit()
    db.refresh(trip)
    return ok(_trip_detail(db, trip))


@router_trips.get("/{trip_id}")
def get_trip(
    trip_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Chi tiết trip + destinations + members + stats (THIẾT KẾ CỦA NHÓM, mục 2.3)."""
    trip = _get_trip_or_404(db, trip_id)
    _require_can_view(db, trip, current_user)
    return ok(_trip_detail(db, trip))


@router_trips.patch("/{trip_id}")
def update_trip(
    trip_id: str,
    payload: TripUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Sửa trip — chỉ owner/admin (THIẾT KẾ CỦA NHÓM, thiết kế API)."""
    trip = _get_trip_or_404(db, trip_id)
    _require_owner_or_admin(db, trip, current_user)
    data = payload.model_dump(exclude_unset=True)
    if "destinations" in data and data["destinations"] is not None:
        _validate_destinations(db, payload.destinations)
        db.query(TripDestination).filter(
            TripDestination.trip_id == trip.id
        ).delete(synchronize_session=False)
        _create_destinations(db, trip.id, payload.destinations)
    if payload.title is not None:
        trip.title = payload.title
    if payload.start_date is not None:
        trip.start_date = payload.start_date
    if payload.end_date is not None:
        trip.end_date = payload.end_date
    if payload.budget is not None or payload.budget_minor is not None:
        trip.budget_minor = (
            payload.budget if payload.budget is not None else payload.budget_minor
        )
    if payload.currency is not None:
        trip.currency = payload.currency
    if payload.status is not None:
        trip.status = payload.status
    if payload.visibility is not None:
        trip.visibility = payload.visibility
    if trip.start_date and trip.end_date and trip.end_date < trip.start_date:
        raise HTTPException(
            status_code=422, detail="Ngày kết thúc phải sau ngày bắt đầu"
        )
    db.commit()
    db.refresh(trip)
    return ok(_trip_detail(db, trip))


@router_trips.delete("/{trip_id}")
def delete_trip(
    trip_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Xóa trip — chỉ owner (THIẾT KẾ CỦA NHÓM, thiết kế API)."""
    trip = _get_trip_or_404(db, trip_id)
    if trip.owner_id != current_user.id:
        raise HTTPException(status_code=403, detail="Chỉ owner mới được xóa trip")
    db.query(TripDestination).filter(TripDestination.trip_id == trip.id).delete(
        synchronize_session=False
    )
    db.query(TripMember).filter(TripMember.trip_id == trip.id).delete(
        synchronize_session=False
    )
    db.query(TripInvitation).filter(TripInvitation.trip_id == trip.id).delete(
        synchronize_session=False
    )
    db.query(TripAccessRequest).filter(TripAccessRequest.trip_id == trip.id).delete(
        synchronize_session=False
    )
    db.delete(trip)
    db.commit()
    return ok({"deleted": True, "id": trip_id})


@router_trips.post("/{trip_id}/invitations")
def invite_to_trip(
    trip_id: str,
    payload: InvitationCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """owner/admin mời 1 người vào trip (xem docstring đầu file)."""
    trip = _get_trip_or_404(db, trip_id)
    _require_owner_or_admin(db, trip, current_user)
    invitee = db.get(User, payload.user_id)
    if invitee is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy người được mời")
    if _member_role(db, trip.id, payload.user_id) is not None:
        raise HTTPException(status_code=409, detail="Người này đã là thành viên trip")
    existing = (
        db.query(TripInvitation)
        .filter(
            TripInvitation.trip_id == trip.id,
            TripInvitation.invitee_id == payload.user_id,
            TripInvitation.status == "pending",
        )
        .first()
    )
    if existing is not None:
        raise HTTPException(status_code=409, detail="Đã gửi lời mời đang chờ trả lời")
    inv = TripInvitation(
        trip_id=trip.id, inviter_id=current_user.id,
        invitee_id=payload.user_id, status="pending",
    )
    db.add(inv)
    db.commit()
    db.refresh(inv)
    return ok(_dump(TripInvitationOut.model_validate(inv)))


@router_trips.post("/{trip_id}/access-requests")
def request_access(
    trip_id: str,
    payload: AccessRequestCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """xin vào trip (xem docstring đầu file)."""
    trip = _get_trip_or_404(db, trip_id)
    if _member_role(db, trip.id, current_user.id) is not None:
        raise HTTPException(status_code=409, detail="Bạn đã là thành viên trip này")
    existing = (
        db.query(TripAccessRequest)
        .filter(
            TripAccessRequest.trip_id == trip.id,
            TripAccessRequest.requester_id == current_user.id,
            TripAccessRequest.status == "pending",
        )
        .first()
    )
    if existing is not None:
        raise HTTPException(status_code=409, detail="Bạn đã gửi yêu cầu đang chờ duyệt")
    req = TripAccessRequest(
        trip_id=trip.id, requester_id=current_user.id,
        status="pending", message=payload.message,
    )
    db.add(req)
    db.commit()
    db.refresh(req)
    return ok(_dump(TripAccessRequestOut.model_validate(req)))


# ---------------------------------------------------------------- places
@router_places.get("/search/sub-type-counts")
def place_sub_type_counts(
    q: str = Query(default=""),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Đếm kết quả tìm kiếm theo từng loại con (THIẾT KẾ CỦA NHÓM, thiết kế API)."""
    query = db.query(Place)
    if q:
        like = f"%{q}%"
        query = query.filter(
            (Place.name.ilike(like))
            | (Place.original_name.ilike(like))
            | (Place.city.ilike(like))
        )
    rows = (
        query.with_entities(Place.sub_type, func.count(Place.id))
        .group_by(Place.sub_type)
        .order_by(func.count(Place.id).desc())
        .all()
    )
    return ok([_dump(SubTypeCountOut(sub_type=r[0], count=int(r[1]))) for r in rows])


@router_places.get("/search")
def search_places(
    q: str = Query(default=""),
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Tìm địa điểm theo từ khóa (THIẾT KẾ CỦA NHÓM, thiết kế API)."""
    skip, limit = pg
    query = db.query(Place)
    if q:
        like = f"%{q}%"
        query = query.filter(
            (Place.name.ilike(like))
            | (Place.original_name.ilike(like))
            | (Place.city.ilike(like))
        )
    total = query.count()
    items = query.order_by(Place.review_count.desc()).offset(skip).limit(limit).all()
    return page([_dump(PlaceOut.model_validate(p)) for p in items], total, skip, limit)


@router_places.get("/trending")
def trending_places(
    limit: int = Query(default=20, ge=1, le=20),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Địa điểm đang hot — xếp theo review_count giảm dần (THIẾT KẾ CỦA NHÓM, mục 2.4)."""
    items = (
        db.query(Place).order_by(Place.review_count.desc()).limit(limit).all()
    )
    return ok(
        [_dump(PlaceOut.model_validate(p)) for p in items],
        meta={"total": len(items), "limit": limit},
    )


@router_places.get("/map-tiles")
def map_tiles(
    min_lat: float | None = Query(default=None, alias="minLat"),
    max_lat: float | None = Query(default=None, alias="maxLat"),
    min_lng: float | None = Query(default=None, alias="minLng"),
    max_lng: float | None = Query(default=None, alias="maxLng"),
    lat: float | None = Query(default=None),
    lon: float | None = Query(default=None),
    radius_km: float | None = Query(default=None, alias="radiusKm"),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Pin/lớp phủ bản đồ theo vùng đang xem (THIẾT KẾ CỦA NHÓM, thiết kế API).

    Nhận bbox (minLat/maxLat/minLng/maxLng) hoặc tâm + bán kính
    (lat/lon/radiusKm). Không có vùng nào -> 422.
    """
    if min_lat is not None and max_lat is not None and min_lng is not None and max_lng is not None:
        lo_lat, hi_lat, lo_lng, hi_lng = min_lat, max_lat, min_lng, max_lng
    elif lat is not None and lon is not None and radius_km is not None:
        d_lat = radius_km / 111.0
        d_lng = radius_km / max(111.0 * math.cos(math.radians(lat)), 1.0)
        lo_lat, hi_lat = lat - d_lat, lat + d_lat
        lo_lng, hi_lng = lon - d_lng, lon + d_lng
    else:
        raise HTTPException(
            status_code=422,
            detail="Cần vùng bản đồ: minLat/maxLat/minLng/maxLng hoặc lat/lon/radiusKm",
        )
    items = (
        db.query(Place)
        .filter(
            Place.lat.isnot(None), Place.lng.isnot(None),
            Place.lat >= lo_lat, Place.lat <= hi_lat,
            Place.lng >= lo_lng, Place.lng <= hi_lng,
        )
        .order_by(Place.review_count.desc())
        .limit(100)
        .all()
    )
    return ok(
        [_dump(PlaceTileOut.model_validate(p)) for p in items],
        meta={"total": len(items)},
    )


@router_places.get("")
def list_places(
    category: str | None = Query(default=None),
    city: str | None = Query(default=None),
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Danh sách địa điểm, lọc category/city (THIẾT KẾ CỦA NHÓM, thiết kế API)."""
    skip, limit = pg
    query = db.query(Place)
    if category:
        query = query.filter(Place.category == category)
    if city:
        query = query.filter(Place.city == city)
    total = query.count()
    items = query.order_by(Place.review_count.desc()).offset(skip).limit(limit).all()
    return page([_dump(PlaceOut.model_validate(p)) for p in items], total, skip, limit)


@router_places.get("/{place_id}")
def get_place(
    place_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Chi tiết địa điểm + tripCount (THIẾT KẾ CỦA NHÓM, thiết kế API).

    tripCount = "Có trong N lịch trình" = số TripDestination có place_id này.
    """
    place = db.get(Place, place_id)
    if place is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy địa điểm")
    trip_count = (
        db.query(func.count(TripDestination.id))
        .filter(TripDestination.place_id == place.id).scalar() or 0
    )
    out = _dump(PlaceOut.model_validate(place))
    out["tripCount"] = int(trip_count)
    return ok(out)


@router_places.patch("/{place_id}")
def update_place_admin(
    place_id: str,
    body: PlaceAdminUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_admin),
):
    """Admin sửa mô tả + ảnh của địa điểm (demo — Bổ sung, không có trong
    thiết kế API: ứng dụng chưa thấy endpoint sửa place, tự thêm để demo quản
    trị nội dung).

    Chỉ 2 field được sửa: ``description`` (tối đa 5000 ký tự) và ``images``
    (tối đa 20 URL, thay thế toàn bộ list cũ). Field nào None thì giữ
    nguyên. Ảnh mới up trước qua POST /v1/api/files/upload (hoặc
    POST /v1/api/location-images) rồi PATCH list URL nhận được.
    401 khi chưa đăng nhập, 403 khi không phải admin, 404 khi place
    không tồn tại, 422 khi vượt giới hạn độ dài/số ảnh.
    """
    place = db.get(Place, place_id)
    if place is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy địa điểm")
    if body.description is not None:
        place.description = body.description
    if body.images is not None:
        place.images = json.dumps(body.images, ensure_ascii=False)
    db.commit()
    db.refresh(place)
    return ok(_dump(PlaceOut.model_validate(place)))


# ---------------------------------------------------------------- foods
@router_foods.get("")
def list_foods(
    city: str | None = Query(default=None),
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Danh sách món ăn / đặc sản theo thành phố (THIẾT KẾ CỦA NHÓM, thiết kế API)."""
    skip, limit = pg
    query = db.query(Food)
    if city:
        query = query.filter(Food.city == city)
    total = query.count()
    items = query.order_by(Food.review_count.desc()).offset(skip).limit(limit).all()
    return page([_dump(FoodOut.model_validate(f)) for f in items], total, skip, limit)


# ---------------------------------------------------------------- routes
@router_routes.get("/day")
def route_day(
    trip_id: str = Query(..., alias="tripId"),
    day: int = Query(..., ge=1),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Lộ trình 1 ngày trong trip (THIẾT KẾ CỦA NHÓM, thiết kế API).

    Trả danh sách điểm dừng theo thứ tự (từ TripDestination của ngày đó)
    + polyline: [] kèm meta note "chưa có routing thật" — chưa có
    provider routing nối vào cụm này.
    """
    trip = _get_trip_or_404(db, trip_id)
    _require_can_view(db, trip, current_user)
    dests = (
        db.query(TripDestination)
        .filter(
            TripDestination.trip_id == trip.id,
            TripDestination.day_index == day,
        )
        .order_by(TripDestination.order_index)
        .all()
    )
    place_ids = [d.place_id for d in dests if d.place_id]
    places = {p.id: p for p in db.query(Place).filter(Place.id.in_(place_ids)).all()} if place_ids else {}
    stops = []
    for d in dests:
        stop = RouteStopOut.model_validate(d)
        place = places.get(d.place_id) if d.place_id else None
        if place is not None:
            stop.lat = place.lat
            stop.lng = place.lng
        stops.append(_dump(stop))
    data = _dump(RouteDayOut(trip_id=trip.id, day=day, stops=stops, polyline=[]))
    return ok(data, meta={
        "note": "chưa có routing thật — polyline trống, chỉ trả thứ tự điểm dừng",
        "stopCount": len(stops),
    })
