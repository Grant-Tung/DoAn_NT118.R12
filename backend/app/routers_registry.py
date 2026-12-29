"""Đăng ký toàn bộ router của 6 cụm vào app chính (app/main.py import ROUTERS).

Mỗi cụm xuất `routers` (list APIRouter); riêng module auth chỉ xuất 1 `router`.
"""
from app.routers.auth_users import router as _auth_users_router
from app.routers.commerce_ai import routers as _commerce_ai_routers
from app.routers.feed_checkins import routers as _feed_checkins_routers
from app.routers.money import routers as _money_routers
from app.routers.system import routers as _system_routers
from app.routers.trips_places import routers as _trips_places_routers

ROUTERS = (
    [_auth_users_router]
    + _trips_places_routers
    + _feed_checkins_routers
    + _money_routers
    + _commerce_ai_routers
    + _system_routers
)
