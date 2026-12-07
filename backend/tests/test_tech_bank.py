"""Technical prep bank + judge (Learn > Technical prep). FakeLlm: no network, no keys."""

import pytest
from fastapi.testclient import TestClient

from app.learn import tech_bank
from app.learn.tech_judge import PointCheck, TechCheck, check_answer, coverage, rating
from app.main import create_app
from app.providers.fakes import FakeLlm
from app.providers.fallback import FallbackLlm


def test_every_area_loads_and_is_consistent():
    areas = tech_bank.load_all()  # raises on any bad file
    assert set(areas) == {"aiml", "backend", "frontend", "oop", "lld", "db", "os"}
    for la in areas.values():
        for t in la.topics.values():
            assert 10 <= len(t.questions) <= 18, t.id
            # every topic mixes question types and reaches advanced depth
            assert {q.depth for q in t.questions} == {"fundamentals", "intermediate", "advanced"}, t.id
            assert any(q.type == "daily_life" for q in t.questions), f"{t.id}: no daily-life question"


def test_index_has_no_questions_but_counts_them():
    idx = tech_bank.area_index()
    t = idx[0]["modules"][0]["topics"][0]
    assert "questions" in t and isinstance(t["questions"], int)
    assert sum(t["depths"].values()) == t["questions"]


def test_coverage_and_rating():
    pts = [PointCheck(covered="yes", note=""), PointCheck(covered="partly", note=""),
           PointCheck(covered="no", note=""), PointCheck(covered="yes", note="")]
    assert coverage(pts) == 0.62
    assert rating(0.62, 0) == "good"
    assert rating(0.9, 0) == "strong"
    assert rating(0.9, 1) == "good"  # a wrong statement caps it
    assert rating(0.3, 0) == "weak"


@pytest.mark.anyio
async def test_check_answer_pads_missing_points():
    t = tech_bank.get_topic("db", "db_indexing")
    q = t.questions[0]
    fake = FakeLlm([TechCheck(points=[PointCheck(covered="yes", note="said lookup")], mistakes=[],
                              feedback="Good start.", model_answer="An index is...")])
    out = await check_answer(FallbackLlm(fake, None), t, q, "an index makes lookups fast")
    assert out["total"] == len(q.covers)
    assert out["covered"] == 1 and out["rating"] == "weak"
    assert out["points"][1]["covered"] == "no"


def test_api_browse(settings):
    c = TestClient(create_app(settings))
    areas = c.get("/v1/tech/areas").json()["areas"]
    assert "db" in {a["id"] for a in areas}
    t = c.get("/v1/tech/topics/db/db_indexing").json()
    assert t["id"] == "db_indexing" and t["questions"][0]["covers"]
    assert c.get("/v1/tech/topics/db/nope").status_code == 404
    assert c.get("/v1/tech/topics/not_an_area/nope").status_code == 404
