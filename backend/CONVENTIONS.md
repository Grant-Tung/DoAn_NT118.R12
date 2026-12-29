# QUY ƯỚC VIẾT CODE — backend-full (bắt buộc cho mọi cụm)

## 1. File sở hữu (mỗi module bảng tinHỈ sửa file của mình — không đụng file cụm khác)

| Cụm | File models | File router | File schemas | File test |
|---|---|---|---|---|
| A auth+users | `app/auth_users_models.py` | `app/routers/auth_users.py` | `app/schemas_auth_users.py` | `tests/test_auth_users.py` |
| B trips+places | `app/trips_places_models.py` | `app/routers/trips_places.py` | `app/schemas_trips_places.py` | `tests/test_trips_places.py` |
| C feed+checkins | `app/feed_checkins_models.py` | `app/routers/feed_checkins.py` | `app/schemas_feed_checkins.py` | `tests/test_feed_checkins.py` |
| D money | `app/money_models.py` | `app/routers/money.py` | `app/schemas_money.py` | `tests/test_money.py` |
| E commerce+AI | `app/commerce_ai_models.py` | `app/routers/commerce_ai.py` | `app/schemas_commerce_ai.py` | `tests/test_commerce_ai.py` |
| F system | `app/system_models.py` | `app/routers/system.py` | `app/schemas_system.py` | `tests/test_system.py` |

Không sửa: `app/main.py`, `app/config.py`, `app/database.py`, `app/security.py`,
`app/deps.py`, `app/envelope.py`, `app/errors.py`, `app/user_model.py`,
`app/economy_models.py`, `app/services_stars.py`, `app/notify.py`,
`tests/conftest.py`, `tests/test_health.py`. Cần gì thêm thì ghi vào báo cáo.

> Ngoại lệ Phase 3 production (05/12/2026, commit sau): user chốt đưa backend
> lên production nên các file `app/main.py`, `app/config.py`, `app/database.py`,
> `tests/conftest.py` ĐƯỢC sửa trong đợt này để làm fail-fast SECRET_KEY, DB file
> bền vững, middleware bảo mật/rate limit, sửa lỗ hổng `POST /auth/google`
> (xem `DEPLOY.md` + `tests/test_production.py`). Quy tắc "Không sửa" ở trên vẫn
> áp dụng cho công việc theo cụm sau này — mọi thay đổi vào các file này ngoài
> Phase 3 đều phải ghi rõ lý do vào báo cáo.

## 2. Import dùng chung (đã có sẵn trong skeleton)

```python
from app.database import Base, get_db
from app.deps import get_current_user, get_current_user_optional, pagination
from app.envelope import ok, page
from app.user_model import User, UserSettings, UserBlock, RefreshToken
from app.economy_models import StarWallet, StarTransaction, AiCreditWallet, AiCreditTransaction
from app.services_stars import (
    award_stars, deduct_stars, get_star_balance,
    deduct_ai_credits, get_ai_credit_balance, checkin_stars_for,
)
from app.notify import notify  # phòng thủ: tự no-op nếu module notifications chưa có
from app.config import settings
```

## 3. Router

- Mỗi file router xuất đúng 1 biến `router = APIRouter(prefix="/v1/api/<nhóm>", tags=["<nhóm>"])`.
  Nhóm nào có nhiều prefix con (vd: trips + places) thì tạo nhiều APIRouter trong
  cùng file và xuất thêm biến `routers = [router_trips, router_places, ...]`.
- Path trong router KHÔNG lặp lại `/v1/api` (đã có trong prefix).
- Endpoint cần đăng nhập: `current_user: User = Depends(get_current_user)`.
  Endpoint công khai (`/public/*`, `/health`): không gắn dependency auth.
- Mọi response thành công trả về `ok(data)` hoặc `page(items, total, skip, limit)`
  (xem `app/envelope.py`). KHÔNG trả Pydantic model trần, KHÔNG tự bịa envelope khác.
- Lỗi: `raise HTTPException(status_code=..., detail="...tiếng Việt...")`.
  401 chưa đăng nhập, 403 không có quyền, 404 không tìm thấy, 402 không đủ sao/credits.

## 4. Models (SQLAlchemy)

- Class kế thừa `Base`, `__tablename__` dạng snake_case số nhiều (vd: `trips`).
- `id = Column(String, primary_key=True, default=new_uuid)` — import `new_uuid`
  từ `app.user_model`. id là chuỗi UUID hex, KHÔNG dùng số tự tăng.
