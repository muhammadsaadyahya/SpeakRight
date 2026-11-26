from app.analysis.text_metrics import find_fillers
from app.providers.base import Segment, Word


def words(*items):
    return [Word(text=t, start=s, end=e) for t, s, e in items]


def test_basic_fillers_and_stretched_spellings():
    ws = words(("Um,", 0, 0.2), ("so", 0.3, 0.4), ("uhh", 0.5, 0.7), ("Hmm.", 0.8, 1.0),
               ("erm", 1.1, 1.2), ("ummmm", 1.3, 1.6), ("index", 1.7, 2.0))
    assert [f.word for f in find_fillers(ws)] == ["um", "uhh", "hmm", "erm", "ummmm"]


def test_like_as_verb_is_not_a_filler():
    ws = words(("I", 0, 0.1), ("like", 0.1, 0.3), ("Python", 0.35, 0.8))
    assert find_fillers(ws) == []


def test_like_followed_by_pause_is_a_filler():
    ws = words(("it", 0, 0.1), ("was", 0.1, 0.2), ("like", 0.2, 0.4), ("slow", 0.9, 1.2))
    assert [f.word for f in find_fillers(ws)] == ["like"]


def test_like_starting_a_segment_is_a_filler():
    ws = words(("done.", 0, 0.4), ("Like", 0.5, 0.7), ("we", 0.72, 0.8), ("shipped", 0.8, 1.2))
    segs = [Segment(text="done.", start=0, end=0.4), Segment(text="Like we shipped", start=0.5, end=1.2)]
    assert [f.index for f in find_fillers(ws, segs)] == [1]


def test_normal_words_not_fillers():
    ws = words(("umbrella", 0, 0.5), ("ahead", 0.5, 0.9), ("her", 0.9, 1.0), ("hum", 1.0, 1.2))
    assert find_fillers(ws) == []
