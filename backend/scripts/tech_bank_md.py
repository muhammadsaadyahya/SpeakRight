"""Write docs/tech_prep/<area>.md from the topic JSON files, for reading and review.

The JSON files in app/learn/tech/ are the source of truth; this Markdown is generated.
Edit a question in its topic file, then re-run:

    .venv/Scripts/python scripts/tech_bank_md.py
"""

from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from app.learn.tech_bank import load_all  # noqa: E402

OUT = Path(__file__).resolve().parents[2] / "docs" / "tech_prep"
TYPE = {"theory": "Theory", "scenario": "Scenario", "daily_life": "Daily life", "pattern": "Pattern"}


def area_md(area_id: str) -> str:
    la = load_all()[area_id]
    n_q = sum(len(t.questions) for t in la.topics.values())
    lines = [f"# Technical prep: {la.area.title}", "",
             f"_Generated from `backend/app/learn/tech/{area_id}/` (edit the JSON, then re-run "
             f"`scripts/tech_bank_md.py`)._", "",
             f"Source: {la.area.source}", "",
             f"{len(la.topics)} topics, {n_q} questions. Each question: depth, type, and the points "
             f"a good answer covers (the judge's checklist).", "", "## Contents", ""]
    for m in la.area.modules:
        tag = " **[AI-specific]**" if m.ai_specific else ""
        lines.append(f"- **{m.title}**{tag}: " + ", ".join(
            f"{la.topics[t].lecture} {la.topics[t].title}" for t in m.topics))
    for m in la.area.modules:
        tag = " [AI-specific]" if m.ai_specific else ""
        lines += ["", "---", "", f"## {m.title}{tag}"]
        for tid in m.topics:
            t = la.topics[tid]
            lines += ["", f"### {t.lecture} · {t.title}", "", f"_{t.summary}_  ", f"File: `{tid}.json`", "",
                      "**Key points**", ""]
            lines += [f"- {k}" for k in t.key_points]
            lines += ["", "| # | Depth | Type | Question | A good answer covers |", "|---|---|---|---|---|"]
            for i, q in enumerate(t.questions, 1):
                covers = "; ".join(q.covers).replace("|", "/")
                lines.append(f"| {i} | {q.depth.title()} | {TYPE[q.type]} | {q.q.replace('|', '/')} | {covers} |")
    return "\n".join(lines) + "\n"


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for area_id in load_all():
        p = OUT / f"{area_id}.md"
        p.write_text(area_md(area_id), encoding="utf-8")
        print("wrote", p)


if __name__ == "__main__":
    main()
