import json
import uuid
from datetime import datetime, timedelta, timezone
from fastapi import FastAPI, Depends, HTTPException, Header, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import OAuth2PasswordRequestForm
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session
from app.core.config import settings
from app.core.security import hash_password, verify_password, create_access_token, get_current_user
from app.db.session import Base, engine, get_db
from app.models.models import (
    User, UserRole, Property, Complaint, ComplaintAuditLog,
    ComplaintCategory, ComplaintPriority, ComplaintStatus
)

Base.metadata.create_all(bind=engine)

app = FastAPI(title=settings.APP_NAME, version="1.0.0")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # Fine for local dev; restrict to your domain in production
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

SLA_HOURS = {
    ComplaintPriority.EMERGENCY: 2,
    ComplaintPriority.HIGH: 8,
    ComplaintPriority.MEDIUM: 24,
    ComplaintPriority.LOW: 72,
}

ALLOWED_TRANSITIONS = {
    ComplaintStatus.SUBMITTED: {ComplaintStatus.TRIAGED, ComplaintStatus.CANCELLED},
    ComplaintStatus.TRIAGED: {ComplaintStatus.ASSIGNED, ComplaintStatus.CANCELLED},
    ComplaintStatus.ASSIGNED: {ComplaintStatus.IN_PROGRESS, ComplaintStatus.TRIAGED},
    ComplaintStatus.IN_PROGRESS: {ComplaintStatus.PENDING_PARTS, ComplaintStatus.RESOLVED},
    ComplaintStatus.PENDING_PARTS: {ComplaintStatus.IN_PROGRESS, ComplaintStatus.RESOLVED},
    ComplaintStatus.RESOLVED: {ComplaintStatus.CLOSED, ComplaintStatus.REOPENED},
    ComplaintStatus.REOPENED: {ComplaintStatus.ASSIGNED, ComplaintStatus.IN_PROGRESS},
    ComplaintStatus.CLOSED: set(),
    ComplaintStatus.CANCELLED: set(),
}

# --- Schemas ---
class RegisterIn(BaseModel):
    full_name: str = Field(min_length=2, max_length=120)
    phone: str = Field(min_length=8, max_length=20)
    email: str | None = None
    password: str = Field(min_length=8)
    role: UserRole = UserRole.RESIDENT

class PropertyIn(BaseModel):
    unit_number: str
    building_block: str | None = None
    address_line: str

class ComplaintIn(BaseModel):
    property_id: str
    category: ComplaintCategory
    priority: ComplaintPriority = ComplaintPriority.MEDIUM
    title: str = Field(min_length=1, max_length=140)
    description: str = Field(min_length=1, max_length=2000)
    attachment_urls: list[str] = []

class StatusUpdateIn(BaseModel):
    target_status: ComplaintStatus
    expected_version: int
    note: str | None = None

# --- Health ---
@app.get("/health")
def health():
    return {"status": "ok"}

# --- Auth ---
@app.post("/api/v1/auth/register", status_code=201)
def register(payload: RegisterIn, db: Session = Depends(get_db)):
    if db.query(User).filter(User.phone == payload.phone).first():
        raise HTTPException(status_code=409, detail="Phone already registered")
    user = User(
        full_name=payload.full_name,
        phone=payload.phone,
        email=payload.email,
        password_hash=hash_password(payload.password),
        role=payload.role,
    )
    db.add(user)
    db.commit()
    db.refresh(user)
    return {"id": user.id, "full_name": user.full_name, "role": user.role}

@app.post("/api/v1/auth/login")
def login(form: OAuth2PasswordRequestForm = Depends(), db: Session = Depends(get_db)):
    user = db.query(User).filter((User.phone == form.username) | (User.email == form.username)).first()
    if not user or not verify_password(form.password, user.password_hash):
        raise HTTPException(status_code=401, detail="Invalid credentials")
    return {"access_token": create_access_token(user.id, user.role.value), "token_type": "bearer", "role": user.role}

# --- Properties ---
@app.post("/api/v1/properties", status_code=201)
def add_property(payload: PropertyIn, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    prop = Property(owner_id=user.id, **payload.model_dump())
    db.add(prop)
    db.commit()
    db.refresh(prop)
    return prop

@app.get("/api/v1/properties")
def list_properties(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    q = db.query(Property)
    if user.role == UserRole.RESIDENT:
        q = q.filter(Property.owner_id == user.id)
    return q.all()

# --- Complaints ---
@app.post("/api/v1/complaints", status_code=201)
def create_complaint(
    payload: ComplaintIn,
    idempotency_key: str = Header(..., alias="Idempotency-Key"),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    existing = db.query(Complaint).filter(Complaint.idempotency_key == idempotency_key).first()
    if existing:
        return existing

    prop = db.query(Property).filter(Property.id == payload.property_id).first()
    if not prop:
        raise HTTPException(status_code=404, detail="Property not found")
    if user.role == UserRole.RESIDENT and prop.owner_id != user.id:
        raise HTTPException(status_code=403, detail="Not your property")

    ticket_code = f"CMP-2026-{uuid.uuid4().hex[:6].upper()}"
    sla_due = datetime.now(timezone.utc) + timedelta(hours=SLA_HOURS[payload.priority])

    c = Complaint(
        ticket_code=ticket_code,
        idempotency_key=idempotency_key,
        resident_id=user.id,
        property_id=prop.id,
        category=payload.category,
        priority=payload.priority,
        status=ComplaintStatus.SUBMITTED,
        title=payload.title,
        description=payload.description,
        sla_due_at=sla_due,
        attachment_urls=json.dumps(payload.attachment_urls),
    )
    db.add(c)
    db.flush()
    db.add(ComplaintAuditLog(complaint_id=c.id, actor_id=user.id, to_status=ComplaintStatus.SUBMITTED, note="Created"))
    db.commit()
    db.refresh(c)
    return c

@app.get("/api/v1/complaints")
def list_complaints(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    q = db.query(Complaint)
    if user.role == UserRole.RESIDENT:
        q = q.filter(Complaint.resident_id == user.id)
    elif user.role == UserRole.TECHNICIAN:
        q = q.filter(Complaint.assigned_tech_id == user.id)
    return q.order_by(Complaint.created_at.desc()).all()

@app.patch("/api/v1/complaints/{complaint_id}/status")
def update_status(
    complaint_id: str,
    body: StatusUpdateIn,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    c = db.query(Complaint).filter(Complaint.id == complaint_id).first()
    if not c:
        raise HTTPException(status_code=404, detail="Complaint not found")
    if c.version != body.expected_version:
        raise HTTPException(status_code=409, detail="Ticket was modified by another user. Refresh and retry.")
    if body.target_status not in ALLOWED_TRANSITIONS[c.status]:
        raise HTTPException(status_code=400, detail=f"Invalid transition {c.status} -> {body.target_status}")

    old_status = c.status
    c.status = body.target_status
    c.version += 1
    db.add(ComplaintAuditLog(
        complaint_id=c.id, actor_id=user.id, from_status=old_status, to_status=body.target_status, note=body.note
    ))
    db.commit()
    db.refresh(c)
    return c

# --- Photo Uploads ---
import os
from fastapi.staticfiles import StaticFiles
from app.api.v1 import uploads

os.makedirs("uploads", exist_ok=True)
app.mount("/uploads", StaticFiles(directory="uploads"), name="uploads")
app.include_router(uploads.router, prefix="/api/v1")