- Thời gian: `created_at = Column(DateTime(timezone=True), server_default=func.now())`,
  `updated_at = Column(DateTime(timezone=True), onupdate=func.now())`.
- Khóa ngoại sang bảng cụm khác: CHỈ dùng chuỗi `ForeignKey("ten_bang.id")`,
  KHÔNG import model của cụm khác, KHÔNG dùng `relationship()` sang cụm khác.
  (relationship trong nội bộ cụm thì được.)
- Tiền: số nguyên VND (VD: `amount_minor = Column(Integer)`). Không dùng float cho tiền.
- KHÔNG định nghĩa lại bảng đã có: `users`, `user_settings`, `user_blocks`,
  `refresh_tokens`, `star_wallets`, `star_transactions`, `ai_credit_wallets`,
  `ai_credit_transactions` đã có sẵn trong skeleton.

## 5. Schemas (Pydantic v2)

- Request/response schema đặt trong file schemas của cụm, tên rõ ràng
  (`TripCreate`, `TripOut`, ...). Response schema dùng `model_config = ConfigDict(from_attributes=True)`.
- Datetime response: để Pydantic tự serialize (ISO 8601 UTC).
- Không dùng `EmailStr` (tránh thêm dependency) — validate email bằng str + kiểm tra "@" đơn giản.

## 6. Những điều CẤM (theo thiết kế API + rà soát)

- KHÔNG dùng "+10 sao" cho check-in (10 sao là phí mở trip mới). Thưởng check-in
  dùng `checkin_stars_for(photo_source, location_verified)` trong `services_stars.py`
  (bảng MẶC ĐỊNH DEMO đã ghi rõ) + giới hạn 50 sao/ngày (hàm `award_stars` đã lo).
  Hạn mức chỉ tính sao KIẾM được — giao dịch tặng lúc đăng ký
  (reason="starter") KHÔNG tính vào hạn mức (xem `_earned_today`;
  test hồi quy trong `tests/test_health.py`).
- KHÔNG dùng "trừ 10 AI credits". Chi phí AI trip lấy từ
  `settings.AI_TRIP_CREDIT_COST` (mặc định 1, MẶC ĐỊNH DEMO).
- KHÔNG tạo endpoint `/saved-places/toggle` (tên do MVP tự đặt). Dùng đúng
  `/saved-places` (POST lưu) + `/saved-places/remove` (POST bỏ lưu) theo thiết kế API.
- KHÔNG hardcode base URL. KHÔNG key/token thật nào (Goong/Weather/AI đều mock
  dữ liệu xác định, ghi rõ MOCK trong response/code).
- KHÔNG implement các chuỗi bị cắt trong binary (`/authr`, `/saved-placesr`, ...).
- Tạo trip mới: trừ 10 sao qua `deduct_stars(...)`; không đủ sao → 402.
  Tài khoản mới đã được tặng STARTER_STARS khi đăng ký (module auth lo việc này).

## 7. Test (pytest — bắt buộc)

- File test của cụm import router + models của chính cụm mình, dùng fixture
  `db`, `make_user`, `auth_headers` và helper `build_client(router, db)` từ
  `tests/conftest.py`. Ví dụ mẫu trong mỗi file test:
  ```python
  import pytest
  from tests.conftest import build_client
  from app.routers.auth_users import router
  import app.auth_users_models  # noqa: F401 — đăng ký bảng

  @pytest.fixture()
  def client(db):
      return build_client(router, db)
  ```
- Mỗi endpoint phải có ít nhất 1 test đường hạnh phúc + 1 test lỗi
  (401 khi không có token / 404 khi id không tồn tại / 422 khi thiếu field).
- Test phải pass khi chạy riêng: `venv/bin/pytest tests/test_<cụm>.py -q`.
- Không test nào được chạm tới DB file thật hay mạng ngoài.

## 8. Báo cáo khi xong (trả về cho điều phối viên)

- Số endpoint đã implement (liệt kê method + path).
- Số test pass/fail (`pytest tests/test_<cụm>.py -q`).
- Chỗ nào lệch khỏi thiết kế API (ghi rõ lý do + ghi THIẾT KẾ API trong code).
- Chỗ nào cần cụm khác / bước tích hợp (vd: model nào còn thiếu).
