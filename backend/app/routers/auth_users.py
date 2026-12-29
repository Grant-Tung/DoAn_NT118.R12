"""Router cụm A: auth + users + consents.

Mọi endpoint, method và shape đều là THIẾT KẾ CỦA NHÓM theo thiết kế API
docs/API_CONTRACT.md mục 2.1 (auth), 2.2 (users), 2.46 (consents),
chưa kiểm chứng bằng dữ liệu thật.

Lệch khỏi thiết kế API (ghi rõ):
- POST /auth/register và POST /auth/login là endpoint Bổ sung (thiết kế API
  điều 10: thiết kế chỉ có /auth/google; app có màn hình đăng nhập email nên
  thêm 2 endpoint này theo yêu cầu — cần đối chiếu dữ liệu).
- POST /auth/google: verify thật khi có GOOGLE_CLIENT_ID (gọi Google
  tokeninfo, kiểm tra aud + email_verified); chưa cấu hình thì production
  trả 503, dev/test giữ hành vi MOCK cũ (chỉ dùng cho demo).
- GET /users/top-active: đếm check-in 7 ngày qua theo bảng "checkins" NẾU
  bảng tồn tại; khi chạy độc lập cụm A (chưa có bảng) trả danh sách rỗng.
- GET /consents: nội dung 3 điều khoản seed trong code là MẪU, chưa phải
  văn bản pháp lý thật của ứng dụng.
"""
import logging
import os
import re
import secrets
import string
import uuid
from datetime import datetime, timedelta, timezone

import httpx
from fastapi import APIRouter, Depends, File, HTTPException, Query, UploadFile
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.auth_users_models import Consent, ConsentState
from app.config import settings
from app.database import Base, get_db
from app.deps import get_current_user, pagination
from app.economy_models import AiCreditWallet, StarTransaction, StarWallet
from app.envelope import ok, page
from app.schemas_auth_users import (
    AccessTokenResponse,
    AuthResponse,
    BirthYearUpdate,
    BlockCreate,
    BlockOut,
    ConsentAccept,
    ConsentOut,
    ConsentStateOut,
    GoogleAuthRequest,
    LoginRequest,
    LogoutRequest,
    RefreshRequest,
    RegisterRequest,
    TopActiveUserOut,
    UserOut,
    UserProfileOut,
    UserSettingsOut,
    UserSettingsUpdate,
    UserUpdate,
)
from app.security import (
    create_access_token,
    create_refresh_token,
    decode_token,
    hash_password,
    verify_password,
)
from app.user_model import RefreshToken, User, UserBlock, UserSettings, new_uuid

router = APIRouter(prefix="/v1/api", tags=["auth", "users", "consents"])

# ---------------------------------------------------------------- helpers
_REFERRAL_ALPHABET = string.ascii_uppercase + string.digits

# Nội dung MẪU cho 3 điều khoản (chưa phải văn bản thật của ứng dụng).
CONSENT_SEED = [
    {
        "id": "terms",
        "title": "Điều khoản sử dụng",
        "description": "Nội dung mẫu: bạn đồng ý tuân thủ điều khoản sử dụng của TravelPlanner.",
        "version": "1.0",
    },
    {
        "id": "privacy",
        "title": "Chính sách quyền riêng tư",
        "description": "Nội dung mẫu: bạn đồng ý với cách TravelPlanner thu thập và xử lý dữ liệu cá nhân.",
        "version": "1.0",
    },
    {
        "id": "location",
        "title": "Quyền truy cập vị trí",
        "description": "Nội dung mẫu: bạn cho phép TravelPlanner dùng vị trí của bạn để gợi ý địa điểm và check-in.",
        "version": "1.0",
    },
]


def _dump(model) -> dict:
    return model.model_dump(by_alias=True, mode="json")


def _user_out(user: User) -> dict:
    return _dump(UserOut.model_validate(user))


