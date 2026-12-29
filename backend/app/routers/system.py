"""Router cụm F (system): notifications, devices, files, goong, weather,
search, saved-places, saved-posts, saved-categories, events, meetups,
contributions, place-edit-suggestions, social-location, reports, public, ws.

Mọi endpoint, method và shape đều là THIẾT KẾ CỦA NHÓM theo thiết kế API
docs/API_CONTRACT.md mục 2.28–2.30, 2.33–2.35, 2.39–2.43, 2.47–2.51,
2.53 — chưa kiểm chứng bằng dữ liệu thật.

Lệch khỏi thiết kế API (ghi rõ):
- POST /v1/api/events/{id}/attend là endpoint Bổ sung (thiết kế API không liệt
  kê) — cần để user tham gia sự kiện; cần đối chiếu dữ liệu.
- KHÔNG tạo /saved-places/toggle (tên do MVP tự đặt, không có trong hợp
  đồng) — dùng POST /saved-places + POST /saved-places/remove.
- Goong / Weather / social-location / public configs / public geo /
  public music-tracks: MOCK (chưa có key Goong, chưa có API thời tiết thật,
  chưa có AI trích địa điểm thật) — dữ liệu xác định, ghi rõ MOCK.
- Các endpoint /public đọc bảng của cụm khác (hotels, activities, trips)
  đều PHÒNG THỦ: bảng chưa tồn tại (cụm khác chưa viết model) thì trả []
  hoặc 404 kèm meta note, không import model cụm khác, chỉ kiểm tra bảng
  trong metadata qua SQL thô.
- WebSocket /v1/api/ws: token lấy từ query param (THIẾT KẾ CỦA NHÓM — cách truyền
  token lúc bắt tay chưa biết); token sai đóng code 4401. Chỉ echo +
  ping/pong tối thiểu — realtime đầy đủ (broadcast theo trip room) chưa
  implement, cần dữ liệu để biết format message thật.
"""
import hashlib
import json
import math
import os
import uuid
from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, File, HTTPException, Query, Request, UploadFile, WebSocket, WebSocketDisconnect
from sqlalchemy import func, text
from sqlalchemy.orm import Session

from app.config import settings
from app.database import Base, get_db
from app.deps import get_current_user, pagination
from app.envelope import ok, page
from app.schemas_system import (
    ContributionCreate,
    ContributionOut,
    DeviceCreate,
    DeviceOut,
    EventAttend,
    EventAttendeeOut,
    EventCreate,
    EventOut,
    GoongPlaceOut,
    GoongPredictionOut,
    MeetupCreate,
    MeetupOut,
    NotificationOut,
    PlaceEditSuggestionCreate,
    PlaceEditSuggestionOut,
    ReportCreate,
    SavedCategoryCreate,
    SavedCategoryOut,
    SavedPlaceCreate,
    SavedPlaceOut,
    SavedPlaceRemove,
    SavedPostCreate,
    SavedPostOut,
    SocialLocationJobCreate,
    SocialLocationJobOut,
    UploadedFileOut,
)
from app.security import decode_token
from app.system_models import (
    Contribution,
    Device,
    Event,
    EventAttendee,
    Meetup,
    Notification,
    PlaceEditSuggestion,
    Report,
    SavedCategory,
    SavedPlace,
    SavedPost,
    SocialLocationJob,
    UploadedFile,
)
from app.user_model import User

# ---------------------------------------------------------------- helpers


def _dump(model, obj):
    """Serialize 1 ORM object qua schema CamelModel (JSON camelCase)."""
    return model.model_validate(obj).model_dump(mode="json", by_alias=True)


def _dump_list(model, items):
    return [_dump(model, i) for i in items]


def _event_counts(db: Session, event_ids: list[str]) -> dict[str, int]:
    """Đếm người tham gia cho nhiều event bằng 1 query GROUP BY (tránh N+1).

    Event ORM không có cột attendee_count nên EventOut mặc định 0 khi dump
    trực tiếp — mọi endpoint trả EventOut phải đi qua _event_out(_list)."""
    if not event_ids:
        return {}
    rows = (
        db.query(EventAttendee.event_id, func.count(EventAttendee.id))
        .filter(EventAttendee.event_id.in_(event_ids))
        .group_by(EventAttendee.event_id)
        .all()
    )
    return {event_id: n for event_id, n in rows}


def _event_out(db: Session, event, counts: dict[str, int] | None = None) -> dict:
    """Serialize 1 Event kèm attendeeCount (0 nếu chưa có ai tham gia)."""
    data = _dump(EventOut, event)
    if counts is None:
        counts = _event_counts(db, [event.id])
    data["attendeeCount"] = counts.get(event.id, 0)
    return data


def _event_out_list(db: Session, events) -> list[dict]:
    """Serialize danh sách Event kèm attendeeCount (1 query đếm chung)."""
    counts = _event_counts(db, [e.id for e in events])
    return [_event_out(db, e, counts) for e in events]


def _table_rows(db: Session, table: str) -> list[dict]:
    """PHÒNG THỦ: đọc toàn bộ 1 bảng của cụm khác qua SQL thô.

    Bảng có thể chưa tồn tại (cụm khác chưa viết model) hoặc cột chưa biết
    — lỗi nào cũng trả [] thay vì làm hỏng request. Không import model cụm
    khác, chỉ kiểm tra bảng trong metadata / bắt lỗi truy vấn.
    """
    try:
        rows = db.execute(text(f'SELECT * FROM "{table}"')).mappings().all()
        return [dict(r) for r in rows]
    except Exception:
        db.rollback()
        return []


def _table_row_by_id(db: Session, table: str, row_id: str) -> dict | None:
    rows = _table_rows(db, table)
    for r in rows:
        if str(r.get("id")) == str(row_id):
            return r
    return None


def _empty_table_note(table: str, label: str) -> str | None:
    """Note khi GET /public/* trả rỗng: phân biệt bảng chưa tồn tại
    (model chưa được import) với bảng có rồi nhưng chưa có dòng nào
    (vd bảng hotels có model nhưng seed không tạo khách sạn nào).
    Trước đây cả 2 trường hợp đều báo 'chưa tồn tại' gây hiểu lầm."""
    if table not in Base.metadata.tables:
        return f"Bảng {table} chưa tồn tại (cụm E chưa viết model) — trả danh sách rỗng"
    return f"Chưa có dữ liệu {label} — trả danh sách rỗng"


