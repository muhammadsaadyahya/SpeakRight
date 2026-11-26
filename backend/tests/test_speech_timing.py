"""Whisper word timestamps snapped to the phone's VAD speech regions (TRD §7.1)."""

from app.analysis import text_metrics as tm
from app.analysis.speech_timing import parse_regions, snap_to_speech, snap_words
from app.providers.base import Segment, Transcript, Word


def W(text, s, e):
    return Word(text=text, start=s, end=e)


def test_parse_regions_merges_small_dips_and_rejects_junk():
    # padded (Silero starts late): -0.15 s at the start, +0.10 s at the end
    assert parse_regions([[200, 500], [600, 900], [2000, 2500]]) == [(0.05, 1.0), (1.85, 2.6)]
    assert parse_regions([[500, 100]]) == [] and parse_regions("x") == [] and parse_regions([[1]]) == []


def test_thinking_time_before_first_word_is_removed():
    # real answer: "It" stretched over 14 s of thinking; speech starts at 14.2 s
    words = [W("It", 0.0, 14.62), W("tests", 14.62, 14.98), W("that", 14.98, 15.24)]
    out = snap_words(words, [(14.2, 15.3)])
    assert out[0].start == 14.2 and out[0].end == 14.62


def test_orphan_region_wins_for_a_word_said_then_followed_by_silence():
    # "So," said at 1.6 s, then silence; Whisper stretched it to 2.9 s where "uh" starts
    words = [W("So,", 1.62, 2.90), W("uh,", 2.90, 2.98), W("in", 2.98, 3.32)]
    out = snap_words(words, [(1.49, 2.04), (2.9, 6.2)])
    assert (out[0].start, out[0].end) == (1.62, 2.04)
    assert out[1].start - out[0].end > 0.8  # the real pause is back


def test_hidden_pause_reveals_like_as_filler():
    # "something like, [pause] uh, clustering": Whisper hid the pause inside "like,"
    words = [W("something", 17.52, 18.04), W("like,", 18.04, 19.54), W("uh,", 19.54, 20.34),
             W("clustering", 20.34, 21.0)]
    t = Transcript(text="something like, uh, clustering", words=words,
                   segments=[Segment(text="x", start=17.5, end=21.0)], duration_s=21.0)
    assert [f.word for f in tm.compute(t).fillers] == ["uh"]  # cap rule alone misses "like"
    snapped = snap_to_speech(t, [[15750, 18360], [19440, 25970]])
    assert [f.word for f in tm.compute(snapped).fillers] == ["like", "uh"]


def test_no_regions_keeps_whisper_timing():
    t = Transcript(text="hi there", words=[W("hi", 0, 0.3), W("there", 0.3, 0.6)], segments=[],
                   duration_s=0.6)
    assert snap_to_speech(t, None) == t and snap_to_speech(t, []) == t


def test_padding_catches_a_word_ending_just_before_vad_start():
    # owner's interview: "I" stretched 0-13.66 s, Silero region started at 13.664 s
    words = [W("I", 0.0, 13.66), W("don't", 13.66, 14.04)]
    out = snap_to_speech(Transcript(text="I don't", words=words, segments=[], duration_s=14.1),
                         [[13664, 14360]]).words
    assert out[0].start > 13.4  # thinking time is no longer inside "I"
