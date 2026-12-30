"""Reads the objects of a whole staff or score: bar lines, marks, and the signs
at the start of the system.
"""

from fractions import Fraction

from ..facts import Markup, Pair, lookup
from ..model import make_item
from .helpers import text_items
from .state import StaffSource, is_from, object_side
from .text import object_pieces, plain_text

# =========================================================================
# Bar lines and marks
# =========================================================================

def read_bar_line(state, bar):
    """Reads a bar line.

    LilyPond has for each kind what stands at the end of a line and what at
    the start of the next one.
    """
    glyph = bar.get("glyph-name")
    glyph = glyph if isinstance(glyph, str) and bar.printed else ""
    parts = lookup(state.report.head["bar-lines"], bar.get("glyph", ""))
    start = None
    end = glyph

    if not bar.printed:
        end = ""
    elif isinstance(parts, Pair):
        end, start = parts

    return [make_item("bar-line", glyph=glyph, start=start, end=end,
                      own_bars=state.own_bars)]


def read_ending_text(state, bracket):
    """Reads the text at the start of an ending."""
    text = bracket.get("text")
    is_text = isinstance(text, (str, Markup))
    return [make_item("ending-text",
                      text=plain_text(state, text) if is_text else "")]


def mark_reader(kind):
    """Makes a reader for a mark of the score.

    kind: that of the item
    """
    def read(state, mark):
        """Reads the text of the mark."""
        return text_items(kind, object_pieces(state, mark),
                          side=object_side(mark))

    return read


read_words = mark_reader("words")


def text_speed(pieces):
    """Returns the first speed in a text, in quarter notes, or None.  For a
    range it is the middle."""
    for piece in pieces:
        if piece.kind == "metronome":
            written, low, high, _ = piece.value
            middle = low if high is None else Fraction(low + high) / 2
            return 4 * written.length * Fraction(middle)

    return None


def read_tempo_mark(state, mark):
    """Reads the text of a \\tempo.  A speed in it counts when LilyPond does
    not know one."""
    pieces = object_pieces(state, mark)
    return text_items("tempo", pieces, side=object_side(mark),
                      speed=text_speed(pieces))


def read_jump(state, mark):
    """Reads a jump.  LilyPond itself makes the words for some."""
    return text_items("words", object_pieces(state, mark),
                      side=object_side(mark),
                      made_by_lilypond=is_from(mark.event,
                                               "dal-segno-event"))


# =========================================================================
# Signs at the start of the system
# =========================================================================

SYSTEM_SIGNS = {"SystemStartBar": "line", "SystemStartBrace": "brace",
                "SystemStartBracket": "bracket",
                "SystemStartSquare": "square"}


def add_sign(state, item):
    """Keeps the sign before a group of staves."""
    sign = SYSTEM_SIGNS[item.name]

    # Every score has a line before all its staves.
    if sign == "line" and item.context.type == "Score":
        return

    places = [state.places[symbol] for symbol in item.related("elements")]
    sources = [place.source for place in places
               if place and isinstance(place.source, StaffSource)]
    state.signs.append((item.context, sign if item.printed else "none",
                        sources))


def add_connection(state, item):
    """Keeps the context through whose staves the bar lines go."""
    state.connected.append(item.context)
