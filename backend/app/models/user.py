from __future__ import annotations

"""User models."""
from sqlalchemy import Column, String, Integer, SmallInteger, Boolean, Date, Time, TIMESTAMP, Text, JSON
from sqlalchemy.orm import relationship
import uuid
from app.db.database import Base


def _new_user_id() -> str:
    return str(uuid.uuid4())


class User(Base):
    __tablename__ = "users"
    # 注册接口返回的是 ``user_`` + 12 位十六进制字符串，不是 UUID 对象。
    # 用 VARCHAR 才能在 SQLite 与 PostgreSQL 上同时接受这种主键。
    id = Column(String(64), primary_key=True, default=_new_user_id)
    phone = Column(String(20), unique=True)
    email = Column(String(255), unique=True)
    nickname = Column(String(50))
    avatar_url = Column(String(500))
    gender = Column(SmallInteger, default=0)
    birth_date = Column(Date)
    province = Column(String(50))
    city = Column(String(50))
    constitution_type = Column(String(20))
    constitution_tested_at = Column(TIMESTAMP)
    constitution_scores = Column(JSON, default={})
    membership_level = Column(SmallInteger, default=0)
    membership_expires_at = Column(TIMESTAMP)
    membership_auto_renew = Column(Boolean, default=False)
    consecutive_days = Column(Integer, default=0)
    total_points = Column(Integer, default=0)
    user_level = Column(SmallInteger, default=1)
    notification_enabled = Column(Boolean, default=True)
    notification_settings = Column(JSON, default={})
    preferred_wake_time = Column(Time, default="07:00")
    preferred_sleep_time = Column(Time, default="22:30")
    created_at = Column(TIMESTAMP, default=lambda: __import__("datetime").datetime.now())
    updated_at = Column(TIMESTAMP, default=lambda: datetime.datetime.now(), onupdate=lambda: datetime.datetime.now())
    last_login_at = Column(TIMESTAMP)
    is_active = Column(Boolean, default=True)
    is_deleted = Column(Boolean, default=False)


class UserAuth(Base):
    __tablename__ = "user_auth"
    id = Column(String(64), primary_key=True, default=_new_user_id)
    user_id = Column(String(64))
    auth_type = Column(String(20), nullable=False)
    auth_identifier = Column(String(255), nullable=False)
    auth_credential = Column(Text)
    created_at = Column(TIMESTAMP, default=lambda: datetime.datetime.now())


class FamilyMember(Base):
    __tablename__ = "family_members"
    id = Column(String(64), primary_key=True, default=_new_user_id)
    owner_id = Column(String(64))
    member_id = Column(String(64))
    relationship = Column(String(20))
    nickname = Column(String(50))
    created_at = Column(TIMESTAMP, default=lambda: datetime.datetime.now())


class UserDevice(Base):
    __tablename__ = "user_devices"
    id = Column(String(64), primary_key=True, default=_new_user_id)
    user_id = Column(String(64))
    device_id = Column(String(255), nullable=False)
    device_type = Column(String(20))
    device_model = Column(String(100))
    push_token = Column(String(500))
    app_version = Column(String(20))
    os_version = Column(String(20))
    last_active_at = Column(TIMESTAMP, default=lambda: datetime.datetime.now())
    created_at = Column(TIMESTAMP, default=lambda: datetime.datetime.now())


import datetime
