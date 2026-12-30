"""Puts everything in the model at its place in the measures of its part."""

from dataclasses import dataclass

from ..model import Part, Score, items_of, items_without
from .bars import (bar_lines, bars_with_endings, place_bars, place_breaks,
                   shared_bars, written_measures)
from .instruments import PartInstruments
from .items import join_at_time
from .jumps import Jumps
from .places import SCORE, Places
from .settings import place_settings
from .staves import place_item, place_staves


@dataclass(eq=False)
class ArrangedPart:
    """A part with its PartInstruments and its ArrangedMeasures."""
    part: Part
    instruments: PartInstruments
    measures: list


@dataclass(eq=False)
class ArrangedScore:
    """What the writing stage needs."""
    score: Score
    parts: list


def arrange_part(part, measures, items, jumps, shared, warn):
    """Returns an ArrangedPart.

    measures: the Measures
    items: those of the score that this part has
    jumps: the Jumps of the score
    shared: the bar lines that hold for all parts
    warn: called with the text of a warning
    """
    instruments = PartInstruments(part, warn)
    changes = instruments.changes()
    places = Places(measures, len(part.staves) > 1)
    place_bars(places, bars_with_endings(part.staves, items, jumps.segnos,
                                         shared))
    place_breaks(places, items)

    for item in items_without(items, "ending", "repeat-end", "line-break",
                              "page-break"):
        place_item(places, jumps, item, SCORE)

    place_staves(places, part.staves, jumps, changes, instruments.have_drums)
    place_settings(places, part.staves)
    return ArrangedPart(part, instruments, places.arranged())


def without_bar_segnos(items, bars):
    """Returns the items of the score without the segnos that stand in a bar
    line too.  LilyPond can also make a mark for them, with two signs for the
    second segno of a score and so on."""
    times = {bar.time for bar in bars if "S" in bar["glyph"]}
    return [item for item in items
            if not (item.kind == "words" and item.time in times
                    and all(piece.value == "segno" for piece in item["text"]))]


def arrange(score, warn):
    """Returns the ArrangedScore for a Score.

    warn: called with the text of a warning
    """
    measures = written_measures(score)
    jumps = Jumps(score)
    staves = [staff for part in score.parts for staff in part.staves]
    shared = shared_bars(staves, measures)
    items = without_bar_segnos(score.items, bar_lines(staves))
    items = join_at_time(items, "tempo", "speed", "speed")
    parts = []

    for index, part in enumerate(score.parts):
        # The items of the score are written in the first part, but endings
        # belong to the bar lines of every part.
        own = items if index == 0 else items_of(items, "ending", "repeat-end")
        parts.append(arrange_part(part, measures, own, jumps, shared, warn))

    return ArrangedScore(score, parts)
