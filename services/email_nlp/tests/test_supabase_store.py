from types import SimpleNamespace

from integration.supabase_store import SupabaseOpportunityStore


class FakeQuery:
    def __init__(self, client, table):
        self.client = client
        self.name = table
        self.filters = {}
        self.action = "select"
        self.payload = None

    def select(self, _columns):
        self.action = "select"
        return self

    def eq(self, key, value):
        self.filters[key] = value
        return self

    def limit(self, _count):
        return self

    def upsert(self, payload, **_kwargs):
        self.action, self.payload = "upsert", payload
        return self

    def insert(self, payload):
        self.action, self.payload = "insert", payload
        return self

    def execute(self):
        self.client.calls.append((self.name, self.action, self.payload, self.filters))
        if self.name == "opportunity_types":
            return SimpleNamespace(data=[{"type_id": 1}])
        if self.name == "source_emails" and self.action == "select":
            return SimpleNamespace(data=[{"source_email_id": 7}])
        if self.name == "opportunities" and self.action == "select":
            return SimpleNamespace(data=self.client.existing)
        if self.name == "opportunities" and self.action == "insert":
            return SimpleNamespace(data=[{"opportunity_id": 42}])
        if self.name == "eligibility_criteria":
            return SimpleNamespace(data=[{"eligibility_id": 8}])
        return SimpleNamespace(data=[])


class FakeSupabase:
    def __init__(self, existing=None):
        self.calls = []
        self.existing = existing or []

    def table(self, name):
        return FakeQuery(self, name)


def sample_payload():
    return {
        "opportunity": {
            "type": "Hackathon", "title": "Campus Build", "description": "Build a prototype",
            "organizer": "Example Org", "deadline": "2027-02-01", "start_date": None,
            "end_date": None, "location": None, "registration_link": "https://example.org/apply",
            "fee": 0, "team_based": True,
        },
        "eligibility": {
            "min_year": 1, "max_year": 4, "min_cgpa": None,
            "department_scope": "SPECIFIC", "eligible_departments": ["CSE"],
        },
        "source": {
            "gmail_message_id": "gmail-123", "message_id_header": "<unique@example.org>",
            "sender_email": "events@example.org", "subject": "Campus Build",
            "received_at": "2026-11-20T10:00:00+00:00",
        },
    }


def test_saves_opportunity_as_draft_with_source_and_eligibility():
    client = FakeSupabase()
    store = SupabaseOpportunityStore(client)

    reference = store.save_opportunity(sample_payload(), "gmail-123:1")

    assert reference == "opportunity:42"
    assert ("source_emails", "upsert") in [(c[0], c[1]) for c in client.calls]
    opportunity = next(c[2] for c in client.calls if c[0] == "opportunities" and c[1] == "insert")
    assert opportunity["source_email_id"] == 7
    assert opportunity["type_id"] == 1
    assert opportunity["attachment_id"] is None
    assert opportunity["status"] == "draft"
    criteria = next(c[2] for c in client.calls if c[0] == "eligibility_criteria")
    assert criteria["opportunity_id"] == 42
    departments = next(c[2] for c in client.calls if c[0] == "eligibility_departments")
    assert departments == [{"eligibility_id": 8, "department_code": "CSE"}]


def test_duplicate_opportunity_is_not_inserted_again():
    client = FakeSupabase(existing=[{"opportunity_id": 42}])

    reference = SupabaseOpportunityStore(client).save_opportunity(sample_payload(), "gmail-123:1")

    assert reference == "opportunity:42"
    assert not any(c[0] == "opportunities" and c[1] == "insert" for c in client.calls)


def test_event_type_is_not_written():
    payload = sample_payload()
    payload["opportunity"]["type"] = "Event"

    try:
        SupabaseOpportunityStore(FakeSupabase()).save_opportunity(payload, "gmail-123:1")
    except ValueError as error:
        assert "Only hackathons and internships" in str(error)
    else:
        raise AssertionError("Event must be rejected for this platform integration")
