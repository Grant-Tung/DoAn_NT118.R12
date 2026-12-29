"""Router cụm E: thương mại + AI (marketplace, AI trip, assistant,
quests, book, partner).

Mọi endpoint, method và shape đều là THIẾT KẾ CỦA NHÓM theo thiết kế API
docs/API_CONTRACT.md mục 2.15–2.25, 2.32, 2.37, 2.38 — chưa kiểm
chứng bằng dữ liệu thật.

Lệch khỏi thiết kế API (ghi rõ):
- POST /v1/api/marketplace-chat/conversations/{id}/messages là Bổ sung
  (thiết kế API chỉ có GET) — cần để chat 2 chiều, nếu không partner và
  khách không thể nhắn cho nhau.
- GET /v1/api/ai-trip-generations/active: không có job đang chạy thì
  trả ok({"job": None}) thay vì 404 (đơn giản cho client).
- AI trip + Assistant đều là MOCK xác định, KHÔNG gọi AI thật, KHÔNG
  gọi API ngoài (Goong/OpenAI...). POST /ai-trip-generations KHÔNG tạo
  Trip — client tự lưu lịch trình qua POST /trips của cụm B.
- POST/PATCH /quest-builder/quests với status "published" sẽ đồng bộ
  tạo/cập nhật 1 Quest công khai cùng id (để quest xuất hiện ở
  GET /quests) — thiết kế của nhóm, chưa biết luồng thật.
- GET /partner/places và GET /partner/reviews trả danh sách rỗng khi
  chạy độc lập cụm E: bảng places thuộc cụm B, model review thuộc cụm
  khác — chưa có dữ liệu để đọc.
- GET /marketplace-chat/conversations/unread-count luôn trả 0: chưa có
  model đánh dấu đã đọc (THIẾT KẾ CỦA NHÓM).
- GET /book: thống kê chỉ tính được khi bảng trips/checkins (cụm B/C)
  tồn tại; chạy độc lập thì stats rỗng.
"""
import json
import os
from datetime import datetime, timezone
from io import BytesIO

from fastapi import APIRouter, Depends, File, HTTPException, Query, UploadFile
from fastapi.responses import StreamingResponse
from sqlalchemy import inspect, text
from sqlalchemy.orm import Session

from app.commerce_ai_models import (
    Activity,
    ActivityOrder,
    AiTripJob,
    AssistantThread,
    AssistantTurn,
    CartItem,
    ChatConversation,
    ChatMessage,
    Hotel,
    HotelBooking,
    PartnerOnboardingDraft,
    PartnerProfile,
    Quest,
    QuestDraft,
    QuestRun,
    TravelBook,
    TravelBookPage,
    dumps_json,
    loads_json,
)
from app.config import settings
from app.database import get_db
from app.deps import get_current_user, pagination
from app.envelope import ok, page
from app.schemas_commerce_ai import (
    ActivityCreate,
    ActivityOrderCreate,
    AiTripEligibilityOut,
    AiTripGenerateRequest,
    AiTripJobOut,
    AssistantConversationCreate,
    AssistantMessageCreate,
    AssistantProfileOut,
    AssistantProposalOut,
    AssistantThreadOut,
    AssistantTurnOut,
    CartItemCreate,
    CartOut,
    ChatConversationOut,
    ChatMessageCreate,
    ChatMessageOut,
    HotelBookingCreate,
    HotelCreate,
    HotelOut,
    PartnerOnboardingCreate,
    PartnerOnboardingDraftCreate,
    PartnerProfileOut,
    QuestCheckpointAnswer,
    QuestDraftCreate,
    QuestDraftOut,
    QuestDraftUpdate,
    QuestOut,
    QuestRunCreate,
    QuestRunOut,
    RedeemRequest,
    TravelBookDocxExportRequest,
    TravelBookOut,
    TravelBookPageCreate,
    TravelBookPageOut,
    ActivityOrderOut,
    ActivityOut,
    CartItemOut,
    HotelBookingOut,
)
from app.services_stars import award_stars, deduct_ai_credits, get_ai_credit_balance
from app.user_model import User, new_uuid

# ------------------------------------------------------------------ helpers
SAMPLE_PLACES = [  # MOCK: 3 địa điểm mẫu Hà Nội (dùng khi bảng places chưa có).
    {"name": "Hồ Hoàn Kiếm", "city": "Hà Nội"},
    {"name": "Nhà Thờ Lớn Hà Nội", "city": "Hà Nội"},
    {"name": "Lăng Chủ tịch Hồ Chí Minh", "city": "Hà Nội"},
]

ASSISTANT_GENERIC_TEXT = (
    "Mình là Grunt, trợ lý du lịch của TravelPlanner. Mình có thể gợi ý "
    "địa điểm, quán ăn và lịch trình cho chuyến đi của bạn. Bạn muốn đi đâu?"
)


def _table_exists(db: Session, name: str) -> bool:
    """Kiểm tra bảng có tồn tại không — dùng chính connection của session
    (KHÔNG dùng inspect(db.bind): inspect checkout connection riêng, làm
    hỏng transaction đang có flush chưa commit — đã gặp StaleDataError)."""
    try:
        row = db.execute(
            text("SELECT 1 FROM sqlite_master WHERE type='table' AND name=:n"),
            {"n": name}).first()
        return row is not None
    except Exception:
        try:
            return name in inspect(db.bind).get_table_names()
        except Exception:
            return False


def _table_columns(db: Session, name: str) -> set:
    try:
        rows = db.execute(text(f"PRAGMA table_info({name})")).mappings().all()
        return {r["name"] for r in rows}
    except Exception:
        try:
            return {c["name"] for c in inspect(db.bind).get_columns(name)}
        except Exception:
            return set()


def _place_names(db: Session) -> list[dict]:
    """Tên địa điểm thật từ bảng places (cụm B) nếu có; không có -> []."""
    if not _table_exists(db, "places"):
        return []
    cols = _table_columns(db, "places")
    if "name" not in cols:
        return []
    try:
        rows = db.execute(text("SELECT id, name FROM places LIMIT 100")).mappings().all()
        return [{"id": r["id"], "name": r["name"]} for r in rows]
    except Exception:
        return []


def _mock_itinerary(db: Session, destinations: list[str]) -> dict:
    """MOCK xác định: lịch trình 3 ngày từ dữ liệu mẫu trong code.

    Dùng tên địa điểm thật từ bảng places nếu có, không có thì dùng
    3 địa điểm mẫu Hà Nội. KHÔNG gọi AI thật, KHÔNG gọi API ngoài.
    """
    dests = destinations or ["Hà Nội"]
    real = _place_names(db)
    pool = [{"name": p["name"]} for p in real] if real else SAMPLE_PLACES
    days = []
    for day in range(1, 4):
        stops = []
        for i in range(3):
            place = pool[(day * 3 + i) % len(pool)] if pool else SAMPLE_PLACES[i]
            stops.append({"name": place["name"], "order": i + 1})
        days.append({
            "day": day,
            "title": f"Ngày {day} — {dests[(day - 1) % len(dests)]}",
            "stops": stops,
        })
    return {
        "mock": True,
        "note": "MOCK — lịch trình mẫu, chưa phải AI thật.",
        "destinations": dests,
        "days": days,
    }


