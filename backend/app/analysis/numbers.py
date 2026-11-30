"""Spoken numbers vs digits (owner report: "500 is different than five hundred").
Whisper writes "500" or "7.5" where a text says "five hundred" or "seven point five";
comparisons should treat them as the same thing."""

from __future__ import annotations

import re

_ONES = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten",
         "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen",
         "eighteen", "nineteen"]
_TENS = ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]


def int_words(n: int) -> list[str]:
    """0..999,999,999 as words, e.g. 512 -> ["five", "hundred", "twelve"] (no "and")."""
    if n < 20:
        return [_ONES[n]]
    if n < 100:
        return [_TENS[n // 10]] + ([_ONES[n % 10]] if n % 10 else [])
    for size, name in ((1_000_000, "million"), (1000, "thousand"), (100, "hundred")):
        if n >= size:
            head = int_words(n // size) + [name]
            return head + (int_words(n % size) if n % size else [])
    return []


_NUM = re.compile(r"^\d{1,9}(\.\d+)?$")


def number_words(token: str) -> list[str] | None:
    """"500" -> five hundred; "7.5" -> seven point five; "1,000" -> one thousand; else None."""
    t = token.replace(",", "")
    if not _NUM.match(t):
        return None
    whole, _, frac = t.partition(".")
    words = int_words(int(whole))
    if frac:
        words += ["point"] + [_ONES[int(d)] for d in frac]
    return words


def spell_numbers(tokens: list[str]) -> list[str]:
    """Replace digit tokens with their spoken words; drop the filler word "and"
    ("five hundred and twelve" == 512)."""
    out: list[str] = []
    for t in tokens:
        w = number_words(t)
        out.extend(w if w is not None else [t])
    return [t for t in out if t != "and"]
