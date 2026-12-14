from datetime import datetime, timezone
from typing import List, Optional
from fastapi import HTTPException, status
from sqlmodel import Session, select
from app.models.db_models import User, ReportRecord
from app.models.schemas import ReportAdminItem, ReportRequest, ReportResponse

VALID_REVIEW_STATUSES = {"open", "in_review", "resolved", "dismissed"}


class ReportService:
    """
    Business Service Layer for Privacy-First GenAI Issue & Objectionable Content Reporting.
    Encapsulates receiving, persisting, reviewing, and deleting flagged AI reports
    (Apple Guideline 1.2 & Google Play AI-Generated Content Policy).

    Privacy Guardrail: Report contents (`content_snippet`, `original_prompt_snippet`,
    `details`) are NEVER logged to stdout, general analytics, or crash logs.
    """

    @staticmethod
    def _to_admin_item(record: ReportRecord) -> ReportAdminItem:
        return ReportAdminItem(
            id=record.id or "",
            user_id=record.user_id,
            reframe_id=record.reframe_id,
            reason=record.reason,
            details=record.details,
            affected_feature=record.affected_feature,
            app_version=record.app_version,
            content_snippet=record.content_snippet,
            original_prompt_snippet=record.original_prompt_snippet,
            review_status=record.review_status,
            reviewer_notes=record.reviewer_notes,
            reviewed_at=record.reviewed_at.isoformat() if record.reviewed_at else None,
            created_at=record.created_at.isoformat(),
        )

    @staticmethod
    def create_report(
        db: Session,
        payload: ReportRequest,
        user_id: Optional[str] = None,
    ) -> ReportResponse:
        """
        Persists an AI issue or objectionable content report submitted by an
        authenticated or guest user. Optional content excerpts remain NULL unless
        explicitly provided by the user.
        """
        if user_id:
            # Auto-provision user if not already in PostgreSQL to satisfy foreign key
            existing_user = db.get(User, user_id)
            if not existing_user:
                db.add(User(id=user_id, email=f"{user_id}@example.com", auth_provider="supabase"))
                db.commit()

        cleaned_snippet = (
            payload.content_snippet.strip()
            if payload.content_snippet and payload.content_snippet.strip()
            else None
        )
        cleaned_prompt = (
            payload.original_prompt_snippet.strip()
            if payload.original_prompt_snippet and payload.original_prompt_snippet.strip()
            else None
        )
        cleaned_details = (
            payload.details.strip()
            if payload.details and payload.details.strip()
            else None
        )

        record = ReportRecord(
            user_id=user_id,
            reframe_id=payload.reframe_id,
            content_snippet=cleaned_snippet,
            original_prompt_snippet=cleaned_prompt,
            affected_feature=payload.affected_feature.strip() or "reframe",
            app_version=payload.app_version.strip() or "1.0.0+1",
            reason=payload.reason.strip(),
            details=cleaned_details,
            review_status="open",
        )
        db.add(record)
        db.commit()
        db.refresh(record)

        report_id = record.id if record.id is not None else ""
        return ReportResponse(
            id=report_id,
            status="received",
            message="Report submitted successfully for safety review.",
        )

    @staticmethod
    def list_reports(
        db: Session,
        review_status: Optional[str] = None,
        reason: Optional[str] = None,
        limit: int = 100,
    ) -> List[ReportAdminItem]:
        """Returns reports for authorized support staff review, newest first."""
        stmt = select(ReportRecord)
        if review_status:
            stmt = stmt.where(ReportRecord.review_status == review_status)
        if reason:
            stmt = stmt.where(ReportRecord.reason == reason)
        stmt = stmt.order_by(ReportRecord.created_at.desc()).limit(min(max(limit, 1), 500))  # type: ignore[union-attr]
        records = db.exec(stmt).all()
        return [ReportService._to_admin_item(r) for r in records]

    @staticmethod
    def update_report_review(
        db: Session,
        report_id: str,
        review_status: str,
        reviewer_notes: Optional[str] = None,
    ) -> ReportAdminItem:
        """Updates the triage status and internal notes for a support report."""
        if review_status not in VALID_REVIEW_STATUSES:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Invalid review_status. Must be one of: {', '.join(sorted(VALID_REVIEW_STATUSES))}",
            )

        record = db.get(ReportRecord, report_id)
        if not record:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Report not found.",
            )

        record.review_status = review_status
        if reviewer_notes is not None:
            record.reviewer_notes = reviewer_notes.strip() or None
        record.reviewed_at = datetime.now(timezone.utc)
        db.add(record)
        db.commit()
        db.refresh(record)
        return ReportService._to_admin_item(record)

    @staticmethod
    def delete_report(db: Session, report_id: str) -> dict:
        """Permanently deletes a report record for deletion requests or retention purge."""
        record = db.get(ReportRecord, report_id)
        if not record:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Report not found.",
            )
        db.delete(record)
        db.commit()
        return {"status": "deleted", "id": report_id}