def _new_referral_code(db: Session) -> str:
    """Mã giới thiệu 6 ký tự (A-Z0-9), unique — thử lại khi trùng."""
    for _ in range(20):
        code = "".join(secrets.choice(_REFERRAL_ALPHABET) for _ in range(6))
        if db.query(User).filter(User.referral_code == code).first() is None:
            return code
    raise HTTPException(status_code=500, detail="Không tạo được mã giới thiệu")


def _create_wallets(db: Session, user_id: str) -> None:
    """Ví sao khởi đầu + ví AI credits cho user mới.

    MẶC ĐỊNH DEMO: STARTER_STARS lấy từ settings (mặc định 50) — thiết kế
    không nêu số sao tặng tài khoản mới. Giao dịch ghi lý do "starter".
    """
    db.add(StarWallet(user_id=user_id, balance=settings.STARTER_STARS))
    db.add(StarTransaction(
        user_id=user_id, amount=settings.STARTER_STARS, reason="starter",
    ))
    db.add(AiCreditWallet(user_id=user_id, balance=0))
    db.flush()


def _ensure_user_settings(db: Session, user_id: str) -> UserSettings:
    row = db.get(UserSettings, user_id)
    if row is None:
        row = UserSettings(user_id=user_id)
        db.add(row)
        db.flush()
    return row


def _issue_tokens(db: Session, user: User) -> tuple[str, str]:
    """Phát access + refresh token; refresh token lưu vào DB để thu hồi được.

    Lưu ý: create_refresh_token (skeleton) chỉ mã hóa sub/type/exp (giây)
    nên 2 lần phát trong cùng 1 giây cho cùng user sẽ ra chuỗi token giống
    hệt nhau → cột token unique sẽ vi phạm. Xử lý bằng cách xóa bản ghi cũ
    có cùng chuỗi token rồi chèn bản ghi mới (chuỗi token giống nhau nên
    token cũ vẫn hợp lệ, chỉ làm mới hạn/revoked).
    """
    access = create_access_token(user.id)
    refresh = create_refresh_token(user.id)
    existing = db.query(RefreshToken).filter(RefreshToken.token == refresh).first()
    if existing is not None:
        db.delete(existing)
        db.flush()
    db.add(RefreshToken(
        user_id=user.id,
        token=refresh,
        expires_at=datetime.now(timezone.utc)
        + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS),
    ))
    db.flush()
    return access, refresh


def _auth_payload(db: Session, user: User) -> dict:
    access, refresh = _issue_tokens(db, user)
    db.commit()  # refresh token phải được commit, không chỉ flush
    return _dump(AuthResponse(
        access_token=access, refresh_token=refresh,
        user=UserOut.model_validate(user),
    ))


def _count_table(db: Session, table_name: str, user_id: str) -> int:
    """Đếm số dòng của user trong 1 bảng thuộc cụm khác (phòng thủ:
    bảng chưa tồn tại hoặc thiếu cột user_id thì trả 0)."""
    table = Base.metadata.tables.get(table_name)
    if table is None or "user_id" not in table.columns:
        return 0
    try:
        return int(db.query(func.count()).select_from(table).filter(
            table.columns["user_id"] == user_id,
        ).scalar() or 0)
    except Exception:
        return 0


def _count_user_trips(db: Session, user_id: str) -> int:
    """Đếm trip user THAM GIA (owner HOẶC member) — số distinct trip.

    Bảng trips KHÔNG có cột user_id mà có owner_id nên _count_table
    luôn trả 0 (báo cáo §6.2-4: tripCount = 0 dù user có 2 trip).
    Đọc phòng thủ qua Base.metadata (không import model cụm B):
    owner_id trong bảng trips + user_id trong bảng trip_members.
    Bảng chưa tồn tại thì trả 0 như _count_table."""
    trips = Base.metadata.tables.get("trips")
    if trips is None or "owner_id" not in trips.columns:
        return 0
    try:
        ids = {
            row[0]
            for row in db.query(trips.columns["id"]).filter(
                trips.columns["owner_id"] == user_id,
            ).all()
        }
        members = Base.metadata.tables.get("trip_members")
        if (
            members is not None
            and "user_id" in members.columns
            and "trip_id" in members.columns
        ):
            ids.update(
                row[0]
                for row in db.query(members.columns["trip_id"]).filter(
                    members.columns["user_id"] == user_id,
                ).all()
            )
        return len(ids)
    except Exception:
        return 0