# Map snake_case -> camelCase cho các cột hay gặp của bảng cụm khác
# (activities/hotels). GET /public/* trả dict thô từ SQL nên trước đây
# chỉ có price_minor, còn Flutter đọc priceMinor -> luôn 0đ
# (báo cáo §6.2-9). Giữ nguyên key snake_case cũ, THÊM key camelCase.
_CAMEL_ALIASES = {
    "price_minor": "priceMinor",
    "place_id": "placeId",
    "review_count": "reviewCount",
    "duration_minutes": "durationMinutes",
    "partner_id": "partnerId",
    "created_at": "createdAt",
    "updated_at": "updatedAt",
}


def _public_row(row: dict) -> dict:
    """Bản sao của 1 dòng public + key camelCase (additive)."""
    out = dict(row)
    for snake, camel in _CAMEL_ALIASES.items():
        if snake in row and camel not in out:
            out[camel] = row[snake]
    return out


def _haversine_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    """Khoảng cách MOCK đơn giản (công thức haversine) — dùng cho meetups/context."""
    r = 6371.0
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp = math.radians(lat2 - lat1)
    dl = math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * r * math.asin(math.sqrt(a))


# ---------------------------------------------------------------- notifications
router_notifications = APIRouter(prefix="/v1/api/notifications", tags=["notifications"])


