"""Divides chords into pieces that can be written as one note, with the items
of each."""

from bisect import bisect_right
from dataclasses import dataclass, field
from fractions import Fraction
from typing import Any, Optional

from ..beams import beam_levels
from ..model import Chord, Written, find_item


@dataclass(eq=False)
class ChordPiece:
    """A chord or rest, or the part of one that can be written as one note.

    written is None for a rest of a whole measure, and for a length that is no
    written value.  clef is the Clef that is valid for it, and levels are
    those of its beam, or None.  items are those of the chord that are written
    at it, and notes are pairs of a note and its items.
    """
    chord: Chord
    time: Fraction
    duration: Fraction
    written: Optional[Written]
    is_first: bool
    is_last: bool
    clef: Any = None
    levels: Optional[list] = None
    items: list = field(default_factory=list)
    notes: list = field(default_factory=list)

    @property
    def end(self):
        """The time at which it ends."""
        return self.time + self.duration


class Measures:
    """The measures as they are written, with a quick search for a time."""

    def __init__(self, measures):
        """measures: a list of Measure"""
        self.list = measures
        self._starts = [measure.start for measure in measures]

    @property
    def end(self):
        """The end of the score."""
        return self.list[-1].end

    def index(self, time):
        """Returns the number of the measure in which a time is, from 0."""
        return max(0, bisect_right(self._starts, time) - 1)

    def at(self, time):
        """Returns the measure in which a time is."""
        return self.list[self.index(time)]

    def starts_at(self, time):
        """Returns whether a measure starts at a time."""
        return self.at(time).start == time


# =========================================================================
# Written values
# =========================================================================

# The longest note, a maxima of 8 whole notes, has this base-2 logarithm.
LONGEST_LOG = -3


def length_to_values(length):
    """Returns a length as a list of Written, the longest first, or None.

    Each value takes as many dots as fit: 7/8 is a half note with two dots.
    In binary that is easy to see: 7/8 has the numerator 111, whose highest
    digit is the note, and the ones after it are the dots.  What is too long
    for one note starts with as many of the longest as needed.
    """
    length = Fraction(length)
    rest = length.numerator
    denominator_log = length.denominator.bit_length() - 1
    result = []

    if length.denominator != 1 << denominator_log:
        return None

    longest = 1 << (denominator_log - LONGEST_LOG)

    while rest >= 2 * longest:
        result.append(Written(LONGEST_LOG, 0))
        rest -= longest

    while rest > 0:
        top = rest.bit_length() - 1
        dots = 0

        while top > dots and rest >> (top - dots - 1) & 1:
            dots += 1

        result.append(Written(denominator_log - top, dots))
        rest -= ((1 << (dots + 1)) - 1) << (top - dots)

    return result


def divide_length(start, end, scale):
    """Returns the parts of a note inside a measure, as lists of a start, a
    length and a Written.

    scale: the sounding length of one unit of written length
    """
    values = length_to_values((end - start) / scale)
    result = []

    if values is None:
        return [(start, end - start, None)]

    for written in values:
        length = scale * written.length
        result.append((start, length, written))
        start += length

    return result


def divide_chord(chord, measures):
    """Returns the parts of a chord as divide_length does: it is divided at
    the end of each measure, and then into written values."""
    scale = Fraction(chord.ratio.normal, chord.ratio.actual)
    is_bar_rest = chord.kind == "bar-rest"
    first = measures.index(chord.time)

    if chord.is_grace or (not is_bar_rest
                          and chord.end <= measures.list[first].end):
        return [(chord.time, chord.duration, chord.written)]

    result = []

    for measure in measures.list[first:]:
        start = max(chord.time, measure.start)
        end = min(chord.end, measure.end)

        if start >= chord.end:
            break

        if is_bar_rest:
            result.append((start, end - start, None))
        else:
            result += divide_length(start, end, scale)

    return result


def divide_levels(levels, values):
    """Returns the levels of a beam at each piece of a note.

    Between two pieces the beam has the levels that both have.
    levels: those of the note
    values: the Written of each piece, or None
    """
    left = sum(level in ("end", "continue") for level in levels)
    right = sum(level in ("begin", "continue") for level in levels)
    flags = [value.flags if value else 0 for value in values]

    # The notes before and after it have what the note joins to them.
    sides = [(0, left)]
    sides += zip([left] + flags[1:], flags[:-1] + [right])
    sides.append((right, 0))
    return beam_levels(sides)[1:-1]


# =========================================================================
# Items of divided notes
# =========================================================================

# The kinds of a chord that every note of it has in MusicXML; the others are
# written at the first note.
CHORD_WIDE = ("arpeggio", "hidden", "stem", "cue")

# To which pieces of a divided note the items of a kind go.  All others go to
# the first, but for the ends of lines, see is_at_piece.
EVERY_PIECE = ("notehead", "parentheses", "rest", "hidden", "stem", "beam",
               "height", "tremolo", "harmonic", "tab-string",
               "fret", "cue")
LAST_PIECE = ("let-ring", "bend", "bend-after", "breath", "caesura")

# Marks that say something about the end of a note.
ENDING_MARKS = ("fermata", "shortfermata", "veryshortfermata", "longfermata",
                "verylongfermata", "henzeshortfermata", "henzelongfermata",
                "staccato", "staccatissimo", "tenuto", "portato")

# Lines that come to the first piece and go from the last.
LEAVING_LINES = ("tie", "glissando")


def ends_trill(item, piece):
    """Returns whether a trill line ends at a piece: the last one that starts
    before its end."""
    return piece.time < item.time and (piece.is_last
                                       or piece.end >= item.time)


def is_at_piece(item, piece):
    """Returns whether an item of a chord or note is written at a piece."""
    if item["at"] is not None and not piece.chord.is_grace:
        return piece.time <= item["at"] < piece.end

    if item.kind in EVERY_PIECE:
        return True

    # The measures of a rest are not pieces.
    if piece.chord.kind == "bar-rest":
        return piece.is_first

    if item.kind == "trill" and item.now is not None:
        return ends_trill(item, piece)

    # A line that comes from a grace note at the same time ends at the first.
    end_type = "start" if item.kind in LEAVING_LINES else "stop"
    is_end = item["type"] == end_type and not item["from_grace"]

    if (is_end or item.kind in LAST_PIECE
            or (item.kind == "mark" and item["name"] in ENDING_MARKS)):
        return piece.is_last

    return piece.is_first


def chord_pieces(chord, measures, clef_at):
    """Returns the ChordPieces of a chord.

    measures: the Measures
    clef_at: returns the Clef that is valid at a time, or None
    """
    parts = divide_chord(chord, measures)
    beam = find_item(chord.items, "beam")

    if beam is None:
        levels = [None] * len(parts)
    elif len(parts) == 1:
        levels = [beam["levels"]]
    else:
        levels = divide_levels(beam["levels"],
                               [written for _, _, written in parts])

    result = []

    for index, (time, length, written) in enumerate(parts):
        piece = ChordPiece(chord, time, length, written, index == 0,
                           index == len(parts) - 1, clef_at(time),
                           levels[index])
        piece.items = [item for item in chord.items
                       if is_at_piece(item, piece)]
        piece.notes = [(note, [item for item in note.items
                               if is_at_piece(item, piece)])
                       for note in chord.notes]
        result.append(piece)

    return result