def _seed_consents(db: Session) -> list[Consent]:
    rows = []
    for seed in CONSENT_SEED:
        row = db.get(Consent, seed["id"])
        if row is None:
            row = Consent(**seed)
            db.add(row)
            db.flush()
        rows.append(row)
    db.commit()
    return rows


# ---------------------------------------------------------------- auth
@router.post("/auth/register")
def register(payload: RegisterRequest, db: Session = Depends(get_db)):
    """Đăng ký bằng email. không có trong thiết kế (thiết kế API
    điều 10); shape thiết kế của nhóm, cần đối chiếu dữ liệu."""
    if db.query(User).filter(User.email == payload.email).first() is not None:
        raise HTTPException(status_code=409, detail="Email đã được đăng ký")
    if db.query(User).filter(User.username == payload.username).first() is not None:
        raise HTTPException(status_code=409, detail="Tên người dùng đã tồn tại")

    referred_by = None
    if payload.referral_code:
        referrer = db.query(User).filter(
            User.referral_code == payload.referral_code.strip().upper(),
        ).first()
        if referrer is None:
            raise HTTPException(status_code=400, detail="Mã giới thiệu không tồn tại")
        # Không thưởng sao ở đây — việc thưởng thuộc endpoint apply-code (cụm referrals).
        referred_by = referrer.referral_code

    user = User(
        email=payload.email,
        username=payload.username,
        display_name=payload.display_name,
        password_hash=hash_password(payload.password),
        referral_code=_new_referral_code(db),
        referred_by=referred_by,
    )
    db.add(user)
    db.flush()
    _ensure_user_settings(db, user.id)
    _create_wallets(db, user.id)
    db.commit()
    db.refresh(user)
    return ok(_auth_payload(db, user))


@router.post("/auth/login")
def login(payload: LoginRequest, db: Session = Depends(get_db)):
    """Đăng nhập bằng email. không có trong thiết kế (thiết kế API
    điều 10); shape thiết kế của nhóm, cần đối chiếu dữ liệu."""
    user = db.query(User).filter(User.email == payload.email.strip().lower()).first()
    if user is None or not user.password_hash or not verify_password(
        payload.password, user.password_hash,
    ):
        raise HTTPException(status_code=401, detail="Email hoặc mật khẩu không đúng")
    db.commit()
    return ok(_auth_payload(db, user))


logger = logging.getLogger(__name__)


def _verify_google_token(id_token: str) -> dict:
    """Verify id_token với Google tokeninfo (chỉ dùng khi đã cấu hình
    GOOGLE_CLIENT_ID). Trả về payload đã verify (sub, email, name...).
    Token sai / sai audience / email chưa xác minh -> 401.
    """
    try:
        resp = httpx.get(
            "https://oauth2.googleapis.com/tokeninfo",
            params={"id_token": id_token},
            timeout=5.0,
        )
    except httpx.HTTPError as exc:
        raise HTTPException(
            status_code=502, detail="Không xác minh được tài khoản Google"
        ) from exc
    if resp.status_code != 200:
        raise HTTPException(status_code=401, detail="Token Google không hợp lệ")
    payload = resp.json()
    if payload.get("aud") != settings.GOOGLE_CLIENT_ID:
        raise HTTPException(status_code=401, detail="Token Google không hợp lệ")
    if str(payload.get("email_verified", "")).lower() not in ("true", "1"):
        raise HTTPException(
            status_code=401, detail="Email Google chưa được xác minh"
        )
    if not payload.get("sub"):
        raise HTTPException(status_code=401, detail="Token Google không hợp lệ")
    return payload


