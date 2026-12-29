"""Ví sao + ví AI credits — đặt ở phần dùng chung vì nhiều module cùng dùng
(trip trừ sao, check-in cộng sao, AI trip trừ credits, /me/* đọc ví).

amount: số nguyên, dương = cộng, âm = trừ. Tiền tệ mặc định VND;
mọi số tiền trong hệ thống lưu bằng số nguyên VND (amount_minor).
"""
from sqlalchemy import Column, DateTime, Integer, String
from sqlalchemy.sql import func

from app.database import Base
from app.user_model import new_uuid


class StarWallet(Base):
    __tablename__ = "star_wallets"

    user_id = Column(String, primary_key=True)
    balance = Column(Integer, default=0, nullable=False)
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())


class StarTransaction(Base):
    __tablename__ = "star_transactions"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, index=True, nullable=False)
    amount = Column(Integer, nullable=False)
    reason = Column(String, nullable=False, default="")
    ref_type = Column(String, nullable=True)
    ref_id = Column(String, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class AiCreditWallet(Base):
    __tablename__ = "ai_credit_wallets"

    user_id = Column(String, primary_key=True)
    balance = Column(Integer, default=0, nullable=False)
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())


class AiCreditTransaction(Base):
    __tablename__ = "ai_credit_transactions"

    id = Column(String, primary_key=True, default=new_uuid)
    user_id = Column(String, index=True, nullable=False)
    amount = Column(Integer, nullable=False)
    reason = Column(String, nullable=False, default="")
    ref_type = Column(String, nullable=True)
    ref_id = Column(String, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
