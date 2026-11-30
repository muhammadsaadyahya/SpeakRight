"""Text metrics, scoring formulas and acoustic analysis (TRD §7, §10.1)."""

import numpy as np
import pytest

from app.analysis import text_metrics as tm
from app.analysis.acoustic import SR, analyse_answer
from app.providers.base import Segment, Transcript, Word
from app.scoring import formulas as f


def tx(text, words):
    ws = [Word(text=t, start=s, end=e) for t, s, e in words]
    return Transcript(text=text, words=ws, segments=[Segment(text=text, start=0, end=ws[-1].end)],
                      duration_s=ws[-1].end)


def evenly(text, wps=2.5, gap_after=None):
    """Words spoken at `wps` words/second; optional extra gaps {word_index: seconds}."""
    out, t = [], 0.0
    for i, w in enumerate(text.replace(",", "").replace(".", "").replace("?", "").split()):
        out.append((w, t, t + 0.3))
        t += 1 / wps + (gap_after or {}).get(i, 0)
    return tx(text, out)


# ---------------------------------------------------------------- text metrics
def test_punctuation_alignment_and_sentences():
    t = evenly("I fixed it. Was it slow? Yes, very slow.")
    marks = tm.align_punctuation(t)
    assert marks[2] == "." and marks[5] == "?" and marks[6] == ","
    s = tm.sentences(t, marks)
    assert [x.kind for x in s] == ["statement", "question", "statement"]


def test_pause_after_punctuation_is_natural_mid_phrase_is_not():
    t = evenly("I added an index. Then the queries got faster", gap_after={3: 1.5, 6: 1.5})
    m = tm.compute(t)
    assert m.mid_pauses == 1  # the gap after "index." is natural; after "the" it isn't


def test_hedges_repeats_and_wpm():
    t = evenly("I think maybe the the cache is kind of useful I was I was sure")
    m = tm.compute(t)
    assert [h for _, h in m.hedges] == ["i think", "maybe", "kind of"]
    assert m.repeats == 2
    assert 140 < m.wpm < 160  # 2.5 words/s ≈ 150 wpm


def test_speed_up_detected_and_fastest_window():
    words, t = [], 0.0
    for i in range(130):  # slow first, fast at the end: 2 -> 3.6 words/s over ~45 s
        rate = 2.0 if i < 40 else 3.6
        words.append((f"w{i}", t, t + 0.2))
        t += 1 / rate
    m = tm.compute(tx(" ".join(w for w, _, _ in words), words))
    assert m.duration_s >= 30 and m.speed_up and m.accel > 0.2
    assert m.fastest_window["wpm"] >= 200 and m.fastest_window["flag"]


def test_syllable_counter():
    assert tm.syllables("development") == 4
    assert tm.syllables("make") == 1
    assert tm.syllables("API") == 3
    assert tm.syllables("cache") == 1


# ---------------------------------------------------------------- formulas
@pytest.mark.parametrize("wpm,score", [(145, 100), (90, 0), (110, 50), (210, 0), (185, 50)])
def test_pace_score(wpm, score):
    assert f.pace_score(wpm) == pytest.approx(score)


def test_filler_pause_pitch_length_boundaries():
    assert f.filler_score(1) == 100 and f.filler_score(8) == 0
    assert f.pause_score(1) == 100 and f.pause_score(6) == 0
    assert f.pitch_score(1.0) == 0 and f.pitch_score(3.0) == 100 and f.pitch_score(None) is None
    assert f.length_score(75) == 100 and f.length_score(30) == 0 and f.length_score(180) == 0


def test_confidence_is_monotonic_and_uptalk_not_scored():
    base = dict(hpm=0, mpm=0, rpm=0, pace=100, accel=None, wpm_last=None, trailing_ratio=0.0,
                statements=5)
    prev = 101
    for fpm in (0, 2, 4, 6, 8, 10):
        score, _ = f.confidence(fpm=fpm, **base)
        assert score <= prev
        prev = score
    assert "uptalk" not in f.CONFIDENCE_WEIGHTS  # experimental in v1: not scored
    _, signals = f.confidence(fpm=8, **base)
    assert abs(sum(s.weight for s in signals) - 1) < 1e-9 and signals[0].name == "fillers"


def test_trailing_dropped_when_too_few_statements():
    _, signals = f.confidence(0, 0, 0, 0, 100, None, None, trailing_ratio=1.0, statements=2)
    assert "trailing" not in {s.name for s in signals}


def test_structure_and_answer_scores():
    full = {"situation": "present", "task": "present", "action": "present", "result": "present"}
    no_result = {**full, "result": "missing"}
    assert f.structure_score("behavioural", full) == pytest.approx(100)
    assert f.structure_score("behavioural", no_result) == pytest.approx(70)
    tech = {"answer_first": "present", "explains_why": "partial", "example": "missing"}
    assert f.structure_score("technical", tech) == pytest.approx(55)
    assert f.answer_score("technical", 5, 5, 5, 5, 100, 100) == pytest.approx(100)
    assert f.overall(80, 60, 40) == pytest.approx(65)


# ---------------------------------------------------------------- acoustic
def tone(freq_fn, seconds):
    t = np.arange(int(SR * seconds)) / SR
    phase = 2 * np.pi * np.cumsum(freq_fn(t)) / SR
    return (0.3 * np.sin(phase)).astype(np.float32)