@router.post("/auth/google")
def google_auth(payload: GoogleAuthRequest, db: Session = Depends(get_db)):
    """Đăng nhập Google.

    Production: verify id_token thật qua Google tokeninfo (cần
    GOOGLE_CLIENT_ID); chưa cấu hình thì trả 503 — KHÔNG được tin
    id_token/email do client tự khai. Dev/test (chưa có GOOGLE_CLIENT_ID)
    giữ hành vi MOCK cũ để demo + test chạy được.
    """
    if settings.GOOGLE_CLIENT_ID:
        verified = _verify_google_token(payload.id_token)
        google_id = "google:" + verified["sub"]
        email = (verified.get("email") or payload.email or "").strip().lower() or None
        display_name = verified.get("name") or payload.display_name
    elif settings.APP_ENV == "production":
        raise HTTPException(
            status_code=503, detail="Đăng nhập Google chưa được cấu hình"
        )
    else:
        logger.warning(
            "POST /auth/google đang chạy MOCK (id_token không được verify) — "
            "chỉ dùng cho dev/test, đặt GOOGLE_CLIENT_ID cho production."
        )
        google_id = "google:" + payload.id_token
        email = payload.email.strip().lower() if payload.email else None
        display_name = payload.display_name
    user = db.query(User).filter(User.google_id == google_id).first()
    if user is None and email:
        # Email đã có tài khoản (đăng ký email trước đó) → gắn google_id vào.
        user = db.query(User).filter(User.email == email).first()
        if user is not None:
            user.google_id = google_id
    if user is None:
        base = "user"
        if email:
            local = email.split("@")[0]
            base = re.sub(r"[^a-zA-Z0-9_]", "", local) or "user"
        username = base
        suffix = 1
        while db.query(User).filter(User.username == username).first() is not None:
            suffix += 1
            username = f"{base}{suffix}"
        user = User(
            email=email,
            username=username,
            display_name=display_name or base,
            password_hash=None,
            google_id=google_id,
            referral_code=_new_referral_code(db),
        )
        db.add(user)
        db.flush()
        _ensure_user_settings(db, user.id)
        _create_wallets(db, user.id)
    db.commit()
    db.refresh(user)
    return ok(_auth_payload(db, user))


@router.post("/auth/logout")
def logout(payload: LogoutRequest, db: Session = Depends(get_db)):
    """Đăng xuất: thu hồi refresh token trong DB. Không có token vẫn trả ok."""
    if payload.refresh_token:
        row = db.query(RefreshToken).filter(
            RefreshToken.token == payload.refresh_token,
        ).first()
        if row is not None and not row.revoked:
            row.revoked = True
            db.commit()
    return ok({"ok": True})


@router.post("/auth/refresh")
def refresh(payload: RefreshRequest, db: Session = Depends(get_db)):
    """Làm mới access token. Giữ nguyên refresh token cũ (thiết kế API
    thiết kế của nhóm trả {accessToken, refreshToken?})."""
    try:
        data = decode_token(payload.refresh_token)
    except Exception:
        raise HTTPException(status_code=401, detail="Refresh token không hợp lệ")
    if data.get("type") != "refresh":
        raise HTTPException(status_code=401, detail="Refresh token không hợp lệ")
    row = db.query(RefreshToken).filter(
        RefreshToken.token == payload.refresh_token,
    ).first()
    if row is None or row.revoked:
        raise HTTPException(status_code=401, detail="Refresh token đã bị thu hồi")
    if row.expires_at is not None:
        expires = row.expires_at
        if expires.tzinfo is None:
            expires = expires.replace(tzinfo=timezone.utc)
        if expires <= datetime.now(timezone.utc):
            raise HTTPException(status_code=401, detail="Refresh token đã hết hạn")
    user = db.get(User, data.get("sub"))
    if user is None:
        raise HTTPException(status_code=401, detail="Người dùng không tồn tại")
    return ok(_dump(AccessTokenResponse(access_token=create_access_token(user.id))))


