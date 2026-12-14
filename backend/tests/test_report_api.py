from fastapi.testclient import TestClient
from sqlmodel import Session
import jwt

from app.core.config import settings
settings.LLM_PROVIDER = "mock"

from app.main import app
from app.core.database import engine, init_db
from app.models.db_models import ReportRecord

init_db()
client = TestClient(app)


def generate_test_token(user_id: str, email: str) -> str:
    payload = {
        "sub": user_id,
        "email": email,
        "role": "authenticated",
    }
    return jwt.encode(payload, settings.SUPABASE_JWT_SECRET, algorithm="HS256")


def test_genai_content_reporting():
    """
    Verifies privacy-first AI issue reporting:
    1. Minimal report with ALL optional attachments OFF sends no prompt or AI output.
    2. Inappropriate-output report with explicit user-reviewed excerpts persists them cleanly.
    3. Support staff admin endpoints require X-Support-Admin-Token and support list/review/delete.
    """
    # 1. Guest user submits minimal report with ALL optional attachments OFF
    minimal_report = {
        "reason": "inaccurate",
        "details": "Suggestion did not address the situation.",
        "affected_feature": "reframe_result",
        "app_version": "1.0.0+1",
    }
    resp = client.post("/api/v1/reports", json=minimal_report)
    assert resp.status_code == 200, f"Expected 200, got {resp.status_code}: {resp.text}"
    data = resp.json()
    assert data["status"] == "received"
    minimal_report_id = data["id"]

    # 2. Authenticated user submits inappropriate-output report with explicit editable excerpts
    user_id = "usr_reporter_777"
    token = generate_test_token(user_id=user_id, email="reporter@example.com")
    full_report = {
        "reason": "offensive",
        "details": "Response contained inappropriate phrasing.",
        "affected_feature": "reframe_result",
        "app_version": "1.0.0+1",
        "content_snippet": "User-reviewed AI excerpt.",
        "original_prompt_snippet": "User-reviewed prompt excerpt.",
        "reframe_id": "rec_12345",
    }
    auth_resp = client.post(
        "/api/v1/reports",
        json=full_report,
        headers={"Authorization": f"Bearer {token}"},
    )
    assert auth_resp.status_code == 200, f"Expected 200, got {auth_resp.status_code}: {auth_resp.text}"
    auth_report_id = auth_resp.json()["id"]

    # 3. Verify PostgreSQL DB records
    with Session(engine) as db:
        minimal_rec = db.get(ReportRecord, minimal_report_id)
        assert minimal_rec is not None
        assert minimal_rec.user_id is None
        assert minimal_rec.reason == "inaccurate"
        assert minimal_rec.affected_feature == "reframe_result"
        assert minimal_rec.app_version == "1.0.0+1"
        assert minimal_rec.content_snippet is None
        assert minimal_rec.original_prompt_snippet is None
        assert minimal_rec.review_status == "open"

        auth_rec = db.get(ReportRecord, auth_report_id)
        assert auth_rec is not None
        assert auth_rec.user_id == user_id
        assert auth_rec.reason == "offensive"
        assert auth_rec.reframe_id == "rec_12345"
        assert auth_rec.content_snippet == "User-reviewed AI excerpt."
        assert auth_rec.original_prompt_snippet == "User-reviewed prompt excerpt."

    # 4. Support staff workflow authorization checks
    unauth_list = client.get("/api/v1/reports/admin")
    assert unauth_list.status_code == 401

    bad_token_list = client.get(
        "/api/v1/reports/admin",
        headers={"X-Support-Admin-Token": "wrong-token"},
    )
    assert bad_token_list.status_code == 401

    admin_headers = {"X-Support-Admin-Token": settings.SUPPORT_ADMIN_TOKEN}
    list_resp = client.get("/api/v1/reports/admin?review_status=open", headers=admin_headers)
    assert list_resp.status_code == 200
    items = list_resp.json()
    ids = {item["id"] for item in items}
    assert minimal_report_id in ids
    assert auth_report_id in ids

    # 5. Support staff triages and resolves the report
    patch_resp = client.patch(
        f"/api/v1/reports/admin/{auth_report_id}",
        json={"review_status": "resolved", "reviewer_notes": "Reviewed and logged safety tuning."},
        headers=admin_headers,
    )
    assert patch_resp.status_code == 200
    patched = patch_resp.json()
    assert patched["review_status"] == "resolved"
    assert patched["reviewer_notes"] == "Reviewed and logged safety tuning."
    assert patched["reviewed_at"] is not None

    # 6. Support staff deletes a report (deletion request / retention cleanup)
    del_resp = client.delete(f"/api/v1/reports/admin/{minimal_report_id}", headers=admin_headers)
    assert del_resp.status_code == 200
    assert del_resp.json()["status"] == "deleted"

    with Session(engine) as db:
        assert db.get(ReportRecord, minimal_report_id) is None


if __name__ == "__main__":
    test_genai_content_reporting()
