"""Import tập trung mọi module model để Base.metadata biết đủ bảng.

Được app/database.py:init_db() import trước create_all. Thứ tự import không
quan trọng vì các model chỉ tham chiếu bảng khác bằng chuỗi ForeignKey.
"""
import app.auth_users_models  # noqa: F401
import app.commerce_ai_models  # noqa: F401
import app.economy_models  # noqa: F401
import app.feed_checkins_models  # noqa: F401
import app.money_models  # noqa: F401
import app.system_models  # noqa: F401
import app.trips_places_models  # noqa: F401
import app.user_model  # noqa: F401