def _assistant_reply(db: Session, text_in: str) -> tuple[str, dict | None]:
    """MOCK — quy tắc trả lời của Grunt (chưa có AI thật).

    Nếu text chứa tên địa điểm có trong bảng places thì trả proposal
    card với các place đó; nếu không thì trả câu trả lời chung + 1
    proposal lịch trình mẫu.
    """
    lowered = (text_in or "").lower()
    matches = [p for p in _place_names(db) if p["name"].lower() in lowered]
    if matches:
        proposal = {
            "type": "place",
            "title": "Địa điểm gợi ý",
            "places": matches,
        }
        names = ", ".join(p["name"] for p in matches)
        return f"Mình tìm thấy {len(matches)} địa điểm phù hợp: {names}.", proposal
    proposal = {
        "type": "itinerary",
        "title": "Lịch trình mẫu 3 ngày Hà Nội",
        "days": 3,
        "stops": [p["name"] for p in SAMPLE_PLACES],
    }
    return ASSISTANT_GENERIC_TEXT, proposal


def _add_turn(db: Session, thread_id: str, role: str, text: str,
              proposal: dict | None = None) -> AssistantTurn:
    turn = AssistantTurn(
        thread_id=thread_id, role=role, text=text,
        proposal=dumps_json(proposal) if proposal is not None else None,
    )
    db.add(turn)
    db.flush()
    return turn


def _turn_out(t: AssistantTurn) -> dict:
    return AssistantTurnOut(
        id=t.id, thread_id=t.thread_id, role=t.role, text=t.text,
        proposal=loads_json(t.proposal, None),
        created_at=t.created_at,
    ).model_dump(by_alias=True)


def _thread_out(db: Session, t: AssistantThread) -> dict:
    turns = (
        db.query(AssistantTurn)
        .filter(AssistantTurn.thread_id == t.id)
        .order_by(AssistantTurn.created_at)
        .all()
    )
    return AssistantThreadOut(
        id=t.id, user_id=t.user_id, title=t.title,
        turns=[AssistantTurnOut(**_turn_out(x)) for x in turns],
        created_at=t.created_at, updated_at=t.updated_at,
    ).model_dump(by_alias=True)


def _job_out(j: AiTripJob) -> dict:
    return AiTripJobOut(
        id=j.id, user_id=j.user_id, status=j.status,
        request=loads_json(j.request, {}),
        result=loads_json(j.result, None),
        created_at=j.created_at,
    ).model_dump(by_alias=True)


def _activity_out(a: Activity) -> dict:
    return ActivityOut(
        id=a.id, partner_id=a.partner_id, title=a.title,
        description=a.description or "", city=a.city or "",
        place_id=a.place_id, price_minor=a.price_minor,
        currency=a.currency or "VND", rating=a.rating or 0.0,
        review_count=a.review_count or 0,
        images=loads_json(a.images, []), category=a.category or "",
        duration_minutes=a.duration_minutes,
    ).model_dump(by_alias=True)


def _order_out(db: Session, o: ActivityOrder) -> dict:
    act = db.get(Activity, o.activity_id)
    return ActivityOrderOut(
        id=o.id, user_id=o.user_id, activity_id=o.activity_id,
        activity_title=act.title if act else None,
        date=o.date, quantity=o.quantity, total_minor=o.total_minor,
        status=o.status, created_at=o.created_at,
    ).model_dump(by_alias=True)


def _hotel_out(h: Hotel) -> dict:
    return HotelOut(
        id=h.id, partner_id=h.partner_id, name=h.name, city=h.city or "",
        address=h.address or "", price_minor=h.price_minor,
        rating=h.rating or 0.0, review_count=h.review_count or 0,
        images=loads_json(h.images, []),
    ).model_dump(by_alias=True)


def _booking_out(db: Session, b: HotelBooking) -> dict:
    hotel = db.get(Hotel, b.hotel_id)
    return HotelBookingOut(
        id=b.id, user_id=b.user_id, hotel_id=b.hotel_id,
        hotel_name=hotel.name if hotel else None,
        check_in=b.check_in, check_out=b.check_out, rooms=b.rooms,
        guests=b.guests, total_minor=b.total_minor, status=b.status,
        created_at=b.created_at,
    ).model_dump(by_alias=True)


def _cart_item_out(db: Session, item: CartItem) -> dict:
    title, price = None, None
    if item.item_type == "activity":
        obj = db.get(Activity, item.item_id)
        if obj:
            title, price = obj.title, obj.price_minor
    elif item.item_type == "hotel":
        obj = db.get(Hotel, item.item_id)
        if obj:
            title, price = obj.name, obj.price_minor
    return CartItemOut(
        id=item.id, user_id=item.user_id, item_id=item.item_id,
        item_type=item.item_type, quantity=item.quantity,
        title=title, price_minor=price,
    ).model_dump(by_alias=True)


def _quest_out(q: Quest) -> dict:
    return QuestOut(
        id=q.id, title=q.title, description=q.description or "",
        city=q.city or "", difficulty=q.difficulty or "easy",
        checkpoints=loads_json(q.checkpoints, []),
        reward_stars=q.reward_stars or 0, is_public=bool(q.is_public),
    ).model_dump(by_alias=True)


def _draft_out(d: QuestDraft) -> dict:
    return QuestDraftOut(
        id=d.id, owner_id=d.owner_id, title=d.title or "",
        data=loads_json(d.data, {}), status=d.status,
        created_at=d.created_at, updated_at=d.updated_at,
    ).model_dump(by_alias=True)


def _run_out(r: QuestRun) -> dict:
    return QuestRunOut(
        id=r.id, user_id=r.user_id, quest_id=r.quest_id,
        state=loads_json(r.state, {"visited": [], "answers": {}}),
        current_checkpoint=r.current_checkpoint, status=r.status,
        started_at=r.started_at, finished_at=r.finished_at,
    ).model_dump(by_alias=True)


def _book_stats(db: Session, user_id: str) -> dict:
    """Tính stats từ bảng trips/checkins (cụm B/C) nếu tồn tại.

    Phòng thủ: bảng chưa có hoặc cột khác tên -> trả stats rỗng.
    """
    stats = {"days": 0, "places": 0, "cities": 0, "totalSpent": 0}
    try:
        if _table_exists(db, "trips") and "user_id" in _table_columns(db, "trips"):
            stats["days"] = int(db.execute(
                text("SELECT COUNT(*) FROM trips WHERE user_id = :uid"),
                {"uid": user_id}).scalar() or 0)
        if _table_exists(db, "checkins") and "user_id" in _table_columns(db, "checkins"):
            stats["places"] = int(db.execute(
                text("SELECT COUNT(*) FROM checkins WHERE user_id = :uid"),
                {"uid": user_id}).scalar() or 0)
    except Exception:
        pass
    return stats


def _get_or_create_book(db: Session, user_id: str) -> TravelBook:
    book = db.query(TravelBook).filter(TravelBook.user_id == user_id).first()
    if book is None:
        book = TravelBook(user_id=user_id, stats=dumps_json(_book_stats(db, user_id)))
        db.add(book)
        db.commit()
        db.refresh(book)
    return book


