import hmac
from typing import List, Optional
from fastapi import APIRouter, Depends, Header, HTTPException, Query, status
from sqlmodel import Session
from app.core.config import settings
from app.core.database import get_session
from app.core.security import get_current_user_optional
from app.models.schemas import (
    ReportAdminItem,
    ReportRequest,
    ReportResponse,
    ReportReviewUpdateRequest,
)
from app.services.report_service import ReportService

report_router = APIRouter(prefix="/reports", tags=["Safety & Content Moderation"])


def require_support_staff(
    x_support_admin_token: Optional[str] = Header(default=None, alias="X-Support-Admin-Token"),
) -> None:
    """
    Verifies that the caller is an authorized support staff member before accessing,
    triaging, or deleting user-submitted AI issue reports.
    """
    expected = settings.SUPPORT_ADMIN_TOKEN
    if not expected or not x_support_admin_token or not hmac.compare_digest(x_support_admin_token, expected):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Unauthorized: valid support staff token required.",
        )


@report_router.post("", response_model=ReportResponse)
async def submit_content_report(
    payload: ReportRequest,
    db: Session = Depends(get_session),
    user: Optional[dict] = Depends(get_current_user_optional),
):
    """
    Submits an AI issue or objectionable content report (Apple Guideline 1.2 & Google GenAI Policy).
    Allows both authenticated and guest users to submit reports with optional user-reviewed excerpts.
    """
    user_id = user["sub"] if user else None
    return ReportService.create_report(db=db, payload=payload, user_id=user_id)


@report_router.get(
    "/admin",
    response_model=List[ReportAdminItem],
    dependencies=[Depends(require_support_staff)],
)
async def list_support_reports(
    review_status: Optional[str] = Query(default=None),
    reason: Optional[str] = Query(default=None),
    limit: int = Query(default=100, ge=1, le=500),
    db: Session = Depends(get_session),
):
    """Lists submitted AI issue reports for authorized support staff triage."""
    return ReportService.list_reports(
        db=db,
        review_status=review_status,
        reason=reason,
        limit=limit,
    )


@report_router.patch(
    "/admin/{report_id}",
    response_model=ReportAdminItem,
    dependencies=[Depends(require_support_staff)],
)
async def review_support_report(
    report_id: str,
    payload: ReportReviewUpdateRequest,
    db: Session = Depends(get_session),
):
    """Updates triage status and reviewer notes for a submitted AI issue report."""
    return ReportService.update_report_review(
        db=db,
        report_id=report_id,
        review_status=payload.review_status,
        reviewer_notes=payload.reviewer_notes,
    )


@report_router.delete(
    "/admin/{report_id}",
    dependencies=[Depends(require_support_staff)],
)
async def delete_support_report(
    report_id: str,
    db: Session = Depends(get_session),
):
    """Permanently deletes a report record (supports GDPR/CCPA deletion & 90-day retention)."""
    return ReportService.delete_report(db=db, report_id=report_id)