def test_acoustic_steady_vs_varied_pitch():
    words = [(f"w{i}", i * 0.4, i * 0.4 + 0.3) for i in range(10)]
    t = tx("w0 w1 w2 w3 w4 w5 w6 w7 w8 w9.", words)
    steady = analyse_answer(tone(lambda x: np.full_like(x, 200.0), 4), t)
    varied = analyse_answer(tone(lambda x: 150 + 80 * np.sin(2 * np.pi * 0.5 * x), 4), t)
    assert steady["pitch"]["sd_st"] < 0.5
    assert varied["pitch"]["sd_st"] > 2.0
    assert steady["endings"]["experimental"] is True


def test_acoustic_trailing_off_is_relative():
    words = [(f"w{i}", i * 0.4, i * 0.4 + 0.3) for i in range(10)]
    t = tx("w0 w1 w2 w3 w4 w5 w6 w7 w8 w9.", words)
    y = tone(lambda x: np.full_like(x, 180.0), 4)
    fade = y.copy()
    fade[int(3.6 * SR):] *= 0.2  # last word ~14 dB quieter than the sentence
    assert analyse_answer(fade, t)["trailing"] == 1
    assert analyse_answer(y, t)["trailing"] == 0


def test_acoustic_silence_does_not_crash():
    t = tx("hello there friend.", [("hello", 0, 0.3), ("there", 0.4, 0.7), ("friend", 0.8, 1.1)])
    out = analyse_answer(np.zeros(SR * 2, dtype=np.float32), t)
    assert out["pitch"] is None


def test_speech_feedback_targets_status_and_tips():
    from app.report.speech_feedback import speech_feedback

    # ~150 wpm, no fillers/hedges: pace on target, no tip
    calm = tm.compute(evenly(" ".join(["word"] * 60), wps=2.5))
    items = {i["key"]: i for i in speech_feedback(calm, {"pitch": {"sd_st": 3.4}})}
    assert items["pace"]["status"] == "good" and items["pace"]["tip"] is None
    assert items["pace"]["target"] == "130–160 words/min"
    assert items["fillers"]["status"] == "good"
    assert items["pitch"]["status"] == "good"
    assert "trailing" not in items  # no acoustic statements: too few to judge

    # filler-heavy, flat voice, trailing off: each gets a status below good and a tip
    text = " ".join(["um so I think the index"] * 12)
    busy = tm.compute(evenly(text, wps=2.5))
    items = {i["key"]: i for i in speech_feedback(
        busy, {"pitch": {"sd_st": 1.2}, "statements": 5, "trailing": 4, "trailing_ratio": 0.8})}
    for k in ("fillers", "hedges", "pitch", "trailing"):
        assert items[k]["status"] == "work", k
        assert items[k]["tip"], k
    assert items["trailing"]["value"] == "4 of 5 statements"


def test_speaking_speed_excludes_pauses_and_fillers_and_pace_tip_says_so():
    from app.report.speech_feedback import pace_tip
    # fast bursts ("information" = 4 syllables in 0.3 s) separated by 1.5 s pauses
    words, t = [], 0.0
    for i in range(30):
        words.append(("information", t, t + 0.6))
        t += 0.6 + (1.5 if i % 3 == 2 else 0.05)
    m = tm.compute(tx(" ".join(w for w, _, _ in words), words))
    assert m.wpm < 130  # overall pace is low because of the pauses
    assert m.articulation_rate > 5.5  # but the words themselves come out fast
    tip = pace_tip(m.wpm, m.articulation_rate)
    assert tip.startswith("You talk fast") and f"{m.wpm:.0f} words a minute" in tip


def test_pool_is_total_count_over_total_time():
    a = tm.compute(evenly("uh " + " ".join(["word"] * 39), wps=2.0))  # 1 filler, ~20 s
    b = tm.compute(evenly(" ".join(["word"] * 80), wps=2.0))  # 0 fillers, ~40 s
    p = tm.pool([a, b])
    assert abs(p.speaking_min - (a.speaking_min + b.speaking_min)) < 1e-9
    assert abs(p.fpm - 1 / p.speaking_min) < 1e-9
    assert a.fpm > 2.5 and p.fpm < 1.1  # the short answer alone looks bad; pooled it's fine


def test_short_answer_pace_is_converted_to_words_per_minute():
    from app.report.speech_feedback import speech_feedback
    # 33 words spoken evenly over ~15 s at 2.2 words/s ≈ 132 words/min
    m = tm.compute(evenly(" ".join(["word"] * 33), wps=2.2))
    item = next(i for i in speech_feedback(m, None, rates=False) if i["key"] == "pace")
    assert "words/min" in item["value"] and item["status"] == "good"
    # too fast in a short answer is judged too: 4 words/s = 240 words/min
    fast = tm.compute(evenly(" ".join(["word"] * 30), wps=4.0))
    item = next(i for i in speech_feedback(fast, None, rates=False) if i["key"] == "pace")
    assert item["status"] == "work" and item["tip"]
    # fillers stay counts on short answers
    fill = next(i for i in speech_feedback(m, None, rates=False) if i["key"] == "fillers")
    assert fill["status"] == "info"