# ---------------------------------------------------------------- users
@router.get("/users")
def list_users(
    q: str | None = Query(default=None),
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Danh sách user (phân trang skip/limit, tìm theo q)."""
    skip, limit = pg
    query = db.query(User)
    if q:
        like = f"%{q}%"
        query = query.filter(
            (User.username.like(like)) | (User.display_name.like(like)),
        )
    total = query.count()
    users = query.order_by(User.created_at.desc()).offset(skip).limit(limit).all()
    return page([_user_out(u) for u in users], total, skip, limit)


@router.get("/users/me")
def get_me(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Hồ sơ của tôi kèm thống kê (trips/check-ins/reviews — 0 nếu bảng
    của cụm khác chưa tồn tại)."""
    profile = UserProfileOut.model_validate(current_user)
    profile.trip_count = _count_user_trips(db, current_user.id)
    profile.checkin_count = _count_table(db, "checkins", current_user.id)
    profile.review_count = _count_table(db, "reviews", current_user.id)
    return ok(_dump(profile))


@router.patch("/users/me")
def update_me(
    payload: UserUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if payload.display_name is not None:
        current_user.display_name = payload.display_name
    if payload.bio is not None:
        current_user.bio = payload.bio
    if payload.avatar_url is not None:
        current_user.avatar_url = payload.avatar_url
    db.commit()
    db.refresh(current_user)
    return ok(_user_out(current_user))


@router.post("/users/me/avatar")
def upload_avatar(
    file: UploadFile = File(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Upload avatar (multipart `file`, ảnh, tối đa settings.MAX_UPLOAD_MB).
    Lưu vào <UPLOAD_DIR>/avatars/<uuid>.<ext>, trả user với avatarUrl
    dạng /uploads/avatars/<tên file>."""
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
    avatar_dir = os.path.join(settings.UPLOAD_DIR, "avatars")
    os.makedirs(avatar_dir, exist_ok=True)
    with open(os.path.join(avatar_dir, filename), "wb") as fh:
        fh.write(content)
    current_user.avatar_url = f"/uploads/avatars/{filename}"
    db.commit()
    db.refresh(current_user)
    return ok(_user_out(current_user))


@router.patch("/users/me/birth-year")
def update_birth_year(
    payload: BirthYearUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    current_user.birth_year = payload.birth_year
    db.commit()
    db.refresh(current_user)
    return ok(_user_out(current_user))


@router.get("/users/me/settings")
def get_my_settings(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    row = _ensure_user_settings(db, current_user.id)
    db.commit()
    return ok(_dump(UserSettingsOut.model_validate(row)))


@router.patch("/users/me/settings")
def update_my_settings(
    payload: UserSettingsUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    row = _ensure_user_settings(db, current_user.id)
    for field in ("language", "currency", "theme", "notifications_enabled",
                  "auto_translate", "country"):
        value = getattr(payload, field)
        if value is not None:
            setattr(row, field, value)
    db.commit()
    db.refresh(row)
    return ok(_dump(UserSettingsOut.model_validate(row)))


@router.get("/users/search")
def search_users(
    q: str = Query(default=""),
    pg: tuple[int, int] = Depends(pagination),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Tìm user theo username/displayName (LIKE). q trống → danh sách rỗng."""
    skip, limit = pg
    if not q.strip():
        return page([], 0, skip, limit)
    like = f"%{q.strip()}%"
    query = db.query(User).filter(
        (User.username.like(like)) | (User.display_name.like(like)),
    )
    total = query.count()
    users = query.order_by(User.username).offset(skip).limit(limit).all()
    return page([_user_out(u) for u in users], total, skip, limit)


@router.get("/users/discover")
def discover_users(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Gợi ý user để theo dõi: user mới nhất, trừ chính mình, tối đa 20."""
    users = (
        db.query(User)
        .filter(User.id != current_user.id)
        .order_by(User.created_at.desc())
        .limit(20)
        .all()
    )
    return ok([_user_out(u) for u in users])


@router.get("/users/top-active")
def top_active(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Top tích cực tuần này: đếm check-in trong 7 ngày qua theo bảng
    "checkins" NẾU bảng tồn tại. Khi chạy độc lập cụm A (chưa có bảng
    checkins của cụm C) trả danh sách rỗng kèm meta note."""
    table = Base.metadata.tables.get("checkins")
    if table is None or "user_id" not in table.columns \
            or "created_at" not in table.columns:
        return ok([], meta={"note": "Bảng checkins chưa tồn tại — trả danh sách rỗng"})
    try:
        since = datetime.now(timezone.utc) - timedelta(days=7)
        rows = (
            db.query(
                table.columns["user_id"],
                func.count().label("cnt"),
            )
            .filter(table.columns["created_at"] >= since)
            .group_by(table.columns["user_id"])
            .order_by(func.count().desc())
            .limit(20)
            .all()
        )
    except Exception:
        return ok([], meta={"note": "Không đếm được check-in — trả danh sách rỗng"})
    result = []
    for user_id, count in rows:
        user = db.get(User, user_id)
        if user is not None:
            result.append(_dump(TopActiveUserOut(
                user=UserOut.model_validate(user), checkin_count=int(count),
            )))
    return ok(result)


@router.get("/users/{user_id}")
def get_user(
    user_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    user = db.get(User, user_id)
    if user is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy người dùng")
    return ok(_user_out(user))


@router.post("/users/blocks")
def block_user(
    payload: BlockCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if payload.user_id == current_user.id:
        raise HTTPException(status_code=400, detail="Không thể chặn chính mình")
    target = db.get(User, payload.user_id)
    if target is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy người dùng")
    existing = db.query(UserBlock).filter(
        UserBlock.blocker_id == current_user.id,
        UserBlock.blocked_id == payload.user_id,
    ).first()
    if existing is not None:
        raise HTTPException(status_code=409, detail="Đã chặn người dùng này")
    block = UserBlock(
        id=new_uuid(), blocker_id=current_user.id, blocked_id=payload.user_id,
    )
    db.add(block)
    db.commit()
    db.refresh(block)
    return ok(_dump(BlockOut.model_validate(block)))


@router.delete("/users/blocks/{block_id}")
def unblock_user(
    block_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    block = db.get(UserBlock, block_id)
    if block is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy lượt chặn")
    if block.blocker_id != current_user.id:
        raise HTTPException(status_code=403, detail="Không có quyền bỏ chặn này")
    db.delete(block)
    db.commit()
    return ok({"ok": True})


# ---------------------------------------------------------------- consents
@router.get("/consents")
def list_consents(db: Session = Depends(get_db)):
    """Danh sách điều khoản (seed cứng 3 mục: terms, privacy, location).
    Nội dung là MẪU — chưa phải văn bản thật. Không cần đăng nhập."""
    rows = _seed_consents(db)
    return ok([_dump(ConsentOut.model_validate(r)) for r in rows])


@router.post("/consents")
def accept_consent(
    payload: ConsentAccept,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    consent = db.get(Consent, payload.consent_id)
    if consent is None:
        # Seed 3 điều khoản nếu client gọi POST trước khi gọi GET /consents.
        _seed_consents(db)
        consent = db.get(Consent, payload.consent_id)
    if consent is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy điều khoản")
    state = db.query(ConsentState).filter(
        ConsentState.user_id == current_user.id,
        ConsentState.consent_id == payload.consent_id,
    ).first()
    if state is None:
        state = ConsentState(
            user_id=current_user.id,
            consent_id=payload.consent_id,
            accepted=payload.accepted,
        )
        db.add(state)
    else:
        state.accepted = payload.accepted
    db.commit()
    db.refresh(state)
    return ok(_dump(ConsentStateOut.model_validate(state)))


@router.get("/consents/me")
def my_consents(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    states = (
        db.query(ConsentState)
        .filter(ConsentState.user_id == current_user.id)
        .order_by(ConsentState.created_at)
        .all()
    )
    return ok([_dump(ConsentStateOut.model_validate(s)) for s in states])
