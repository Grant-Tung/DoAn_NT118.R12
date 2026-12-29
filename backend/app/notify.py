"""Tạo thông báo cho user khác — helper phòng thủ.

Các module khác (trip, check-in...) gọi notify() để báo cho thành viên liên quan.
Nếu module notifications (cụm system) chưa tồn tại / chưa import được thì
lặng lẽ bỏ qua (không làm hỏng luồng chính). Caller là người commit.
"""
from app.database import Base  # noqa: F401  (giữ Base import để type checker yên)


def notify(db, user_id: str, type_: str, title: str, body: str = "",
           ref_type: str | None = None, ref_id: str | None = None):
    try:
        from app.system_models import Notification
    except Exception:
        return None
    item = Notification(
        user_id=user_id, type=type_, title=title, body=body,
        ref_type=ref_type, ref_id=ref_id, is_read=False,
    )
    db.add(item)
    db.flush()
    return item
