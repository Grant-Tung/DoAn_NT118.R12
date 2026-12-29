"""Model riêng module auth (auth + users + consents).

THIẾT KẾ API: shape theo thiết kế API docs/API_CONTRACT.md mục 2.46 (nhóm consents).
Bảng users / user_settings / user_blocks / refresh_tokens đã có trong
app/user_model.py — cụm này KHÔNG định nghĩa lại, chỉ dùng lại.
"""
from sqlalchemy import Boolean, Column, DateTime, ForeignKey, String, Text
from sqlalchemy.sql import func

from app.database import Base
from app.user_model import new_uuid


class Consent(Base):
    """Một điều khoản cần người dùng đồng ý (điều khoản sử dụng, riêng tư...).

    Nội dung seed trong code (xem CONSENT_SEED trong app/routers/auth_users.py)
    là nội dung MẪU — chưa phải văn bản pháp lý thật của ứng dụng.
    """

    __tablename__ = "consents"

    id = Column(String, primary_key=True)  # vd: "terms", "privacy", "location"
    title = Column(String, nullable=False, default="")
    description = Column(Text, default="")
    version = Column(String, default="1.0")
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class ConsentState(Base):
    """Trạng thái đồng ý của một user đối với một điều khoản."""

    __tablename__ = "consent_states"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, ForeignKey("users.id"), index=True, nullable=False)
    consent_id = Column(String, ForeignKey("consents.id"), index=True, nullable=False)
    accepted = Column(Boolean, default=False, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())
