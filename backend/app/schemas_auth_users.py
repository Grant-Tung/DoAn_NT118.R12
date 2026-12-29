"""Schema Pydantic cụm A (auth + users + consents).

Mọi schema kế thừa CamelModel nên JSON trả về dạng camelCase
(accessToken, displayName, birthYear, referralCode, ...).
Mọi shape đều là THIẾT KẾ CỦA NHÓM theo thiết kế API docs/API_CONTRACT.md mục 2.1/2.2/2.46.
"""
from datetime import datetime

from pydantic import ConfigDict, Field, field_validator

from app.schemas_base import CamelModel


# ---------------------------------------------------------------- auth
class RegisterRequest(CamelModel):
    email: str
    username: str = Field(min_length=1, max_length=50)
    display_name: str = Field(min_length=1, max_length=100)
    password: str = Field(min_length=6)
    referral_code: str | None = None

    @field_validator("email")
    @classmethod
    def email_must_contain_at(cls, value: str) -> str:
        value = value.strip().lower()
        if "@" not in value or "." not in value.split("@")[-1]:
            raise ValueError("Email không hợp lệ")
        return value

    @field_validator("username")
    @classmethod
    def username_strip(cls, value: str) -> str:
        return value.strip()


class LoginRequest(CamelModel):
    """không có trong thiết kế (thiết kế API điều 10):
    endpoint đăng nhập email được thêm theo yêu cầu (app có màn hình
    đăng nhập email); cần đối chiếu dữ liệu để xác nhận shape thật."""

    email: str
    password: str


class GoogleAuthRequest(CamelModel):
    """Đăng nhập Google. Production verify id_token thật qua Google
    tokeninfo khi có GOOGLE_CLIENT_ID (xem app/routers/auth_users.py);
    chưa cấu hình thì production trả 503, dev/test giữ hành vi MOCK cũ
    (google_id = "google:" + idToken — chỉ dùng cho demo)."""

    id_token: str
    email: str | None = None
    display_name: str | None = None


class LogoutRequest(CamelModel):
    refresh_token: str | None = None


class RefreshRequest(CamelModel):
    refresh_token: str


class AuthResponse(CamelModel):
    access_token: str
    refresh_token: str
    user: "UserOut"


class AccessTokenResponse(CamelModel):
    access_token: str


# ---------------------------------------------------------------- users
class UserOut(CamelModel):
    model_config = ConfigDict(from_attributes=True, populate_by_name=True)

    id: str
    email: str | None = None
    username: str
    display_name: str
    avatar_url: str | None = None
    bio: str | None = None
    birth_year: int | None = None
    referral_code: str | None = None
    referred_by: str | None = None
    is_pro: bool = False
    # Vai trò toàn app: "user" / "admin" (admin chỉ demo — sửa mô tả + ảnh
    # địa điểm). Mặc định "user" khi server cũ chưa trả field này.
    role: str = "user"
    pro_until: datetime | None = None
    created_at: datetime | None = None


class UserProfileOut(UserOut):
    """Hồ sơ /me kèm thống kê (THIẾT KẾ CỦA NHÓM — thiết kế API).

    Số liệu đếm phòng thủ: bảng trips/checkins/reviews thuộc cụm khác,
    chưa có bảng thì trả 0.
    """

    trip_count: int = 0
    checkin_count: int = 0
    review_count: int = 0


class UserUpdate(CamelModel):
    display_name: str | None = None
    bio: str | None = None
    avatar_url: str | None = None


class BirthYearUpdate(CamelModel):
    birth_year: int = Field(ge=1900, le=2100)


class UserSettingsOut(CamelModel):
    model_config = ConfigDict(from_attributes=True, populate_by_name=True)

    user_id: str
    language: str = "vi"
    currency: str = "VND"
    theme: str = "system"
    notifications_enabled: bool = True
    auto_translate: bool = True
    country: str = "Việt Nam"


class UserSettingsUpdate(CamelModel):
    language: str | None = None
    currency: str | None = None
    theme: str | None = None
    notifications_enabled: bool | None = None
    auto_translate: bool | None = None
    country: str | None = None


class BlockCreate(CamelModel):
    user_id: str


class BlockOut(CamelModel):
    model_config = ConfigDict(from_attributes=True, populate_by_name=True)

    id: str
    blocker_id: str
    blocked_id: str
    created_at: datetime | None = None


class TopActiveUserOut(CamelModel):
    user: UserOut
    checkin_count: int = 0


# ---------------------------------------------------------------- consents
class ConsentOut(CamelModel):
    model_config = ConfigDict(from_attributes=True, populate_by_name=True)

    id: str
    title: str
    description: str | None = None
    version: str = "1.0"
    created_at: datetime | None = None


class ConsentAccept(CamelModel):
    consent_id: str
    accepted: bool


class ConsentStateOut(CamelModel):
    model_config = ConfigDict(from_attributes=True, populate_by_name=True)

    id: str
    user_id: str
    consent_id: str
    accepted: bool
    created_at: datetime | None = None
    updated_at: datetime | None = None


# AuthResponse tham chiếu UserOut (định nghĩa sau) — xây dựng để resolve forward ref.
AuthResponse.model_rebuild()
