import enum
import uuid
from datetime import datetime, timezone
from sqlalchemy import Column, String, Text, Integer, Boolean, DateTime, Enum, ForeignKey
from sqlalchemy.orm import relationship
from app.db.session import Base

def utcnow():
    return datetime.now(timezone.utc)

def new_id():
    return str(uuid.uuid4())

class UserRole(str, enum.Enum):
    RESIDENT = "RESIDENT"
    TECHNICIAN = "TECHNICIAN"
    DISPATCHER = "DISPATCHER"
    ADMIN = "ADMIN"

class ComplaintCategory(str, enum.Enum):
    WATER_LEAKAGE = "WATER_LEAKAGE"
    SEWAGE = "SEWAGE"
    ELECTRICITY = "ELECTRICITY"
    STRUCTURAL = "STRUCTURAL"
    GARBAGE = "GARBAGE"
    OTHER = "OTHER"

class ComplaintPriority(str, enum.Enum):
    LOW = "LOW"
    MEDIUM = "MEDIUM"
    HIGH = "HIGH"
    EMERGENCY = "EMERGENCY"

class ComplaintStatus(str, enum.Enum):
    SUBMITTED = "SUBMITTED"
    TRIAGED = "TRIAGED"
    ASSIGNED = "ASSIGNED"
    IN_PROGRESS = "IN_PROGRESS"
    PENDING_PARTS = "PENDING_PARTS"
    RESOLVED = "RESOLVED"
    CLOSED = "CLOSED"
    REOPENED = "REOPENED"
    CANCELLED = "CANCELLED"

class User(Base):
    __tablename__ = "users"
    id = Column(String, primary_key=True, default=new_id)
    full_name = Column(String(120), nullable=False)
    phone = Column(String(20), unique=True, nullable=False, index=True)
    email = Column(String(160), unique=True, nullable=True, index=True)
    password_hash = Column(String, nullable=False)
    role = Column(Enum(UserRole), nullable=False, default=UserRole.RESIDENT)
    is_active = Column(Boolean, nullable=False, default=True)
    created_at = Column(DateTime(timezone=True), default=utcnow)

class Property(Base):
    __tablename__ = "properties"
    id = Column(String, primary_key=True, default=new_id)
    owner_id = Column(String, ForeignKey("users.id"), nullable=False)
    unit_number = Column(String(40), nullable=False)
    building_block = Column(String(60), nullable=True)
    address_line = Column(Text, nullable=False)

class Complaint(Base):
    __tablename__ = "complaints"
    id = Column(String, primary_key=True, default=new_id)
    ticket_code = Column(String(24), unique=True, nullable=False, index=True)
    idempotency_key = Column(String(64), unique=True, nullable=False, index=True)
    resident_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    property_id = Column(String, ForeignKey("properties.id"), nullable=False)
    assigned_tech_id = Column(String, ForeignKey("users.id"), nullable=True, index=True)

    category = Column(Enum(ComplaintCategory), nullable=False)
    priority = Column(Enum(ComplaintPriority), nullable=False, default=ComplaintPriority.MEDIUM)
    status = Column(Enum(ComplaintStatus), nullable=False, default=ComplaintStatus.SUBMITTED, index=True)
    title = Column(String(140), nullable=False)
    description = Column(Text, nullable=False)

    attachment_urls = Column(String, nullable=True, default="[]")
    sla_due_at = Column(DateTime(timezone=True), nullable=False)
    version = Column(Integer, nullable=False, default=1)
    created_at = Column(DateTime(timezone=True), default=utcnow)
    updated_at = Column(DateTime(timezone=True), default=utcnow, onupdate=utcnow)

    audit_logs = relationship("ComplaintAuditLog", back_populates="complaint", cascade="all, delete-orphan")

class ComplaintAuditLog(Base):
    __tablename__ = "complaint_audit_logs"
    id = Column(String, primary_key=True, default=new_id)
    complaint_id = Column(String, ForeignKey("complaints.id"), nullable=False, index=True)
    actor_id = Column(String, ForeignKey("users.id"), nullable=False)
    from_status = Column(Enum(ComplaintStatus), nullable=True)
    to_status = Column(Enum(ComplaintStatus), nullable=False)
    note = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), default=utcnow)

    complaint = relationship("Complaint", back_populates="audit_logs")