@router_notifications.get("")
def list_notifications(
    type: str | None = Query(default=None, description="all | invite | request (THIẾT KẾ CỦA NHÓM)"),
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Danh sách thông báo của tôi. type=all (hoặc bỏ trống) = tất cả;
    type=invite/request lọc theo type. THIẾT KẾ CỦA NHÓM."""
    skip, limit = pg
    q = db.query(Notification).filter(Notification.user_id == current_user.id)
    if type and type != "all":
        q = q.filter(Notification.type == type)
    total = q.count()
    items = q.order_by(Notification.created_at.desc()).offset(skip).limit(limit).all()
    return page(_dump_list(NotificationOut, items), total, skip, limit)


@router_notifications.get("/unread-count")
def unread_count(db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    count = (
        db.query(func.count(Notification.id))
        .filter(Notification.user_id == current_user.id, Notification.is_read == False)  # noqa: E712
        .scalar()
    )
    return ok({"count": count})


@router_notifications.post("/read-all")
def read_all(db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    updated = (
        db.query(Notification)
        .filter(Notification.user_id == current_user.id, Notification.is_read == False)  # noqa: E712
        .update({"is_read": True})
    )
    db.commit()
    return ok({"ok": True, "updated": updated})


@router_notifications.get("/devices")
def list_notification_devices(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    q = db.query(Device).filter(Device.user_id == current_user.id)
    total = q.count()
    items = q.order_by(Device.created_at.desc()).offset(skip).limit(limit).all()
    return page(_dump_list(DeviceOut, items), total, skip, limit)


@router_notifications.post("/{notif_id}/read")
def read_one(
    notif_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    item = (
        db.query(Notification)
        .filter(Notification.id == notif_id, Notification.user_id == current_user.id)
        .first()
    )
    if item is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy thông báo")
    item.is_read = True
    db.commit()
    return ok({"ok": True})


# ---------------------------------------------------------------- devices
router_devices = APIRouter(prefix="/v1/api/devices", tags=["devices"])


@router_devices.post("/")
def register_device(
    payload: DeviceCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Đăng ký thiết bị nhận push. Trùng fcm_token của cùng user → trả lại
    bản ghi cũ, không tạo trùng. THIẾT KẾ CỦA NHÓM."""
    existing = (
        db.query(Device)
        .filter(Device.user_id == current_user.id, Device.fcm_token == payload.fcm_token)
        .first()
    )
    if existing is not None:
        return ok(_dump(DeviceOut, existing))
    device = Device(user_id=current_user.id, fcm_token=payload.fcm_token, platform=payload.platform)
    db.add(device)
    db.commit()
    db.refresh(device)
    return ok(_dump(DeviceOut, device))


@router_devices.delete("/{device_id}")
def unregister_device(
    device_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    device = (
        db.query(Device)
        .filter(Device.id == device_id, Device.user_id == current_user.id)
        .first()
    )
    if device is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy thiết bị")
    db.delete(device)
    db.commit()
    return ok({"ok": True})


# ---------------------------------------------------------------- files
router_files = APIRouter(prefix="/v1/api/files", tags=["files"])


def _save_upload(db: Session, user: User, upload: UploadFile, content: bytes) -> UploadedFile:
    """Lưu 1 file đã đọc vào settings.UPLOAD_DIR/<uuid>.<ext>."""
    ext = ""
    if upload.filename and "." in upload.filename:
        ext = "." + upload.filename.rsplit(".", 1)[-1].lower()
    name = f"{uuid.uuid4().hex}{ext}"
    os.makedirs(settings.UPLOAD_DIR, exist_ok=True)
    path = os.path.join(settings.UPLOAD_DIR, name)
    with open(path, "wb") as f:
        f.write(content)
    record = UploadedFile(
        user_id=user.id,
        filename=upload.filename or name,
        url=f"/uploads/{name}",
        size_bytes=len(content),
        mime_type=upload.content_type,
    )
    db.add(record)
    db.commit()
    db.refresh(record)
    return record


def _check_size(content: bytes) -> None:
    if len(content) > settings.MAX_UPLOAD_MB * 1024 * 1024:
        raise HTTPException(
            status_code=413,
            detail=f"File vượt quá giới hạn {settings.MAX_UPLOAD_MB} MB",
        )


# Chỉ nhận ảnh/video/âm thanh. Trước đây mọi content-type đều được chấp
# nhận (kể cả .exe/.html) rồi phục vụ lại qua /uploads StaticFiles.
# LƯU Ý: Dio mặc định gửi application/octet-stream khi client không gắn
# contentType — client đã gắn đúng type theo đuôi file (xem
# lib/core/files/upload_mime.dart) nên upload thật không bị chặn.
_ALLOWED_UPLOAD_TYPES = ("image/", "video/", "audio/")


def _check_upload_type(upload: UploadFile) -> None:
    ctype = (upload.content_type or "").split(";")[0].strip().lower()
    if not ctype.startswith(_ALLOWED_UPLOAD_TYPES):
        raise HTTPException(
            status_code=415,
            detail="Chỉ nhận file ảnh, video hoặc âm thanh",
        )


@router_files.post("/upload")
async def upload_file(
    file: UploadFile = File(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    _check_upload_type(file)
    content = await file.read()
    _check_size(content)
    record = _save_upload(db, current_user, file, content)
    return ok({"url": record.url, "fileId": record.id})


@router_files.post("/upload-multiple")
async def upload_multiple(
    request: Request,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Multipart `files[]` (thiết kế API) — chấp nhận cả field `files` để phòng
    thủ client gửi tên khác. Tối đa 10 file. THIẾT KẾ CỦA NHÓM."""
    form = await request.form()
    files: list[UploadFile] = []
    # Lưu ý: request.form() trả về starlette.datastructures.UploadFile,
    # khác class với fastapi.UploadFile (FastAPI 0.119) nên KHÔNG dùng
    # isinstance(UploadFile) — mọi giá trị không phải str đều là file.
    for key in ("files[]", "files"):
        files.extend(v for v in form.getlist(key) if not isinstance(v, str))
    if not files:
        raise HTTPException(status_code=422, detail="Chưa chọn file nào")
    if len(files) > 10:
        raise HTTPException(status_code=400, detail="Tối đa 10 file mỗi lần upload")
    # Kiểm tra type + size của TẤT CẢ file trước khi lưu file nào (tránh
    # lưu dở 1 nửa rồi mới báo lỗi ở file sau).
    contents: list[bytes] = []
    for upload in files:
        _check_upload_type(upload)
        content = await upload.read()
        _check_size(content)
        contents.append(content)
    results = []
    for upload, content in zip(files, contents):
        record = _save_upload(db, current_user, upload, content)
        results.append({"url": record.url, "fileId": record.id})
    return ok(results)


@router_files.post("/upload-audio")
async def upload_audio(
    file: UploadFile = File(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Chỉ nhận audio/* — mime khác trả 415. THIẾT KẾ CỦA NHÓM."""
    if not (file.content_type or "").startswith("audio/"):
        raise HTTPException(status_code=415, detail="Chỉ nhận file âm thanh (audio/*)")
    content = await file.read()
    _check_size(content)
    record = _save_upload(db, current_user, file, content)
    return ok({"url": record.url, "fileId": record.id})

# ---------------------------------------------------------------- goong (MOCK)
router_goong = APIRouter(prefix="/v1/api/goong", tags=["goong"])

# MOCK: 3 gợi ý mẫu Hà Nội dùng khi bảng places chưa có (cụm B chưa viết
# model). Chưa có key Goong — KHÔNG gọi api goong thật.
_GOONG_SAMPLES = [
    {"placeId": "goong-sample-hoan-kiem", "name": "Hồ Hoàn Kiếm", "address": "Hoàn Kiếm, Hà Nội"},
    {"placeId": "goong-sample-nha-tho-lon", "name": "Nhà Thờ Lớn Hà Nội", "address": "Hoàn Kiếm, Hà Nội"},
    {"placeId": "goong-sample-lang-chu-tich", "name": "Lăng Chủ tịch Hồ Chí Minh", "address": "Ba Đình, Hà Nội"},
]


@router_goong.get("/autocomplete")
def goong_autocomplete(
    input: str = Query(default=""),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """MOCK: gợi ý từ bảng places nếu có trong metadata (tìm theo tên);
    không có bảng thì trả 3 gợi ý mẫu Hà Nội. THIẾT KẾ CỦA NHÓM."""
    rows = _table_rows(db, "places")
    if rows:
        needle = input.strip().lower()
        out = []
        for r in rows:
            name = str(r.get("name") or r.get("title") or "")
            if needle and needle not in name.lower():
                continue
            out.append(
                {
                    "placeId": str(r.get("id")),
                    "name": name,
                    "address": str(r.get("address") or ""),
                }
            )
        return ok(out[:10])
    return ok([dict(s) for s in _GOONG_SAMPLES])


@router_goong.get("/geocode")
def goong_geocode(
    address: str = Query(default=""),
    current_user: User = Depends(get_current_user),
):
    """MOCK: địa chỉ chứa "Hoàn Kiếm" → tọa độ Hồ Hoàn Kiếm; không thì tọa
    độ mặc định Hà Nội kèm note. THIẾT KẾ CỦA NHÓM."""
    lat, lng = 21.0278, 105.8342
    note = "MOCK — tọa độ mặc định Hà Nội (chưa có key Goong)"
    if "hoàn kiếm" in address.lower():
        note = "MOCK — tọa độ Hồ Hoàn Kiếm (chưa có key Goong)"
    return ok({"lat": lat, "lng": lng, "note": note})


@router_goong.get("/place-detail")
def goong_place_detail(
    placeId: str = Query(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """MOCK: chi tiết từ bảng places nếu có; không có bảng / không tìm thấy
    thì 404. THIẾT KẾ CỦA NHÓM."""
    for sample in _GOONG_SAMPLES:
        if sample["placeId"] == placeId:
            return ok({**sample, "lat": 21.0278, "lng": 105.8342, "type": "place"})
    row = _table_row_by_id(db, "places", placeId)
    if row is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy địa điểm")
    return ok(
        {
            "placeId": str(row.get("id")),
            "name": str(row.get("name") or row.get("title") or ""),
            "address": str(row.get("address") or ""),
            "lat": row.get("lat"),
            "lng": row.get("lng"),
            "type": str(row.get("type") or row.get("category") or "") or None,
        }
    )


# ---------------------------------------------------------------- weather (MOCK)
router_weather = APIRouter(prefix="/v1/api/weather", tags=["weather"])


def _weather_for(key: str) -> dict:
    """MOCK xác định (deterministic): cùng 1 key luôn trả cùng 1 kết quả.
    Nhiệt độ 25–35°C suy ra từ hash SHA-256 của tên thành phố / tọa độ.
    Chưa có API thời tiết thật. THIẾT KẾ CỦA NHÓM."""
    h = int(hashlib.sha256(key.encode("utf-8")).hexdigest()[:8], 16)
    temp = 25 + (h % 11)  # 25–35
    humidity = 55 + (h % 36)  # 55–90
    wind = 2 + ((h >> 8) % 9)  # 2–10 m/s
    rain = (h >> 12) % 6  # 0–5 mm
    cloud = (h >> 16) % 101  # 0–100 %
    pressure = 1005 + ((h >> 20) % 16)  # 1005–1020 hPa
    aqi = 30 + ((h >> 24) % 121)  # 30–150
    base = datetime.now(timezone.utc).replace(hour=0, minute=0, second=0, microsecond=0)
    forecast = []
    for i in range(3):
        day_h = int(hashlib.sha256(f"{key}:{i}".encode("utf-8")).hexdigest()[:8], 16)
        day = base + timedelta(days=i + 1)
        forecast.append(
            {
                "date": day.date().isoformat(),
                "tempMin": 22 + (day_h % 5),
                "tempMax": 28 + (day_h % 8),
                "humidity": 55 + (day_h % 36),
                "rain": (day_h >> 8) % 6,
            }
        )
    return {
        "city": key,
        "temperature": temp,
        "feelsLike": temp + (1 if humidity > 75 else 0),
        "humidity": humidity,
        "windSpeed": wind,
        "rain": rain,
        "cloud": cloud,
        "pressure": pressure,
        "forecast": forecast,
        "alerts": [],
        "airQuality": {"aqi": aqi},
        "note": "MOCK — dữ liệu thời tiết xác định theo tên thành phố (chưa có API thời tiết thật)",
    }


@router_weather.get("")
def get_weather(
    city: str | None = Query(default=None),
    lat: float | None = Query(default=None),
    lon: float | None = Query(default=None),
    current_user: User = Depends(get_current_user),
):
    if city:
        key = city.strip()
    elif lat is not None and lon is not None:
        key = f"{lat},{lon}"
    else:
        raise HTTPException(status_code=422, detail="Cần city hoặc lat/lon")
    return ok(_weather_for(key))


# ---------------------------------------------------------------- search
router_search = APIRouter(prefix="/v1/api/search", tags=["search"])


def _search_rows(db: Session, table: str, q: str, name_keys: tuple[str, ...],
                 cap: int | None = None) -> list[dict]:
    """PHÒNG THỦ: tìm trong 1 bảng của cụm khác qua SQL thô; bảng chưa có
    hoặc cột chưa biết → trả [] cho nhóm đó. cap=None = trả mọi kết quả
    khớp (bảng đã load hết vào RAM qua _table_rows nên không tốn query)."""
    rows = _table_rows(db, table)
    needle = q.lower()
    out = []
    for r in rows:
        hay = " ".join(str(r.get(k) or "") for k in name_keys if r.get(k) is not None)
        if not hay:
            hay = " ".join(str(v) for v in r.values() if isinstance(v, str))
        if needle in hay.lower():
            out.append({"id": str(r.get("id")), "name": str(r.get("name") or r.get("title") or r.get("username") or "")})
    return out if cap is None else out[:cap]


@router_search.get("")
def search_all(
    q: str = Query(...),
    skip: int = Query(0, ge=0),
    limit: int = Query(10, ge=1, le=50),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Tìm kiếm tổng hợp. Gom từ các bảng nếu tồn tại trong metadata
    (places, posts, users, foods — kiểm tra từng bảng, bảng nào chưa có thì
    trả [] cho nhóm đó). THIẾT KẾ CỦA NHÓM.

    Phân trang (B6): skip/limit áp dụng cho TỪNG nhóm (mặc định limit=10
    như trước đây, tối đa 50). Gọi không kèm skip/limit vẫn trả đúng như
    cũ (tương thích ngược). `counts` = số item trả về trong trang này;
    `meta.totals` = tổng số khớp của từng nhóm (để client biết còn trang
    nữa hay không)."""
    places = _search_rows(db, "places", q, ("name", "title", "address", "city"))
    posts = _search_rows(db, "posts", q, ("title", "content", "caption"))
    foods = _search_rows(db, "foods", q, ("name", "title"))
    needle = q.lower()
    users_q = (
        db.query(User)
        .filter((User.username.ilike(f"%{q}%")) | (User.display_name.ilike(f"%{q}%")))
        .all()
    )
    users_all = [
        {"id": u.id, "name": u.display_name or u.username, "username": u.username}
        for u in users_q
    ]
    totals = {
        "places": len(places), "posts": len(posts),
        "users": len(users_all), "foods": len(foods),
    }
    places = places[skip:skip + limit]
    posts = posts[skip:skip + limit]
    foods = foods[skip:skip + limit]
    users = users_all[skip:skip + limit]
    counts = {"places": len(places), "posts": len(posts), "users": len(users), "foods": len(foods)}
    return ok(
        {"places": places, "posts": posts, "users": users, "foods": foods, "counts": counts},
        {"skip": skip, "limit": limit, "totals": totals},
    )


# ---------------------------------------------------------------- saved-places
router_saved_places = APIRouter(prefix="/v1/api/saved-places", tags=["saved-places"])


@router_saved_places.get("/overview")
def saved_overview(db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    """Tổng quan mục đã lưu (theo danh mục). THIẾT KẾ CỦA NHÓM."""
    items = db.query(SavedPlace).filter(SavedPlace.user_id == current_user.id).all()
    cats = {c.id: c.name for c in db.query(SavedCategory).filter(SavedCategory.user_id == current_user.id).all()}
    by_category: dict[str, dict] = {}
    for it in items:
        key = it.category_id or "uncategorized"
        entry = by_category.setdefault(key, {"categoryId": it.category_id, "categoryName": cats.get(key), "count": 0})
        entry["count"] += 1
    return ok({"total": len(items), "byCategory": list(by_category.values())})


@router_saved_places.get("/recent")
def saved_recent(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    q = db.query(SavedPlace).filter(SavedPlace.user_id == current_user.id)
    total = q.count()
    items = q.order_by(SavedPlace.created_at.desc()).offset(skip).limit(limit).all()
    return page(_dump_list(SavedPlaceOut, items), total, skip, limit)


@router_saved_places.post("/remove")
def saved_remove(
    payload: SavedPlaceRemove,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    item = (
        db.query(SavedPlace)
        .filter(SavedPlace.user_id == current_user.id, SavedPlace.place_id == payload.place_id)
        .first()
    )
    if item is None:
        raise HTTPException(status_code=404, detail="Địa điểm chưa được lưu")
    db.delete(item)
    db.commit()
    return ok({"ok": True})


@router_saved_places.post("")
def save_place(
    payload: SavedPlaceCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Lưu 1 địa điểm. Trùng (cùng user + placeId) → 409. THIẾT KẾ CỦA NHÓM."""
    existing = (
        db.query(SavedPlace)
        .filter(SavedPlace.user_id == current_user.id, SavedPlace.place_id == payload.place_id)
        .first()
    )
    if existing is not None:
        raise HTTPException(status_code=409, detail="Địa điểm đã được lưu trước đó")
    if payload.category_id:
        cat = (
            db.query(SavedCategory)
            .filter(SavedCategory.id == payload.category_id, SavedCategory.user_id == current_user.id)
            .first()
        )
        if cat is None:
            raise HTTPException(status_code=404, detail="Không tìm thấy danh mục đã lưu")
    item = SavedPlace(
        user_id=current_user.id,
        place_id=payload.place_id,
        category_id=payload.category_id,
        note=payload.note,
    )
    db.add(item)
    db.commit()
    db.refresh(item)
    return ok(_dump(SavedPlaceOut, item))


@router_saved_places.get("/places/{saved_id}")
def get_saved_place(
    saved_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    item = (
        db.query(SavedPlace)
        .filter(SavedPlace.id == saved_id, SavedPlace.user_id == current_user.id)
        .first()
    )
    if item is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy mục đã lưu")
    return ok(_dump(SavedPlaceOut, item))


# ---------------------------------------------------------------- saved-posts
router_saved_posts = APIRouter(prefix="/v1/api/saved-posts", tags=["saved-posts"])


@router_saved_posts.get("")
def list_saved_posts(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    q = db.query(SavedPost).filter(SavedPost.user_id == current_user.id)
    total = q.count()
    items = q.order_by(SavedPost.created_at.desc()).offset(skip).limit(limit).all()
    return page(_dump_list(SavedPostOut, items), total, skip, limit)


@router_saved_posts.post("")
def save_post(
    payload: SavedPostCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    existing = (
        db.query(SavedPost)
        .filter(SavedPost.user_id == current_user.id, SavedPost.post_id == payload.post_id)
        .first()
    )
    if existing is not None:
        raise HTTPException(status_code=409, detail="Bài đăng đã được lưu trước đó")
    item = SavedPost(user_id=current_user.id, post_id=payload.post_id)
    db.add(item)
    db.commit()
    db.refresh(item)
    return ok(_dump(SavedPostOut, item))


@router_saved_posts.delete("/{saved_id}")
def unsave_post(
    saved_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    item = (
        db.query(SavedPost)
        .filter(SavedPost.id == saved_id, SavedPost.user_id == current_user.id)
        .first()
    )
    if item is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy bài đăng đã lưu")
    db.delete(item)
    db.commit()
    return ok({"ok": True})


# ---------------------------------------------------------------- saved-categories
router_saved_categories = APIRouter(prefix="/v1/api/saved-categories", tags=["saved-categories"])


@router_saved_categories.get("")
def list_saved_categories(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    q = db.query(SavedCategory).filter(SavedCategory.user_id == current_user.id)
    total = q.count()
    items = q.order_by(SavedCategory.created_at.desc()).offset(skip).limit(limit).all()
    return page(_dump_list(SavedCategoryOut, items), total, skip, limit)


@router_saved_categories.post("")
def create_saved_category(
    payload: SavedCategoryCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    existing = (
        db.query(SavedCategory)
        .filter(SavedCategory.user_id == current_user.id, SavedCategory.name == payload.name)
        .first()
    )
    if existing is not None:
        raise HTTPException(status_code=409, detail="Danh mục đã tồn tại")
    item = SavedCategory(user_id=current_user.id, name=payload.name)
    db.add(item)
    db.commit()
    db.refresh(item)
    return ok(_dump(SavedCategoryOut, item))

# ---------------------------------------------------------------- events
router_events = APIRouter(prefix="/v1/api/events", tags=["events"])


@router_events.get("/mine")
def my_events(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Sự kiện của tôi (đã tạo / đã tham gia). THIẾT KẾ CỦA NHÓM."""
    skip, limit = pg
    attended_ids = [
        r[0]
        for r in db.query(EventAttendee.event_id)
        .filter(EventAttendee.user_id == current_user.id)
        .all()
    ]
    q = db.query(Event).filter(
        (Event.creator_id == current_user.id) | (Event.id.in_(attended_ids))
    )
    total = q.count()
    items = q.order_by(Event.start_time.asc()).offset(skip).limit(limit).all()
    return page(_event_out_list(db, items), total, skip, limit)


@router_events.get("")
def list_events(
    city: str | None = Query(default=None),
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    q = db.query(Event)
    if city:
        q = q.filter(Event.city.ilike(f"%{city}%"))
    total = q.count()
    items = q.order_by(Event.start_time.asc()).offset(skip).limit(limit).all()
    return page(_event_out_list(db, items), total, skip, limit)


@router_events.get("/{event_id}")
def get_event(
    event_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    event = db.get(Event, event_id)
    if event is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy sự kiện")
    attendees = (
        db.query(EventAttendee).filter(EventAttendee.event_id == event.id).all()
    )
    return ok(
        {
            # Đếm lại từ danh sách attendees vừa truy vấn (khỏi query thêm).
            "event": _event_out(db, event, {event.id: len(attendees)}),
            "attendees": _dump_list(EventAttendeeOut, attendees),
        }
    )


@router_events.post("")
def create_event(
    payload: EventCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if payload.end_time <= payload.start_time:
        raise HTTPException(status_code=422, detail="Giờ kết thúc phải sau giờ bắt đầu")
    event = Event(
        creator_id=current_user.id,
        title=payload.title,
        description=payload.description,
        city=payload.city,
        place_id=payload.place_id,
        start_time=payload.start_time,
        end_time=payload.end_time,
    )
    db.add(event)
    db.commit()
    db.refresh(event)
    return ok(_event_out(db, event))


@router_events.post("/{event_id}/attend")
def attend_event(
    event_id: str,
    payload: EventAttend,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """thiết kế API không liệt kê endpoint tham gia sự kiện; cần để
    user tham gia / bày tỏ quan tâm. Cần đối chiếu dữ liệu."""
    event = db.get(Event, event_id)
    if event is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy sự kiện")
    existing = (
        db.query(EventAttendee)
        .filter(EventAttendee.event_id == event.id, EventAttendee.user_id == current_user.id)
        .first()
    )
    if existing is not None:
        existing.status = payload.status
        db.commit()
        db.refresh(existing)
        return ok(_dump(EventAttendeeOut, existing))
    attendee = EventAttendee(event_id=event.id, user_id=current_user.id, status=payload.status)
    db.add(attendee)
    db.commit()
    db.refresh(attendee)
    return ok(_dump(EventAttendeeOut, attendee))


# ---------------------------------------------------------------- meetups
router_meetups = APIRouter(prefix="/v1/api/meetups", tags=["meetups"])


@router_meetups.get("/context")
def meetup_context(
    lat: float = Query(...),
    lon: float = Query(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Ngữ cảnh gặp gỡ: meetup gần vị trí + gợi ý giờ. MOCK khoảng cách
    bằng công thức haversine đơn giản trên dữ liệu đã có. THIẾT KẾ CỦA NHÓM."""
    items = db.query(Meetup).all()
    nearby = []
    for m in items:
        dist = _haversine_km(lat, lon, m.lat, m.lng)
        data = _dump(MeetupOut, m)
        data["distanceKm"] = round(dist, 2)
        nearby.append(data)
    nearby.sort(key=lambda d: d["distanceKm"])
    now = datetime.now(timezone.utc)
    suggested_hour = (now + timedelta(hours=1)).replace(minute=0, second=0, microsecond=0)
    return ok(
        {
            "nearby": nearby[:10],
            "suggestedTime": suggested_hour.isoformat(),
            "note": "MOCK — khoảng cách haversine trên dữ liệu đã có; giờ gợi ý = giờ tiếp theo",
        }
    )


@router_meetups.get("/mine")
def my_meetups(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    q = db.query(Meetup).filter(Meetup.creator_id == current_user.id)
    total = q.count()
    items = q.order_by(Meetup.time.asc()).offset(skip).limit(limit).all()
    return page(_dump_list(MeetupOut, items), total, skip, limit)


@router_meetups.get("")
def list_meetups(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    q = db.query(Meetup)
    total = q.count()
    items = q.order_by(Meetup.time.asc()).offset(skip).limit(limit).all()
    return page(_dump_list(MeetupOut, items), total, skip, limit)


@router_meetups.post("")
def create_meetup(
    payload: MeetupCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    meetup = Meetup(
        creator_id=current_user.id,
        title=payload.title,
        description=payload.description,
        lat=payload.lat,
        lng=payload.lng,
        time=payload.time,
    )
    db.add(meetup)
    db.commit()
    db.refresh(meetup)
    return ok(_dump(MeetupOut, meetup))


# ---------------------------------------------------------------- contributions
router_contributions = APIRouter(prefix="/v1/api/contributions", tags=["contributions"])


@router_contributions.get("/check")
def check_contribution(
    mapsUrl: str = Query(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Kiểm tra maps_url đã đóng góp chưa. THIẾT KẾ CỦA NHÓM."""
    existing = db.query(Contribution).filter(Contribution.maps_url == mapsUrl).first()
    if existing is None:
        return ok({"exists": False, "placeId": None})
    return ok({"exists": True, "placeId": existing.place_id})


@router_contributions.get("/me")
def my_contributions(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    q = db.query(Contribution).filter(Contribution.user_id == current_user.id)
    total = q.count()
    items = q.order_by(Contribution.created_at.desc()).offset(skip).limit(limit).all()
    return page(_dump_list(ContributionOut, items), total, skip, limit)


@router_contributions.get("/me/places")
def my_contributed_places(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Địa điểm tôi đã đóng góp (đóng góp đã gắn place_id). THIẾT KẾ CỦA NHÓM."""
    skip, limit = pg
    q = db.query(Contribution).filter(
        Contribution.user_id == current_user.id, Contribution.place_id.isnot(None)
    )
    total = q.count()
    items = q.order_by(Contribution.created_at.desc()).offset(skip).limit(limit).all()
    return page(_dump_list(ContributionOut, items), total, skip, limit)


@router_contributions.get("/places/{place_id}")
def contributions_for_place(
    place_id: str,
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    q = db.query(Contribution).filter(Contribution.place_id == place_id)
    total = q.count()
    items = q.order_by(Contribution.created_at.desc()).offset(skip).limit(limit).all()
    return page(_dump_list(ContributionOut, items), total, skip, limit)


@router_contributions.get("")
def list_contributions(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    q = db.query(Contribution)
    total = q.count()
    items = q.order_by(Contribution.created_at.desc()).offset(skip).limit(limit).all()
    return page(_dump_list(ContributionOut, items), total, skip, limit)


@router_contributions.post("")
def create_contribution(
    payload: ContributionCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    item = Contribution(
        user_id=current_user.id,
        maps_url=payload.maps_url,
        place_id=payload.place_id,
        status="pending",
    )
    db.add(item)
    db.commit()
    db.refresh(item)
    return ok(_dump(ContributionOut, item))


# ---------------------------------------------------------------- place-edit-suggestions
router_place_edits = APIRouter(
    prefix="/v1/api/place-edit-suggestions", tags=["place-edit-suggestions"]
)


@router_place_edits.get("/me")
def my_place_edits(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    q = db.query(PlaceEditSuggestion).filter(PlaceEditSuggestion.user_id == current_user.id)
    total = q.count()
    items = q.order_by(PlaceEditSuggestion.created_at.desc()).offset(skip).limit(limit).all()
    return page(_dump_list(PlaceEditSuggestionOut, items), total, skip, limit)


@router_place_edits.post("/")
def create_place_edit(
    payload: PlaceEditSuggestionCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    item = PlaceEditSuggestion(
        user_id=current_user.id,
        place_id=payload.place_id,
        field=payload.field,
        suggested_value=payload.suggested_value,
        status="pending",
    )
    db.add(item)
    db.commit()
    db.refresh(item)
    return ok(_dump(PlaceEditSuggestionOut, item))


# ---------------------------------------------------------------- social-location (MOCK)
router_social_location = APIRouter(prefix="/v1/api/social-location", tags=["social-location"])


@router_social_location.get("/jobs/me")
def my_social_jobs(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    skip, limit = pg
    q = db.query(SocialLocationJob).filter(SocialLocationJob.user_id == current_user.id)
    total = q.count()
    items = q.order_by(SocialLocationJob.created_at.desc()).offset(skip).limit(limit).all()
    out = []
    for item in items:
        data = _dump(SocialLocationJobOut, item)
        try:
            data["candidates"] = json.loads(item.candidates or "[]")
        except Exception:
            data["candidates"] = []
        out.append(data)
    return page(out, total, skip, limit)


@router_social_location.post("/jobs/")
def create_social_job(
    payload: SocialLocationJobCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """MOCK xử lý — chưa có AI trích địa điểm thật: job được tạo với status
    "done" ngay, candidates lấy từ bảng places nếu có, không có thì [].
    THIẾT KẾ CỦA NHÓM."""
    rows = _table_rows(db, "places")
    candidates = [
        {"placeId": str(r.get("id")), "name": str(r.get("name") or r.get("title") or "")}
        for r in rows[:5]
    ]
    job = SocialLocationJob(
        user_id=current_user.id,
        url=payload.url,
        status="done",
        candidates=json.dumps(candidates),
    )
    db.add(job)
    db.commit()
    db.refresh(job)
    data = _dump(SocialLocationJobOut, job)
    data["candidates"] = candidates
    data["note"] = "MOCK — chưa có AI trích địa điểm thật; candidates lấy từ bảng places nếu có"
    return ok(data)


# ---------------------------------------------------------------- reports
router_reports = APIRouter(prefix="/v1/api/reports", tags=["reports"])


@router_reports.post("")
def create_report(
    payload: ReportCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    report = Report(
        reporter_id=current_user.id,
        target_type=payload.target_type,
        target_id=payload.target_id,
        reason=payload.reason,
        status="pending",
    )
    db.add(report)
    db.commit()
    return ok({"ok": True})

# ---------------------------------------------------------------- public (KHÔNG cần đăng nhập — THIẾT KẾ CỦA NHÓM)
router_public = APIRouter(prefix="/v1/api/public", tags=["public"])

# MOCK: dữ liệu tỉnh mẫu (chưa có bảng geo thật). THIẾT KẾ CỦA NHÓM.
_SAMPLE_PROVINCES = [
    {"id": "hn", "name": "Hà Nội", "code": "01"},
    {"id": "hcm", "name": "TP. Hồ Chí Minh", "code": "79"},
    {"id": "dn", "name": "Đà Nẵng", "code": "48"},
    {"id": "hue", "name": "Huế", "code": "46"},
    {"id": "ha", "name": "Hội An", "code": "49"},
    {"id": "dl", "name": "Đà Lạt", "code": "68"},
    {"id": "nt", "name": "Nha Trang", "code": "56"},
    {"id": "hp", "name": "Hải Phòng", "code": "31"},
]

_SAMPLE_TRACKS = [
    {"id": "track-1", "title": "Hà Nội mùa thu", "artist": "Nhạc mẫu 1", "url": ""},
    {"id": "track-2", "title": "Sài Gòn đẹp lắm", "artist": "Nhạc mẫu 2", "url": ""},
    {"id": "track-3", "title": "Đà Nẵng tình người", "artist": "Nhạc mẫu 3", "url": ""},
]


@router_public.get("/configs")
def public_configs():
    """MOCK: cấu hình app từ server. THIẾT KẾ CỦA NHÓM."""
    return ok(
        {
            "minVersion": "1.0.0",
            "features": {"aiTrip": True, "marketplace": True, "quests": True},
            "announcement": None,
            "note": "MOCK — cấu hình mẫu (chưa có dữ liệu thật từ server)",
        }
    )


@router_public.get("/events")
def public_events(
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
):
    skip, limit = pg
    q = db.query(Event)
    total = q.count()
    items = q.order_by(Event.start_time.asc()).offset(skip).limit(limit).all()
    return page(_event_out_list(db, items), total, skip, limit)


@router_public.get("/events/{event_id}")
def public_event_detail(event_id: str, db: Session = Depends(get_db)):
    event = db.get(Event, event_id)
    if event is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy sự kiện")
    return ok(_event_out(db, event))


@router_public.get("/geo")
def public_geo():
    """MOCK: danh sách tỉnh mẫu. THIẾT KẾ CỦA NHÓM."""
    return ok(
        {
            "provinces": [dict(p) for p in _SAMPLE_PROVINCES],
            "note": "MOCK — dữ liệu tỉnh mẫu (chưa có bảng geo thật)",
        }
    )


@router_public.get("/geo/wards/at")
def public_ward_at(lat: float = Query(...), lon: float = Query(...)):
    """MOCK: xã/phường tại 1 tọa độ. THIẾT KẾ CỦA NHÓM."""
    return ok(
        {
            "name": "Phường Hàng Trống",
            "district": "Quận Hoàn Kiếm",
            "province": "Hà Nội",
            "lat": lat,
            "lon": lon,
            "note": "MOCK — ward mẫu Hà Nội (chưa có dữ liệu geo thật)",
        }
    )


@router_public.get("/geo/provinces/{province_id}")
def public_province(province_id: str):
    for p in _SAMPLE_PROVINCES:
        if p["id"] == province_id:
            return ok(dict(p))
    raise HTTPException(status_code=404, detail="Không tìm thấy tỉnh")


@router_public.get("/hotels")
def public_hotels(pg: tuple[int, int] = Depends(pagination), db: Session = Depends(get_db)):
    """PHÒNG THỦ: đọc bảng hotels của cụm E; không có bảng thì trả [] kèm
    meta note. THIẾT KẾ CỦA NHÓM."""
    skip, limit = pg
    rows = _table_rows(db, "hotels")
    items = [_public_row(r) for r in rows[skip : skip + limit]]
    return ok(
        items,
        {"total": len(rows), "skip": skip, "limit": limit,
         "note": None if rows else _empty_table_note("hotels", "khách sạn")},
    )


@router_public.get("/hotels/{hotel_id}")
def public_hotel_detail(hotel_id: str, db: Session = Depends(get_db)):
    row = _table_row_by_id(db, "hotels", hotel_id)
    if row is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy khách sạn")
    return ok(_public_row(row))


@router_public.get("/marketplace-activities")
def public_activities(pg: tuple[int, int] = Depends(pagination), db: Session = Depends(get_db)):
    """PHÒNG THỦ: đọc bảng activities của cụm E; không có bảng thì trả []
    kèm meta note. THIẾT KẾ CỦA NHÓM.

    Mỗi item giữ nguyên key snake_case cũ (price_minor, ...) và thêm key
    camelCase (priceMinor, ...) để Flutter đọc đúng giá — trước đây chỉ
    có price_minor nên app hiện 0đ (báo cáo §6.2-9)."""
    skip, limit = pg
    rows = _table_rows(db, "activities")
    items = [_public_row(r) for r in rows[skip : skip + limit]]
    return ok(
        items,
        {"total": len(rows), "skip": skip, "limit": limit,
         "note": None if rows else _empty_table_note("activities", "hoạt động")},
    )


@router_public.get("/marketplace-activities/packages/{package_id}")
def public_activity_package(package_id: str, db: Session = Depends(get_db)):
    """PHÒNG THỦ: package mẫu suy ra từ activity; không có bảng activities
    thì 404 kèm note. THIẾT KẾ CỦA NHÓM."""
    rows = _table_rows(db, "activities")
    if not rows:
        detail = (
            "Không tìm thấy gói — bảng activities chưa tồn tại (cụm E chưa viết model)"
            if "activities" not in Base.metadata.tables
            else "Không tìm thấy gói — chưa có hoạt động nào"
        )
        raise HTTPException(status_code=404, detail=detail)
    row = _table_row_by_id(db, "activities", package_id)
    if row is None:
        # package_id có thể là id của activity → trả gói mẫu của activity đó
        row = rows[0] if rows else None
        if row is None:
            raise HTTPException(status_code=404, detail="Không tìm thấy gói")
    price = row.get("price_minor") or row.get("priceMinor") or 0
    return ok(
        {
            "id": package_id,
            "activityId": str(row.get("id")),
            "name": str(row.get("name") or row.get("title") or "Gói tiêu chuẩn"),
            "priceMinor": int(price) if isinstance(price, (int, float)) else 0,
            "note": "MOCK — gói mẫu suy ra từ activity (shape package thật chưa biết)",
        }
    )


@router_public.get("/marketplace-activities/{activity_id}")
def public_activity_detail(activity_id: str, db: Session = Depends(get_db)):
    row = _table_row_by_id(db, "activities", activity_id)
    if row is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy hoạt động")
    return ok(_public_row(row))


@router_public.get("/music-tracks")
def public_music_tracks():
    """MOCK: 3 track mẫu (chưa có dữ liệu nhạc thật). THIẾT KẾ CỦA NHÓM."""
    return ok(
        {
            "tracks": [dict(t) for t in _SAMPLE_TRACKS],
            "note": "MOCK — danh sách nhạc mẫu",
        }
    )


@router_public.get("/trips/search")
def public_trips_search(
    q: str = Query(...),
    skip: int = Query(0, ge=0),
    limit: int = Query(10, ge=1, le=50),
    db: Session = Depends(get_db),
):
    """PHÒNG THỦ: tìm trip công khai trong bảng trips của cụm B; không có
    bảng thì trả [] kèm meta note. THIẾT KẾ CỦA NHÓM.

    Phân trang (Đợt 3): skip/limit theo đúng mẫu GET /search (mặc định
    limit=10 như trước đây, tối đa 50, vượt → 422). `meta.total` = tổng
    số trip khớp (trước khi cắt trang); gọi không kèm skip/limit vẫn
    trả đúng như cũ (tương thích ngược)."""
    rows = _table_rows(db, "trips")
    needle = q.lower()
    out = []
    for r in rows:
        if _is_public_trip(r):
            hay = " ".join(str(v) for v in r.values() if isinstance(v, str))
            if needle in hay.lower():
                out.append(r)
    total = len(out)
    return ok(
        out[skip:skip + limit],
        {"total": total, "skip": skip, "limit": limit,
         "note": None if rows else "Bảng trips chưa tồn tại (cụm B chưa viết model) — trả danh sách rỗng"},
    )


def _is_public_trip(row: dict) -> bool:
    """Trip công khai khi cột visibility == "public" (model Trip của cụm B
    dùng cột visibility, không có cột is_public). Các cột is_public/isPublic/
    public/is_published được giữ làm fallback. Không có cột nào → coi là
    công khai (không đủ dữ liệu để kết luận ngược lại)."""
    if "visibility" in row:
        return str(row["visibility"]).lower() == "public"
    for key in ("is_public", "isPublic", "public", "is_published"):
        if key in row:
            return bool(row[key])
    return True


@router_public.get("/trips/{trip_id}")
def public_trip_detail(trip_id: str, db: Session = Depends(get_db)):
    """PHÒNG THỦ: không có bảng trips → 404; có bảng nhưng trip không
    public → 403. THIẾT KẾ CỦA NHÓM. Trả CHI TIẾT ĐẦY ĐỦ (destinations + members
    + stats + coverImage, cùng shape với GET /trips/{id}) để màn chi
    tiết trip công khai hiển thị dữ liệu thật thay vì hardcode; khi cụm
    trips chưa nạp được thì rơi về dòng thô như trước."""
    row = _table_row_by_id(db, "trips", trip_id)
    if row is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy trip")
    if not _is_public_trip(row):
        raise HTTPException(status_code=403, detail="Trip này không công khai")
    try:
        from app.routers.trips_places import _trip_detail
        from app.trips_places_models import Trip

        trip = db.get(Trip, trip_id)
        if trip is not None:
            return ok(_trip_detail(db, trip))
    except Exception:
        db.rollback()
    return ok(row)


@router_public.get("/users/{user_id}")
def public_user_profile(user_id: str, db: Session = Depends(get_db)):
    """Hồ sơ công khai (đọc bảng users của skeleton — luôn có). THIẾT KẾ CỦA NHÓM."""
    user = db.get(User, user_id)
    if user is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy người dùng")
    return ok(
        {
            "id": user.id,
            "username": user.username,
            "displayName": user.display_name,
            "avatarUrl": user.avatar_url,
            "bio": user.bio or "",
        }
    )


# ---------------------------------------------------------------- websocket
router_ws = APIRouter(prefix="/v1/api/ws", tags=["ws"])

# Quản lý kết nối trong bộ nhớ (dict đơn giản): user_id -> WebSocket.
active_connections: dict[str, WebSocket] = {}


@router_ws.websocket("")
async def websocket_endpoint(
    websocket: WebSocket,
    token: str | None = Query(default=None),
    db: Session = Depends(get_db),
):
    """THIẾT KẾ CỦA NHÓM: token lấy từ query param (?token=) — cách truyền token lúc
    bắt tay chưa biết, cần đối chiếu dữ liệu. Token sai / thiếu → đóng kết
    nối code 4401. Chỉ echo + ping/pong tối thiểu; realtime đầy đủ
    (broadcast theo trip room, TripRealtimeEvent...) chưa implement."""
    if not token:
        await websocket.close(code=4401)
        return
    try:
        payload = decode_token(token)
    except Exception:
        await websocket.close(code=4401)
        return
    if payload.get("type") != "access":
        await websocket.close(code=4401)
        return
    user_id = payload.get("sub")
    user = db.get(User, user_id) if user_id else None
    if user is None:
        await websocket.close(code=4401)
        return
    await websocket.accept()
    active_connections[user_id] = websocket
    try:
        while True:
            msg = await websocket.receive_json()
            mtype = msg.get("type") if isinstance(msg, dict) else None
            if mtype == "ping":
                await websocket.send_json({"type": "pong"})
            else:
                await websocket.send_json({"type": "echo", "data": msg})
    except WebSocketDisconnect:
        pass
    finally:
        active_connections.pop(user_id, None)


# ---------------------------------------------------------------- export
routers = [
    router_notifications,
    router_devices,
    router_files,
    router_goong,
    router_weather,
    router_search,
    router_saved_places,
    router_saved_posts,
    router_saved_categories,
    router_events,
    router_meetups,
    router_contributions,
    router_place_edits,
    router_social_location,
    router_reports,
    router_public,
    router_ws,
]
