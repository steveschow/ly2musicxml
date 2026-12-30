"""Reads chord diagrams."""

from ..facts import lookup
from ..model import Dot, Frame


def make_frame(placements, details=None):
    """Returns the Frame for a chord diagram, or None when no string sounds.

    placements: lists as in \\fret-diagram-verbose, such as
        ["place-fret", string, fret, finger]
    details: LilyPond's details for the diagram, a list of pairs
    """
    strings = lookup(details, "string-count", 6)
    frets = lookup(details, "fret-count", 4)
    placed = {}
    muted = set()
    barres = []

    for kind, *values in placements:
        if kind == "mute":
            muted.add(values[0])
        elif kind == "open":
            placed[values[0]] = (0, None)
        elif kind == "place-fret":
            finger = next((value for value in values[2:]
                           if isinstance(value, int)
                           and not isinstance(value, bool)), None)
            placed[values[0]] = (values[1], finger)
        elif kind == "barre":
            barres.append((max(values[:2]), min(values[:2]), values[2]))

    # Strings under a barre that have nothing else.
    for high, low, fret in barres:
        for string in range(low, high + 1):
            if string not in placed and string not in muted:
                placed[string] = (fret, None)

    if not placed:
        return None

    def barre_end(string, fret):
        """Returns start or stop for a string at an end of a barre."""
        for high, low, barre_fret in barres:
            if fret == barre_fret and string in (high, low):
                return "start" if string == high else "stop"

        return None

    dots = [Dot(string, fret, finger, barre_end(string, fret))
            for string, (fret, finger) in sorted(placed.items(),
                                                 reverse=True)]
    pressed = [dot.fret for dot in dots if dot.fret != 0]
    highest = max(pressed, default=0)
    first = None

    # A diagram that does not start at the first fret.
    if highest > frets:
        first = min(pressed)
        frets = max(frets, highest - first + 1)

    return Frame(strings, frets, first, dots, bool(muted))


def object_frame(item):
    """Returns the Frame of a FretBoard, or None when it is empty."""
    return make_frame(item.get("dot-placement-list", []),
                      item.get("fret-diagram-details"))


def markup_frame(markup, details):
    """Returns the Frame of a diagram in a text, or None when it is empty.

    markup: the Markup of the diagram.  LilyPond has read its placements when
        they were written in another way than in \\fret-diagram-verbose.
    details: those from the commands around it, a list of pairs
    """
    placements = markup.placements

    if placements is None:
        placements = markup.arguments[-1]

    return make_frame(placements, (markup.details or []) + details)