def _require_approved_partner(db: Session, user: User) -> PartnerProfile:
    """Chỉ partner đã approved mới được đăng hoạt động / upload media."""
    profile = db.query(PartnerProfile).filter(
        PartnerProfile.user_id == user.id).first()
    if profile is None or profile.status != "approved":
        raise HTTPException(
            status_code=403, detail="Tài khoản chưa phải đối tác đã duyệt")
    return profile


def _save_partner_media(file: UploadFile, kind: str) -> str:
    """Lưu file upload vào uploads/partner/ (tên file ngẫu nhiên)."""
    ext = os.path.splitext(file.filename or "")[1].lower()
    if ext not in (".jpg", ".jpeg", ".png", ".webp", ".mp4", ".mov"):
        raise HTTPException(status_code=400, detail="Định dạng file không hỗ trợ")
    subdir = os.path.join(settings.UPLOAD_DIR, "partner")
    os.makedirs(subdir, exist_ok=True)
    name = f"{kind}-{new_uuid()}{ext}"
    path = os.path.join(subdir, name)
    content = file.file.read()
    if len(content) > settings.MAX_UPLOAD_MB * 1024 * 1024:
        raise HTTPException(status_code=400, detail="File quá lớn")
    with open(path, "wb") as f:
        f.write(content)
    return f"/uploads/partner/{name}"


def _publish_draft(db: Session, draft: QuestDraft) -> None:
    """THIẾT KẾ CỦA NHÓM: draft đã published -> đồng bộ thành Quest công khai cùng id."""
    data = loads_json(draft.data, {})
    quest = db.get(Quest, draft.id)
    fields = {
        "title": data.get("title") or draft.title or "",
        "description": data.get("description", ""),
        "city": data.get("city", ""),
        "difficulty": data.get("difficulty", "easy"),
        "checkpoints": dumps_json(data.get("checkpoints", [])),
        "reward_stars": int(data.get("rewardStars", data.get("reward_stars", 0)) or 0),
        "is_public": True,
    }
    if quest is None:
        quest = Quest(id=draft.id, **fields)
        db.add(quest)
    else:
        for k, v in fields.items():
            setattr(quest, k, v)
    db.flush()


# ------------------------------------------------------------------ AI trips
router_ai_trips = APIRouter(prefix="/v1/api/ai-trips", tags=["ai-trips"])


