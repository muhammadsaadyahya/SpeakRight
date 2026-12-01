"""Technical preparation question bank (Learn -> Technical prep, owner 2026-12-01).

Modular on purpose (owner request: "easily changeable"):

  app/learn/tech/<area>/area.json      the area: title, description, modules in order (topic ids)
  app/learn/tech/<area>/<topic>.json   ONE topic: key points + 10-16 questions

To change a question, edit that topic's file. To add a topic, drop in a new file and list
its id in area.json. To reorder, change area.json. No code change needed.

Each question carries a depth (fundamentals -> intermediate -> advanced), a type
(theory / scenario / daily_life / pattern) and the points a good answer covers (the
judge checks these; feedback = "covered 3 of 4, missed X"). Question ids are stable
(q1, q2, ...) so saved mastery survives edits; never reuse an id for a different question.

Everything is validated when loaded, so a typo fails a test instead of the app.
"""

from __future__ import annotations

import json
from functools import lru_cache
from pathlib import Path
from typing import Literal

from pydantic import BaseModel, Field, model_validator

TECH_DIR = Path(__file__).parent / "tech"
Depth = Literal["fundamentals", "intermediate", "advanced"]
QType = Literal["theory", "scenario", "daily_life", "pattern"]
DEPTH_ORDER = {"fundamentals": 0, "intermediate": 1, "advanced": 2}


class TechQuestion(BaseModel):
    id: str
    depth: Depth
    type: QType
    q: str
    covers: list[str] = Field(min_length=2, max_length=7)


class TechTopic(BaseModel):
    id: str
    title: str
    lecture: str = ""  # e.g. "L11" (syllabus code), "P1" (practice), "AI-1"
    ai_specific: bool = False
    summary: str  # one line under the title in lists
    key_points: list[str] = Field(min_length=3)
    questions: list[TechQuestion] = Field(min_length=10, max_length=18)

    @model_validator(mode="after")
    def _check(self) -> "TechTopic":
        ids = [q.id for q in self.questions]
        if len(ids) != len(set(ids)):
            raise ValueError(f"{self.id}: duplicate question ids")
        depths = [DEPTH_ORDER[q.depth] for q in self.questions]
        if depths != sorted(depths):
            raise ValueError(f"{self.id}: questions must go fundamentals -> intermediate -> advanced")
        return self


class TechModule(BaseModel):
    id: str
    title: str
    ai_specific: bool = False
    topics: list[str] = Field(min_length=1)


class TechArea(BaseModel):
    id: str
    title: str
    # Shown in the app under the area title: what the area covers. No names or credits here.
    description: str
    modules: list[TechModule]


class LoadedArea(BaseModel):
    area: TechArea
    topics: dict[str, TechTopic]


def _load_area(folder: Path) -> LoadedArea:
    area = TechArea.model_validate_json((folder / "area.json").read_text(encoding="utf-8"))
    topics: dict[str, TechTopic] = {}
    for f in sorted(folder.glob("*.json")):
        if f.name == "area.json":
            continue
        t = TechTopic.model_validate_json(f.read_text(encoding="utf-8"))
        if t.id != f.stem:
            raise ValueError(f"{f.name}: id must match the file name ({t.id!r})")
        topics[t.id] = t
    listed = [tid for m in area.modules for tid in m.topics]
    missing = [tid for tid in listed if tid not in topics]
    unlisted = [tid for tid in topics if tid not in listed]
    if missing or unlisted or len(listed) != len(set(listed)):
        raise ValueError(f"{area.id}: area.json and topic files disagree "
                         f"(missing files {missing}, not listed {unlisted})")
    return LoadedArea(area=area, topics=topics)


@lru_cache(maxsize=1)
def load_all() -> dict[str, LoadedArea]:
    """All areas, keyed by area id (folders without area.json are ignored)."""
    out: dict[str, LoadedArea] = {}
    for folder in sorted(p for p in TECH_DIR.iterdir() if (p / "area.json").exists()):
        la = _load_area(folder)
        out[la.area.id] = la
    return out


def area_index() -> list[dict]:
    """Areas -> modules -> topic summaries (no questions): what the Learn list needs."""
    result = []
    for la in load_all().values():
        modules = []
        for m in la.area.modules:
            modules.append({
                "id": m.id, "title": m.title, "ai_specific": m.ai_specific,
                "topics": [_topic_summary(la.topics[tid]) for tid in m.topics],
            })
        result.append({"id": la.area.id, "title": la.area.title, "description": la.area.description,
                       "modules": modules})
    return result


def _topic_summary(t: TechTopic) -> dict:
    counts = {d: 0 for d in DEPTH_ORDER}
    for q in t.questions:
        counts[q.depth] += 1
    return {"id": t.id, "title": t.title, "lecture": t.lecture, "ai_specific": t.ai_specific,
            "summary": t.summary, "questions": len(t.questions), "depths": counts}


def get_topic(area_id: str, topic_id: str) -> TechTopic | None:
    la = load_all().get(area_id)
    return la.topics.get(topic_id) if la else None


def find_question(area_id: str, topic_id: str, question_id: str) -> TechQuestion | None:
    t = get_topic(area_id, topic_id)
    return next((q for q in t.questions if q.id == question_id), None) if t else None
