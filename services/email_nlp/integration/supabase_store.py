"""Write a validated opportunity JSON record to the existing Supabase schema."""

from typing import Any

from config import settings


class SupabaseOpportunityStore:
    """Map one opportunity payload to the existing opportunity-related tables."""

    def __init__(self, client: Any):
        self.client = client

    @classmethod
    def from_environment(cls) -> "SupabaseOpportunityStore":
        if not settings.SUPABASE_URL or not settings.SUPABASE_SECRET_KEY:
            raise RuntimeError("Supabase server credentials are not configured.")
        from supabase import create_client

        return cls(create_client(settings.SUPABASE_URL, settings.SUPABASE_SECRET_KEY))

    @staticmethod
    def _first(response: Any) -> dict[str, Any] | None:
        rows = getattr(response, "data", None) or []
        return rows[0] if rows else None

    def _lookup_type_id(self, type_name: str) -> Any:
        response = (
            self.client.table("opportunity_types")
            .select("type_id")
            .eq("type_name", type_name)
            .limit(1)
            .execute()
        )
        row = self._first(response)
        if row is None:
            raise ValueError("Opportunity type is not configured in Supabase.")
        return row["type_id"]

    def _source_email_id(self, source: dict[str, Any]) -> Any:
        identifier = source.get("message_id_header") or source.get("gmail_message_id")
        if not identifier:
            raise ValueError("The source email has no stable message identifier.")

        # The unique message_identifier constraint makes repeated source writes safe.
        source_row = {
            "message_identifier": identifier,
            "sender_email": source.get("sender_email"),
            "subject": source.get("subject"),
            "email_body": source.get("email_body"),
            "received_at": source.get("received_at"),
        }
        (
            self.client.table("source_emails")
            .upsert(source_row, on_conflict="message_identifier", ignore_duplicates=True)
            .execute()
        )
        response = (
            self.client.table("source_emails")
            .select("source_email_id")
            .eq("message_identifier", identifier)
            .limit(1)
            .execute()
        )
        row = self._first(response)
        if row is None:
            raise RuntimeError("Supabase did not return the source email row.")
        return row["source_email_id"]

    def _save_eligibility(self, opportunity_id: Any, eligibility: dict[str, Any]) -> None:
        fields = ("min_year", "max_year", "min_cgpa", "department_scope")
        if not any(eligibility.get(field) is not None for field in fields) and not eligibility.get("eligible_departments"):
            return

        criteria = {field: eligibility.get(field) for field in fields}
        criteria["opportunity_id"] = opportunity_id
        criteria_response = (
            self.client.table("eligibility_criteria")
            .upsert(criteria, on_conflict="opportunity_id", ignore_duplicates=True)
            .execute()
        )
        criteria_lookup = (
            self.client.table("eligibility_criteria")
            .select("eligibility_id")
            .eq("opportunity_id", opportunity_id)
            .limit(1)
            .execute()
        )
        criteria_row = self._first(criteria_lookup) or self._first(criteria_response)
        if criteria_row is None:
            raise RuntimeError("Supabase did not return the eligibility row.")

        departments = eligibility.get("eligible_departments") or []
        if departments:
            rows = [
                {"eligibility_id": criteria_row["eligibility_id"], "department_code": code}
                for code in departments
            ]
            self.client.table("eligibility_departments").upsert(
                rows,
                on_conflict="eligibility_id,department_code",
                ignore_duplicates=True,
            ).execute()

    def save_opportunity(self, payload: dict[str, Any], idempotency_key: str) -> str:
        """Create a draft opportunity and its source/eligibility references."""
        opportunity = payload["opportunity"]
        source = payload.get("source", {})
        type_name = opportunity.get("type")
        if type_name not in {"Hackathon", "Internship"}:
            raise ValueError("Only hackathons and internships are accepted.")
        if not opportunity.get("title"):
            raise ValueError("Opportunity title is required.")

        type_id = self._lookup_type_id(type_name)
        source_email_id = self._source_email_id(source)

        duplicate_response = (
            self.client.table("opportunities")
            .select("opportunity_id")
            .eq("source_email_id", source_email_id)
            .eq("type_id", type_id)
            .eq("title", opportunity["title"])
            .limit(1)
            .execute()
        )
        duplicate = self._first(duplicate_response)
        if duplicate:
            self._save_eligibility(duplicate["opportunity_id"], payload.get("eligibility", {}))
            return f"opportunity:{duplicate['opportunity_id']}"

        columns = (
            "title", "description", "organizer", "deadline", "start_date", "end_date",
            "location", "registration_link", "fee", "team_based",
        )
        opportunity_row = {column: opportunity.get(column) for column in columns}
        opportunity_row.update({
            "type_id": type_id,
            "source_email_id": source_email_id,
            # Attachment persistence is intentionally deferred; this FK remains nullable.
            "attachment_id": None,
            # NLP never publishes records automatically.
            "status": "draft",
        })
        inserted = self._first(
            self.client.table("opportunities").insert(opportunity_row).execute()
        )
        if inserted is None:
            raise RuntimeError("Supabase did not return the inserted opportunity.")

        self._save_eligibility(inserted["opportunity_id"], payload.get("eligibility", {}))
        return f"opportunity:{inserted['opportunity_id']}"
