"""Help for the functions that read objects."""

from collections import namedtuple

from ..facts import Markup
from ..model import make_item
from .text import plain_text

# Both ends of a line in a voice, as a reader returns them: the kind of the
# items, and the properties of its start and its stop.
Line = namedtuple("Line", "kind start stop")


def line_type(item):
    """Returns dashed, dotted or wavy for how a line is drawn, or None."""
    types = {"dashed-line": "dashed", "dotted-line": "dotted",
             "zigzag": "wavy", "trill": "wavy"}
    return types.get(item.get("style")) or curve_type(item)


def curve_type(item):
    """Returns dashed or dotted for a slur or tie, or None.

    It depends on how much of each dash LilyPond draws.
    """
    dashes = item.get("dash-definition")

    if not dashes or dashes[0][2] >= 1:
        return None

    return "dotted" if dashes[0][2] < 0.2 else "dashed"


def event_value(item, name):
    """Returns a property of the event of an object, or None."""
    return item.event.get(name) if item.event else None


def end_of(item, name):
    """Returns the object at an end of a line, left or right, or None."""
    return next(iter(item.related(name)), None)


def chords_of(state, heads):
    """Returns the chords of some noteheads, each once."""
    chords = [state.chord_of(head) for head in heads]
    return list(dict.fromkeys(chord for chord in chords if chord is not None))


def raw_text(state, text):
    """Returns the words of a text, or of a number."""
    if isinstance(text, (str, Markup)):
        return plain_text(state, text)

    return "" if text is None else str(text)


def text_items(kind, pieces, **properties):
    """Returns a list of one item with a text, or an empty one without
    pieces."""
    return [make_item(kind, text=pieces, **properties)] if pieces else []
