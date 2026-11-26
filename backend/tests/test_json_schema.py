from app.engine.models import OpeningReply, TurnReply
from app.providers.json_schema import strict_schema


def test_turn_reply_schema_is_strict():
    s = strict_schema(TurnReply)
    assert s["type"] == "object" and s["additionalProperties"] is False
    assert set(s["required"]) == {"answered_the_question", "assessment", "unclear_term", "action", "message", "question_type"}
    assert s["properties"]["action"]["enum"] == ["follow_up", "next_question"]
    assert "title" not in s and "title" not in s["properties"]["message"]


def test_opening_schema():
    s = strict_schema(OpeningReply)
    assert set(s["required"]) == {"message", "question_type"}