@router_ai_trips.get("/eligibility")
def ai_trip_eligibility(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """GET /ai-trips/eligibility — THIẾT KẾ CỦA NHÓM, MẶC ĐỊNH DEMO: điều kiện thật
    (credits? PRO?) chưa biết; tạm: đủ credits hoặc là PRO thì đủ."""
    cost = settings.AI_TRIP_CREDIT_COST
    balance = get_ai_credit_balance(db, current_user.id)
    eligible = bool(current_user.is_pro) or balance >= cost
    return ok(AiTripEligibilityOut(
        eligible=eligible,
        reason=None if eligible else "Không đủ AI credits để tạo lịch trình",
        credits_needed=cost,
    ).model_dump(by_alias=True))


router_ai_generations = APIRouter(
    prefix="/v1/api/ai-trip-generations", tags=["ai-trip-generations"])


@router_ai_generations.post("")
def create_ai_trip_generation(
    body: AiTripGenerateRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """POST /ai-trip-generations — THIẾT KẾ CỦA NHÓM. Kiểm tra eligibility rồi trừ
    credits (settings.AI_TRIP_CREDIT_COST); không đủ -> 402. Tạo job rồi
    chạy MOCK generator ngay (xác định, không gọi AI thật), lưu result,
    status "done". KHÔNG tạo Trip — client tự lưu qua POST /trips (cụm B).
    """
    cost = settings.AI_TRIP_CREDIT_COST
    if not current_user.is_pro:
        if not deduct_ai_credits(db, current_user.id, cost, "ai_trip"):
            raise HTTPException(
                status_code=402, detail="Không đủ AI credits để tạo lịch trình")
    job = AiTripJob(
        user_id=current_user.id, status="running",
        request=dumps_json(body.model_dump(mode="json")),
    )
    db.add(job)
    db.flush()
    result = _mock_itinerary(db, body.destinations)
    job.result = dumps_json(result)
    job.status = "done"
    db.commit()
    db.refresh(job)
    return ok(_job_out(job))


@router_ai_generations.get("/active")
def get_active_ai_trip_generation(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """GET /ai-trip-generations/active — job đang chạy của tôi.

    Không có job đang chạy -> trả ok({"job": None}) (ghi rõ: chọn cách
    này cho đơn giản thay vì 404, theo yêu cầu task).
    """
    job = (
        db.query(AiTripJob)
        .filter(AiTripJob.user_id == current_user.id,
                AiTripJob.status == "running")
        .order_by(AiTripJob.created_at.desc())
        .first()
    )
    return ok({"job": _job_out(job) if job else None})


@router_ai_generations.get("/stream")
def stream_ai_trip_generation(
    jobId: str = Query(...),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """GET /ai-trip-generations/stream — SSE (THIẾT KẾ CỦA NHÓM). Stream các event
    tiến trình theo từng ngày từ result của job (query jobId): mỗi event
    {day, title, stops[]}, event cuối {done: true, itinerary}. KHÔNG tạo
    Trip — client tự lưu qua POST /trips (cụm B)."""
    job = db.get(AiTripJob, jobId)
    if job is None or job.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Không tìm thấy job AI trip")
    result = loads_json(job.result, None)
    if not result:
        raise HTTPException(status_code=404, detail="Job chưa có kết quả")

    def _events():
        days = result.get("days", [])
        for day in days:
            payload = {"day": day.get("day"), "title": day.get("title"),
                       "stops": day.get("stops", [])}
            yield f"data: {json.dumps(payload, ensure_ascii=False)}\n\n"
        yield (
            "data: "
            + json.dumps({"done": True, "itinerary": result},
                         ensure_ascii=False)
            + "\n\n"
        )

    return StreamingResponse(_events(), media_type="text/event-stream")


# ------------------------------------------------------------------ Assistant (MOCK)
router_assistant = APIRouter(prefix="/v1/api/assistant", tags=["assistant"])


@router_assistant.get("/conversations")
def list_assistant_conversations(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    pg: tuple = Depends(pagination),
):
    """GET /assistant/conversations — THIẾT KẾ CỦA NHÓM, MOCK (chưa có AI thật).

    Bổ sung (báo cáo §6.2-11): user chưa có thread nào thì tự tạo 1
    thread Grunt mặc định (title "Grunt" + 1 lượt chào của Grunt)
    để màn Trò chuyện không trống. Cùng pattern với
    GET /assistant/conversation (tự tạo khi chưa có) và chỉ tạo khi
    danh sách đang rỗng nên idempotent; DB đã seed trước đó cũng được
    sửa ngay ở lần GET đầu, không cần seed lại."""
    skip, limit = pg
    q = db.query(AssistantThread).filter(
        AssistantThread.user_id == current_user.id)
    total = q.count()
    if total == 0:
        thread = AssistantThread(user_id=current_user.id, title="Grunt")
        db.add(thread)
        db.flush()
        _add_turn(db, thread.id, "assistant", ASSISTANT_GENERIC_TEXT)
        db.commit()
        db.refresh(thread)
        total = 1
        items = [thread]
    else:
        items = (q.order_by(AssistantThread.updated_at.desc())
                 .offset(skip).limit(limit).all())
    return page([_thread_out(db, t) for t in items], total, skip, limit)


@router_assistant.post("/conversations")
def create_assistant_conversation(
    body: AssistantConversationCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """POST /assistant/conversations — THIẾT KẾ CỦA NHÓM, MOCK: tạo thread + turn
    đầu (user + trả lời MOCK của Grunt)."""
    thread = AssistantThread(
        user_id=current_user.id,
        title=(body.message or "Hội thoại mới")[:50],
    )
    db.add(thread)
    db.flush()
    if body.message:
        _add_turn(db, thread.id, "user", body.message)
        reply, proposal = _assistant_reply(db, body.message)
        _add_turn(db, thread.id, "assistant", reply, proposal)
    db.commit()
    db.refresh(thread)
    return ok(_thread_out(db, thread))


@router_assistant.get("/conversations/{thread_id}")
def get_assistant_conversation(
    thread_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """GET /assistant/conversations/{id} — THIẾT KẾ CỦA NHÓM, MOCK."""
    thread = db.get(AssistantThread, thread_id)
    if thread is None or thread.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Không tìm thấy hội thoại")
    return ok(_thread_out(db, thread))


@router_assistant.post("/conversations/{thread_id}/messages")
def send_assistant_message(
    thread_id: str,
    body: AssistantMessageCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """POST /assistant/conversations/{id}/messages — THIẾT KẾ CỦA NHÓM, MOCK:
    lưu turn user + turn assistant (trả lời theo quy tắc MOCK)."""
    thread = db.get(AssistantThread, thread_id)
    if thread is None or thread.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Không tìm thấy hội thoại")
    user_turn = _add_turn(db, thread.id, "user", body.text)
    reply, proposal = _assistant_reply(db, body.text)
    assistant_turn = _add_turn(db, thread.id, "assistant", reply, proposal)
    thread.updated_at = datetime.now(timezone.utc)
    db.commit()
    return ok(_turn_out(assistant_turn))


@router_assistant.get("/conversation")
def get_current_assistant_conversation(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """GET /assistant/conversation — THIẾT KẾ CỦA NHÓM, MOCK: thread mới nhất của
    tôi; chưa có thì tạo mới."""
    thread = (
        db.query(AssistantThread)
        .filter(AssistantThread.user_id == current_user.id)
        .order_by(AssistantThread.updated_at.desc())
        .first()
    )
    if thread is None:
        thread = AssistantThread(user_id=current_user.id, title="Hội thoại mới")
        db.add(thread)
        db.commit()
        db.refresh(thread)
    return ok(_thread_out(db, thread))


@router_assistant.get("/profile")
def get_assistant_profile(
    current_user: User = Depends(get_current_user),
):
    """GET /assistant/profile — MOCK: hồ sơ trợ lý Grunt (chưa có dữ
    liệu thật)."""
    return ok(AssistantProfileOut().model_dump(by_alias=True))


@router_assistant.get("/proposals")
def list_assistant_proposals(
    current_user: User = Depends(get_current_user),
):
    """GET /assistant/proposals — MOCK: 3 proposal mẫu cứng."""
    proposals = [
        AssistantProposalOut(
            id="sample-food", type="food", title="Quán ăn gợi ý",
            description="Món ăn địa phương được yêu thích.",
            data={"places": [p["name"] for p in SAMPLE_PLACES]}),
        AssistantProposalOut(
            id="sample-itinerary", type="itinerary",
            title="Lịch trình mẫu 3 ngày Hà Nội",
            description="Lịch trình mẫu: Hồ Hoàn Kiếm, Nhà Thờ Lớn, Lăng Chủ tịch.",
            data={"days": 3, "stops": [p["name"] for p in SAMPLE_PLACES]}),
        AssistantProposalOut(
            id="sample-place", type="place", title="Địa điểm gợi ý",
            description="Địa điểm nổi bật ở Hà Nội.",
            data={"places": [p["name"] for p in SAMPLE_PLACES]}),
    ]
    return ok([p.model_dump(by_alias=True) for p in proposals])


# ------------------------------------------------------------------ Marketplace
router_activity_bookings = APIRouter(
    prefix="/v1/api/activity-bookings", tags=["activity-bookings"])


@router_activity_bookings.get("/")
def list_my_activity_bookings(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    pg: tuple = Depends(pagination),
):
    """GET /activity-bookings/ — THIẾT KẾ CỦA NHÓM: đặt hoạt động của tôi
    (đọc từ activity_orders)."""
    skip, limit = pg
    q = db.query(ActivityOrder).filter(ActivityOrder.user_id == current_user.id)
    total = q.count()
    items = (q.order_by(ActivityOrder.created_at.desc())
             .offset(skip).limit(limit).all())
    return page([_order_out(db, o) for o in items], total, skip, limit)


@router_activity_bookings.get("/search")
def search_activities(
    q: str = Query(""),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    pg: tuple = Depends(pagination),
):
    """GET /activity-bookings/search?q= — THIẾT KẾ CỦA NHÓM."""
    skip, limit = pg
    query = db.query(Activity)
    if q:
        like = f"%{q}%"
        query = query.filter(
            (Activity.title.ilike(like)) | (Activity.city.ilike(like))
            | (Activity.category.ilike(like)))
    total = query.count()
    items = query.offset(skip).limit(limit).all()
    return page([_activity_out(a) for a in items], total, skip, limit)


@router_activity_bookings.get("/search/by-place")
def search_activities_by_place(
    placeId: str = Query(...),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    pg: tuple = Depends(pagination),
):
    """GET /activity-bookings/search/by-place?placeId= — THIẾT KẾ CỦA NHÓM."""
    skip, limit = pg
    query = db.query(Activity).filter(Activity.place_id == placeId)
    total = query.count()
    items = query.offset(skip).limit(limit).all()
    return page([_activity_out(a) for a in items], total, skip, limit)


router_activity_orders = APIRouter(
    prefix="/v1/api/activity-orders", tags=["activity-orders"])


@router_activity_orders.get("")
def list_activity_orders(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    pg: tuple = Depends(pagination),
):
    """GET /activity-orders — THIẾT KẾ CỦA NHÓM."""
    skip, limit = pg
    q = db.query(ActivityOrder).filter(ActivityOrder.user_id == current_user.id)
    total = q.count()
    items = (q.order_by(ActivityOrder.created_at.desc())
             .offset(skip).limit(limit).all())
    return page([_order_out(db, o) for o in items], total, skip, limit)


@router_activity_orders.post("")
def create_activity_order(
    body: ActivityOrderCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """POST /activity-orders — THIẾT KẾ CỦA NHÓM: total = price * quantity,
    status "pending"."""
    activity = db.get(Activity, body.activity_id)
    if activity is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy hoạt động")
    order = ActivityOrder(
        user_id=current_user.id, activity_id=activity.id, date=body.date,
        quantity=body.quantity,
        total_minor=activity.price_minor * body.quantity,
        status="pending",
    )
    db.add(order)
    db.commit()
    db.refresh(order)
    return ok(_order_out(db, order))


router_hotel_bookings = APIRouter(
    prefix="/v1/api/hotel-bookings", tags=["hotel-bookings"])


@router_hotel_bookings.get("")
def list_hotel_bookings(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    pg: tuple = Depends(pagination),
):
    """GET /hotel-bookings — THIẾT KẾ CỦA NHÓM."""
    skip, limit = pg
    q = db.query(HotelBooking).filter(HotelBooking.user_id == current_user.id)
    total = q.count()
    items = (q.order_by(HotelBooking.created_at.desc())
             .offset(skip).limit(limit).all())
    return page([_booking_out(db, b) for b in items], total, skip, limit)


@router_hotel_bookings.post("")
def create_hotel_booking(
    body: HotelBookingCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """POST /hotel-bookings — THIẾT KẾ CỦA NHÓM: total = price * số đêm * rooms."""
    hotel = db.get(Hotel, body.hotel_id)
    if hotel is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy khách sạn")
    nights = (body.check_out - body.check_in).days
    if nights <= 0:
        raise HTTPException(
            status_code=400, detail="Ngày trả phòng phải sau ngày nhận phòng")
    booking = HotelBooking(
        user_id=current_user.id, hotel_id=hotel.id,
        check_in=body.check_in, check_out=body.check_out,
        rooms=body.rooms, guests=body.guests,
        total_minor=hotel.price_minor * nights * body.rooms,
        status="pending",
    )
    db.add(booking)
    db.commit()
    db.refresh(booking)
    return ok(_booking_out(db, booking))


router_cart = APIRouter(
    prefix="/v1/api/marketplace-cart", tags=["marketplace-cart"])


@router_cart.get("")
def get_cart(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """GET /marketplace-cart — THIẾT KẾ CỦA NHÓM: giỏ hàng của tôi + tổng tiền."""
    items = (db.query(CartItem)
             .filter(CartItem.user_id == current_user.id)
             .order_by(CartItem.created_at).all())
    outs = [_cart_item_out(db, i) for i in items]
    total = sum((o["priceMinor"] or 0) * o["quantity"] for o in outs)
    return ok(CartOut(items=[CartItemOut(**o) for o in outs],
                      total_minor=total).model_dump(by_alias=True))


@router_cart.post("/items")
def add_cart_item(
    body: CartItemCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """POST /marketplace-cart/items — THIẾT KẾ CỦA NHÓM."""
    if body.item_type not in ("activity", "hotel"):
        raise HTTPException(status_code=400, detail="itemType không hợp lệ")
    exists = (db.get(Activity, body.item_id) if body.item_type == "activity"
              else db.get(Hotel, body.item_id))
    if exists is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy món hàng")
    item = (db.query(CartItem)
            .filter(CartItem.user_id == current_user.id,
                    CartItem.item_id == body.item_id,
                    CartItem.item_type == body.item_type)
            .first())
    if item is None:
        item = CartItem(user_id=current_user.id, item_id=body.item_id,
                        item_type=body.item_type, quantity=body.quantity)
        db.add(item)
    else:
        item.quantity += body.quantity
    db.commit()
    db.refresh(item)
    return ok(_cart_item_out(db, item))


@router_cart.delete("/items/{item_id}")
def remove_cart_item(
    item_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """DELETE /marketplace-cart/items/{id} — THIẾT KẾ CỦA NHÓM."""
    item = db.get(CartItem, item_id)
    if item is None or item.user_id != current_user.id:
        raise HTTPException(
            status_code=404, detail="Không tìm thấy món trong giỏ")
    db.delete(item)
    db.commit()
    return ok({"removed": True, "id": item_id})


router_marketplace_chat = APIRouter(
    prefix="/v1/api/marketplace-chat", tags=["marketplace-chat"])


def _my_conversations(db: Session, user_id: str):
    return db.query(ChatConversation).filter(
        (ChatConversation.user_id == user_id)
        | (ChatConversation.partner_id == user_id))


@router_marketplace_chat.get("")
def marketplace_chat_overview(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """GET /marketplace-chat — THIẾT KẾ CỦA NHÓM: tổng quan chat marketplace."""
    count = _my_conversations(db, current_user.id).count()
    return ok({"conversations": count, "unreadCount": 0})


@router_marketplace_chat.get("/conversations")
def list_marketplace_conversations(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    pg: tuple = Depends(pagination),
):
    """GET /marketplace-chat/conversations — THIẾT KẾ CỦA NHÓM."""
    skip, limit = pg
    q = _my_conversations(db, current_user.id)
    total = q.count()
    items = (q.order_by(ChatConversation.updated_at.desc())
             .offset(skip).limit(limit).all())
    return page([ChatConversationOut.model_validate(c).model_dump(by_alias=True)
                 for c in items], total, skip, limit)


@router_marketplace_chat.get("/conversations/unread-count")
def marketplace_unread_count(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """GET /marketplace-chat/conversations/unread-count — THIẾT KẾ CỦA NHÓM.
    Luôn trả 0: chưa có model đánh dấu đã đọc."""
    return ok({"count": 0})


@router_marketplace_chat.post("/conversations/{conversation_id}/messages")
def send_marketplace_message(
    conversation_id: str,
    body: ChatMessageCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """POST /marketplace-chat/conversations/{id}/messages — Bổ sung (hợp
    đồng chỉ có GET): cần để chat 2 chiều giữa khách và đối tác."""
    conv = db.get(ChatConversation, conversation_id)
    if conv is None or current_user.id not in (conv.user_id, conv.partner_id):
        raise HTTPException(status_code=404, detail="Không tìm thấy hội thoại")
    msg = ChatMessage(conversation_id=conv.id, sender_id=current_user.id,
                      text=body.text)
    db.add(msg)
    conv.updated_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(msg)
    return ok(ChatMessageOut.model_validate(msg).model_dump(by_alias=True))


# ------------------------------------------------------------------ Quests
router_quests = APIRouter(prefix="/v1/api/quests", tags=["quests"])


@router_quests.get("")
def list_quests(
    city: str | None = Query(None),
    difficulty: str | None = Query(None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    pg: tuple = Depends(pagination),
):
    """GET /quests?city=&difficulty= — THIẾT KẾ CỦA NHÓM: quest công khai."""
    skip, limit = pg
    q = db.query(Quest).filter(Quest.is_public.is_(True))
    if city:
        q = q.filter(Quest.city == city)
    if difficulty:
        q = q.filter(Quest.difficulty == difficulty)
    total = q.count()
    items = q.offset(skip).limit(limit).all()
    return page([_quest_out(x) for x in items], total, skip, limit)


@router_quests.get("/{quest_id}")
def get_quest(
    quest_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """GET /quests/{id} — THIẾT KẾ CỦA NHÓM."""
    quest = db.get(Quest, quest_id)
    if quest is None or not quest.is_public:
        raise HTTPException(status_code=404, detail="Không tìm thấy quest")
    return ok(_quest_out(quest))


router_quest_builder = APIRouter(
    prefix="/v1/api/quest-builder/quests", tags=["quest-builder"])


@router_quest_builder.get("")
def list_quest_drafts(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    pg: tuple = Depends(pagination),
):
    """GET /quest-builder/quests — THIẾT KẾ CỦA NHÓM: quest tôi đã dựng."""
    skip, limit = pg
    q = db.query(QuestDraft).filter(QuestDraft.owner_id == current_user.id)
    total = q.count()
    items = (q.order_by(QuestDraft.updated_at.desc())
             .offset(skip).limit(limit).all())
    return page([_draft_out(d) for d in items], total, skip, limit)


@router_quest_builder.post("")
def create_quest_draft(
    body: QuestDraftCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """POST /quest-builder/quests — THIẾT KẾ CỦA NHÓM: tạo QuestDraft."""
    if body.status not in ("draft", "published"):
        raise HTTPException(status_code=400, detail="status không hợp lệ")
    draft = QuestDraft(owner_id=current_user.id, title=body.title,
                       data=dumps_json(body.data), status=body.status)
    db.add(draft)
    db.flush()
    if body.status == "published":
        _publish_draft(db, draft)
    db.commit()
    db.refresh(draft)
    return ok(_draft_out(draft))


@router_quest_builder.get("/{draft_id}")
def get_quest_draft(
    draft_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """GET /quest-builder/quests/{id} — THIẾT KẾ CỦA NHÓM."""
    draft = db.get(QuestDraft, draft_id)
    if draft is None or draft.owner_id != current_user.id:
        raise HTTPException(status_code=404, detail="Không tìm thấy quest đã dựng")
    return ok(_draft_out(draft))


@router_quest_builder.patch("/{draft_id}")
def update_quest_draft(
    draft_id: str,
    body: QuestDraftUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """PATCH /quest-builder/quests/{id} — THIẾT KẾ CỦA NHÓM. Đổi sang "published"
    thì đồng bộ thành Quest công khai (xem ghi chú đầu file)."""
    draft = db.get(QuestDraft, draft_id)
    if draft is None or draft.owner_id != current_user.id:
        raise HTTPException(status_code=404, detail="Không tìm thấy quest đã dựng")
    if body.title is not None:
        draft.title = body.title
    if body.data is not None:
        draft.data = dumps_json(body.data)
    if body.status is not None:
        if body.status not in ("draft", "published"):
            raise HTTPException(status_code=400, detail="status không hợp lệ")
        draft.status = body.status
    db.flush()
    if draft.status == "published":
        _publish_draft(db, draft)
    db.commit()
    db.refresh(draft)
    return ok(_draft_out(draft))


router_quest_runs = APIRouter(prefix="/v1/api/quest-runs", tags=["quest-runs"])


@router_quest_runs.get("/")
def list_quest_runs(
    questId: str | None = Query(None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    pg: tuple = Depends(pagination),
):
    """GET /quest-runs/?questId= — THIẾT KẾ CỦA NHÓM."""
    skip, limit = pg
    q = db.query(QuestRun).filter(QuestRun.user_id == current_user.id)
    if questId:
        q = q.filter(QuestRun.quest_id == questId)
    total = q.count()
    items = (q.order_by(QuestRun.started_at.desc())
             .offset(skip).limit(limit).all())
    return page([_run_out(r) for r in items], total, skip, limit)


@router_quest_runs.post("/")
def start_quest_run(
    body: QuestRunCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """POST /quest-runs/ — THIẾT KẾ CỦA NHÓM: quest phải tồn tại và công khai
    (quest riêng tư / draft của người khác thì 403)."""
    quest = db.get(Quest, body.quest_id)
    if quest is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy quest")
    if not quest.is_public:
        raise HTTPException(status_code=403, detail="Quest này không công khai")
    checkpoints = loads_json(quest.checkpoints, [])
    run = QuestRun(
        user_id=current_user.id, quest_id=quest.id,
        state=dumps_json({"visited": [], "answers": {}}),
        current_checkpoint=checkpoints[0].get("id") if checkpoints else None,
        status="playing",
    )
    db.add(run)
    db.commit()
    db.refresh(run)
    return ok(_run_out(run))


@router_quest_runs.post("/{run_id}/checkpoints")
def answer_quest_checkpoint(
    run_id: str,
    body: QuestCheckpointAnswer,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """POST /quest-runs/{id}/checkpoints — THIẾT KẾ CỦA NHÓM: kiểm tra đáp án với
    checkpoint trong quest data. Đúng -> ghi nhận; sai -> 400 kèm hint.
    Hoàn thành hết checkpoint -> status "finished" + cộng sao thưởng
    (số sao lấy từ quest data — quest không ghi reward thì 0)."""
    run = db.get(QuestRun, run_id)
    if run is None or run.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Không tìm thấy lượt chơi")
    if run.status == "finished":
        raise HTTPException(status_code=400, detail="Quest đã hoàn thành")
    quest = db.get(Quest, run.quest_id)
    if quest is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy quest")
    checkpoints = loads_json(quest.checkpoints, [])
    checkpoint = next((c for c in checkpoints
                       if c.get("id") == body.checkpoint_id), None)
    if checkpoint is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy checkpoint")
    state = loads_json(run.state, {"visited": [], "answers": {}})
    visited = state.setdefault("visited", [])
    answers = state.setdefault("answers", {})
    if body.checkpoint_id in visited:
        return ok(_run_out(run))  # idempotent: đã qua rồi thì trả nguyên trạng
    expected = (checkpoint.get("answer") or "").strip()
    given = (body.answer or "").strip()
    if expected and given.lower() != expected.lower():
        hint = checkpoint.get("hint")
        detail = "Đáp án chưa đúng"
        if hint:
            detail += f". Gợi ý: {hint}"
        raise HTTPException(status_code=400, detail=detail)
    visited.append(body.checkpoint_id)
    answers[body.checkpoint_id] = body.answer
    remaining = [c for c in checkpoints if c.get("id") not in visited]
    run.state = dumps_json(state)
    run.current_checkpoint = remaining[0].get("id") if remaining else None
    if not remaining:
        run.status = "finished"
        run.finished_at = datetime.now(timezone.utc)
        award_stars(db, current_user.id, quest.reward_stars or 0, "quest",
                    ref_type="quest", ref_id=quest.id)
    db.commit()
    db.refresh(run)
    return ok(_run_out(run))


# ------------------------------------------------------------------ Book
router_book = APIRouter(prefix="/v1/api/book", tags=["book"])


@router_book.get("")
def get_book(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """GET /book — THIẾT KẾ CỦA NHÓM: tạo TravelBook nếu chưa có; stats tính từ
    Trip/Checkin nếu bảng có (phòng thủ, không có thì stats rỗng)."""
    book = _get_or_create_book(db, current_user.id)
    return ok(TravelBookOut(
        id=book.id, user_id=book.user_id,
        stats=loads_json(book.stats, {}),
        created_at=book.created_at,
    ).model_dump(by_alias=True))


@router_book.get("/pages")
def list_book_pages(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """GET /book/pages — THIẾT KẾ CỦA NHÓM: liệt kê các trang sách của user theo
    thứ tự tạo (đồng bộ đa thiết bị; trước đây client chỉ giữ danh sách
    trang local, mất khi đổi máy/xóa app)."""
    book = _get_or_create_book(db, current_user.id)
    pages = (
        db.query(TravelBookPage)
        .filter(TravelBookPage.book_id == book.id)
        .order_by(TravelBookPage.created_at.asc())
        .all()
    )
    return ok([
        TravelBookPageOut(
            id=p.id, book_id=p.book_id, layout=p.layout or "",
            slots=loads_json(p.slots, []),
            created_at=p.created_at,
        ).model_dump(by_alias=True)
        for p in pages
    ])


@router_book.get("/pages/{page_id}")
def get_book_page(
    page_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """GET /book/pages/{id} — THIẾT KẾ CỦA NHÓM."""
    book = _get_or_create_book(db, current_user.id)
    page_obj = db.get(TravelBookPage, page_id)
    if page_obj is None or page_obj.book_id != book.id:
        raise HTTPException(status_code=404, detail="Không tìm thấy trang sách")
    return ok(TravelBookPageOut(
        id=page_obj.id, book_id=page_obj.book_id, layout=page_obj.layout or "",
        slots=loads_json(page_obj.slots, []),
        created_at=page_obj.created_at,
    ).model_dump(by_alias=True))


@router_book.post("/pages")
def create_book_page(
    body: TravelBookPageCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """POST /book/pages — THIẾT KẾ CỦA NHÓM."""
    book = _get_or_create_book(db, current_user.id)
    page_obj = TravelBookPage(book_id=book.id, layout=body.layout,
                              slots=dumps_json(body.slots))
    db.add(page_obj)
    db.commit()
    db.refresh(page_obj)
    return ok(TravelBookPageOut(
        id=page_obj.id, book_id=page_obj.book_id, layout=page_obj.layout or "",
        slots=loads_json(page_obj.slots, []),
        created_at=page_obj.created_at,
    ).model_dump(by_alias=True))


@router_book.post("/export-docx")
def export_book_docx(
    body: TravelBookDocxExportRequest,
    current_user: User = Depends(get_current_user),
):
    """POST /book/export-docx — xuất travel book ra file .docx thật.

    Đợt 3 — C6 (THIẾT KẾ CỦA NHÓM, endpoint mới do thiết kế không có): server render
    bằng python-docx (tiêu đề, ngày, điểm đến, ghi chú, bảng chi tiêu +
    tổng, kỷ niệm) rồi trả file; client tải về và chia sẻ qua share_plus.
    Làm phía server vì Dart không có lib docx miễn phí tin cậy (đã xác
    minh ở P1-B2). Nội dung sách chỉ có ở client nên client gửi JSON lên
    (server không tự suy ra trip từ book — book không gắn trip_id).
    File trả về KHÔNG bọc envelope (là file nhị phân, không phải JSON)."""
    try:
        from docx import Document
        from docx.shared import Pt
    except ImportError:
        raise HTTPException(
            status_code=503,
            detail="Máy chủ chưa cài python-docx nên chưa xuất được DOCX",
        )
    doc = Document()
    style = doc.styles["Normal"]
    style.font.name = "Calibri"
    style.font.size = Pt(11)
    doc.add_heading(body.title, level=0)
    if body.date_range:
        doc.add_paragraph(body.date_range)
    if body.destinations:
        doc.add_heading("Điểm đến", level=1)
        for dest in body.destinations:
            doc.add_paragraph(dest, style="List Bullet")
    if body.notes:
        doc.add_heading("Ghi chú", level=1)
        for note in body.notes:
            doc.add_paragraph(note, style="List Bullet")
    if body.expenses:
        doc.add_heading("Chi tiêu", level=1)
        table = doc.add_table(rows=1, cols=5)
        table.style = "Table Grid"
        headers = ["Khoản chi", "Nhóm", "Người trả", "Ngày", "Số tiền (VND)"]
        for i, h in enumerate(headers):
            table.rows[0].cells[i].text = h
        total = 0
        for exp in body.expenses:
            total += exp.amount_vnd
            row = table.add_row().cells
            row[0].text = exp.title
            row[1].text = exp.category
            row[2].text = exp.paid_by or ""
            row[3].text = exp.date_label or ""
            row[4].text = f"{exp.amount_vnd:,}".replace(",", ".")
        row = table.add_row().cells
        row[0].text = "Tổng cộng"
        row[4].text = f"{total:,}".replace(",", ".")
    if body.memories:
        doc.add_heading("Kỷ niệm", level=1)
        for memory in body.memories:
            doc.add_paragraph(memory, style="List Bullet")
    buf = BytesIO()
    doc.save(buf)
    buf.seek(0)
    return StreamingResponse(
        buf,
        media_type=(
            "application/vnd.openxmlformats-officedocument"
            ".wordprocessingml.document"
        ),
        headers={
            "Content-Disposition": 'attachment; filename="travel-book.docx"',
        },
    )


# ------------------------------------------------------------------ Partner
router_partner = APIRouter(prefix="/v1/api/partner", tags=["partner"])


@router_partner.get("")
def get_partner_profile(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """GET /partner — THIẾT KẾ CỦA NHÓM: chưa đăng ký -> 404 kèm {isPartner: false}."""
    profile = db.query(PartnerProfile).filter(
        PartnerProfile.user_id == current_user.id).first()
    if profile is None:
        raise HTTPException(status_code=404, detail="Chưa đăng ký đối tác")
    return ok(PartnerProfileOut.model_validate(profile).model_dump(by_alias=True))


@router_partner.get("/activities")
def list_partner_activities(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    pg: tuple = Depends(pagination),
):
    """GET /partner/activities — THIẾT KẾ CỦA NHÓM."""
    skip, limit = pg
    q = db.query(Activity).filter(Activity.partner_id == current_user.id)
    total = q.count()
    items = q.offset(skip).limit(limit).all()
    return page([_activity_out(a) for a in items], total, skip, limit)


@router_partner.post("/activities")
def create_partner_activity(
    body: ActivityCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """POST /partner/activities — THIẾT KẾ CỦA NHÓM: chỉ partner đã approved."""
    _require_approved_partner(db, current_user)
    activity = Activity(
        partner_id=current_user.id, title=body.title,
        description=body.description, city=body.city, place_id=body.place_id,
        price_minor=body.price_minor, currency=body.currency,
        category=body.category, duration_minutes=body.duration_minutes,
        images=dumps_json(body.images),
    )
    db.add(activity)
    db.commit()
    db.refresh(activity)
    return ok(_activity_out(activity))


@router_partner.post("/activities/media")
def upload_partner_activity_media(
    file: UploadFile = File(...),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """POST /partner/activities/media — THIẾT KẾ CỦA NHÓM: multipart, lưu
    uploads/partner/. Chỉ partner đã approved."""
    _require_approved_partner(db, current_user)
    return ok({"url": _save_partner_media(file, "activity")})


@router_partner.post("/activities/orders/redeem")
def redeem_activity_order(
    body: RedeemRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """POST /partner/activities/orders/redeem — THIẾT KẾ CỦA NHÓM: đổi status đơn
    thành "redeemed". Chỉ partner sở hữu hoạt động của đơn mới được redeem."""
    order = db.get(ActivityOrder, body.order_id)
    if order is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy đơn đặt")
    activity = db.get(Activity, order.activity_id)
    if activity is None or activity.partner_id != current_user.id:
        raise HTTPException(
            status_code=403, detail="Đơn này không thuộc hoạt động của bạn")
    order.status = "redeemed"
    db.commit()
    return ok({"ok": True, "orderId": order.id, "status": "redeemed"})


@router_partner.get("/conversations")
def list_partner_conversations(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    pg: tuple = Depends(pagination),
):
    """GET /partner/conversations — THIẾT KẾ CỦA NHÓM."""
    skip, limit = pg
    q = db.query(ChatConversation).filter(
        ChatConversation.partner_id == current_user.id)
    total = q.count()
    items = (q.order_by(ChatConversation.updated_at.desc())
             .offset(skip).limit(limit).all())
    return page([ChatConversationOut.model_validate(c).model_dump(by_alias=True)
                 for c in items], total, skip, limit)


@router_partner.get("/conversations/templates")
def list_partner_templates(
    current_user: User = Depends(get_current_user),
):
    """GET /partner/conversations/templates — 3 mẫu tin nhắn cứng (MẪU,
    chưa phải dữ liệu thật)."""
    templates = [
        {"id": "welcome", "title": "Chào mừng",
         "text": "Chào bạn, cảm ơn bạn đã quan tâm đến hoạt động của chúng tôi!"},
        {"id": "confirm", "title": "Xác nhận đặt chỗ",
         "text": "Đặt chỗ của bạn đã được xác nhận. Hẹn gặp bạn tại điểm hẹn!"},
        {"id": "thanks", "title": "Cảm ơn",
         "text": "Cảm ơn bạn đã sử dụng dịch vụ. Hẹn gặp lại bạn!"},
    ]
    return ok(templates)


@router_partner.get("/hotels")
def list_partner_hotels(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    pg: tuple = Depends(pagination),
):
    """GET /partner/hotels — THIẾT KẾ CỦA NHÓM."""
    skip, limit = pg
    q = db.query(Hotel).filter(Hotel.partner_id == current_user.id)
    total = q.count()
    items = q.offset(skip).limit(limit).all()
    return page([_hotel_out(h) for h in items], total, skip, limit)


@router_partner.post("/hotels/media")
def upload_partner_hotel_media(
    file: UploadFile = File(...),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """POST /partner/hotels/media — THIẾT KẾ CỦA NHÓM: multipart, lưu uploads/partner/."""
    _require_approved_partner(db, current_user)
    return ok({"url": _save_partner_media(file, "hotel")})


@router_partner.get("/organizations")
def list_partner_organizations(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """GET /partner/organizations — THIẾT KẾ CỦA NHÓM: tổ chức của đối tác."""
    profile = db.query(PartnerProfile).filter(
        PartnerProfile.user_id == current_user.id).first()
    if profile is None:
        return ok([])
    return ok([PartnerProfileOut.model_validate(profile).model_dump(by_alias=True)])


@router_partner.get("/places")
def list_partner_places(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """GET /partner/places — THIẾT KẾ CỦA NHÓM: trả rỗng khi chạy độc lập cụm E
    (bảng places thuộc cụm B, chưa có dữ liệu để đọc)."""
    return ok([])


@router_partner.get("/reviews")
def list_partner_reviews(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """GET /partner/reviews — THIẾT KẾ CỦA NHÓM: trả rỗng khi chạy độc lập cụm E
    (model review thuộc cụm khác, chưa có dữ liệu để đọc)."""
    return ok([])


# ------------------------------------------------------------------ Partner onboarding
router_partner_onboarding = APIRouter(
    prefix="/v1/api/partner-onboarding", tags=["partner-onboarding"])


@router_partner_onboarding.post("")
def submit_partner_onboarding(
    body: PartnerOnboardingCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """POST /partner-onboarding — THIẾT KẾ CỦA NHÓM: tạo PartnerProfile status
    "pending" + draft "submitted". Đã đăng ký rồi -> 409."""
    existing = db.query(PartnerProfile).filter(
        PartnerProfile.user_id == current_user.id).first()
    if existing is not None:
        raise HTTPException(status_code=409, detail="Đã đăng ký đối tác")
    profile = PartnerProfile(user_id=current_user.id,
                             organization=body.organization, status="pending")
    db.add(profile)
    data = dict(body.data or {})
    data.setdefault("organization", body.organization)
    draft = PartnerOnboardingDraft(user_id=current_user.id,
                                   data=dumps_json(data), status="submitted")
    db.add(draft)
    db.commit()
    db.refresh(profile)
    return ok(PartnerProfileOut.model_validate(profile).model_dump(by_alias=True))


@router_partner_onboarding.get("/me")
def get_my_partner_onboarding(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """GET /partner-onboarding/me — THIẾT KẾ CỦA NHÓM: trạng thái đăng ký của tôi."""
    profile = db.query(PartnerProfile).filter(
        PartnerProfile.user_id == current_user.id).first()
    if profile is not None:
        return ok(PartnerProfileOut.model_validate(profile).model_dump(by_alias=True))
    draft = (db.query(PartnerOnboardingDraft)
             .filter(PartnerOnboardingDraft.user_id == current_user.id)
             .order_by(PartnerOnboardingDraft.created_at.desc()).first())
    if draft is not None:
        return ok({
            "id": draft.id, "userId": draft.user_id,
            "data": loads_json(draft.data, {}), "status": draft.status,
            "createdAt": draft.created_at.isoformat() if draft.created_at else None,
        })
    raise HTTPException(status_code=404, detail="Chưa đăng ký đối tác")


@router_partner_onboarding.get("/drafts")
def list_onboarding_drafts(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    pg: tuple = Depends(pagination),
):
    """GET /partner-onboarding/drafts — THIẾT KẾ CỦA NHÓM."""
    skip, limit = pg
    q = db.query(PartnerOnboardingDraft).filter(
        PartnerOnboardingDraft.user_id == current_user.id)
    total = q.count()
    items = (q.order_by(PartnerOnboardingDraft.created_at.desc())
             .offset(skip).limit(limit).all())
    return page([{
        "id": d.id, "userId": d.user_id, "data": loads_json(d.data, {}),
        "status": d.status,
        "createdAt": d.created_at.isoformat() if d.created_at else None,
    } for d in items], total, skip, limit)


@router_partner_onboarding.post("/drafts")
def create_onboarding_draft(
    body: PartnerOnboardingDraftCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """POST /partner-onboarding/drafts — THIẾT KẾ CỦA NHÓM."""
    draft = PartnerOnboardingDraft(user_id=current_user.id,
                                   data=dumps_json(body.data),
                                   status=body.status)
    db.add(draft)
    db.commit()
    db.refresh(draft)
    return ok({
        "id": draft.id, "userId": draft.user_id,
        "data": loads_json(draft.data, {}), "status": draft.status,
        "createdAt": draft.created_at.isoformat() if draft.created_at else None,
    })


# ------------------------------------------------------------------ export
routers = [
    router_ai_trips,
    router_ai_generations,
    router_assistant,
    router_activity_bookings,
    router_activity_orders,
    router_hotel_bookings,
    router_cart,
    router_marketplace_chat,
    router_quests,
    router_quest_builder,
    router_quest_runs,
    router_book,
    router_partner,
    router_partner_onboarding,
]
