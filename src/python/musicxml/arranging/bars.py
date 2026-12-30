"""Puts bar lines, endings of repeats and breaks at the edges of measures."""

from collections import defaultdict
from dataclasses import replace

from ..model import Measure, Now, items_of, make_item
from .pieces import Measures
from .places import BAR, END, START

# =========================================================================
# Measures as they are written
# =========================================================================


def is_edge(item):
    """Returns whether MusicXML has an item only at the edge of a measure."""
    return (item.kind in ("ending", "line-break", "page-break")
            or (item.kind == "bar-line" and ":" in item["glyph"]))


def written_measures(score):
    """Returns the Measures as they are written.

    One with a repeat sign, an ending or a break inside is divided there.  The
    new ones are numbered X1, X2 and so on.
    """
    items = score.items + [item for part in score.parts
                           for staff in part.staves for item in staff.items]
    times = sorted({item.time for item in items if is_edge(item)},
                   reverse=True)
    result = []
    count = 0

    for measure in score.measures:
        while times and times[-1] < measure.end:
            time = times.pop()

            if time > measure.start:
                count += 1
                result.append(replace(measure, end=time))
                measure = Measure(time, measure.end, "X%d" % count, True)

        result.append(measure)

    return Measures(result)


# =========================================================================
# The bar lines of a part
# =========================================================================

def bar_lines(staves):
    """Returns the bar lines of some staves, one staff after the other."""
    return [item for staff in staves
            for item in items_of(staff.items, "bar-line")]


def first_at_times(items):
    """Returns the first item at each time."""
    result = {}

    for item in items:
        result.setdefault(item.time, item)

    return list(result.values())


def shared_bars(staves, measures):
    """Returns the bar lines at the edges of measures that hold for all parts:
    LilyPond need not print them on each staff.

    staves: those of all parts
    measures: the Measures
    """
    edges = {time for measure in measures.list
             for time in (measure.start, measure.end)}
    return first_at_times(bar for bar in bar_lines(staves)
                          if not bar["own_bars"] and bar.time in edges)


def bars_with_endings(staves, items, segnos, shared):
    """Returns the bar lines of a part, with the endings, the numbers of
    repetitions and the names of the segnos at their time.

    A part has the bar lines of its first staff, and where that has none,
    those of its other staves and of the other parts.
    staves: those of the part
    items: those of the score
    segnos: the name of the segno at a bar line, by time
    shared: what shared_bars has returned
    """
    extra = defaultdict(dict)
    without_bar = []

    for item in items_of(items, "repeat-end"):
        extra[item.time].setdefault("times", item["times"])

    # An ending can start or stop where there is no bar line.
    for item in items_of(items, "ending"):
        name = "ending_start" if item["type"] == "start" else "ending_stop"
        extra[item.time][name] = item
        without_bar.append(make_item("bar-line", Now(item.time, 0), glyph="",
                                     start="|", end="|"))

    bars = first_at_times(bar_lines(staves) + shared + without_bar)
    return [bar.but(segno=segnos.get(bar.time), **extra[bar.time])
            for bar in sorted(bars, key=lambda bar: bar.time)]


# =========================================================================
# Placing
# =========================================================================

def place_bars(places, bars):
    """Puts each bar line at the end of a measure or at the start of the next
    one, or at both, and any other inside its measure.

    places: the Places of the part
    bars: what bars_with_endings has returned
    """
    measures = places.measures

    for bar in bars:
        is_start = measures.starts_at(bar.time)

        if is_start or bar.time == measures.end:
            if is_start and (bar["start"] is not None
                             or bar["ending_start"]):
                places.put(START, bar.time, bar.but(location="left"))

            if bar.time > 0 and (bar["end"] is not None
                                 or bar["ending_stop"]):
                places.put(END, bar.time, bar.but(location="right"),
                           at_end=True)
        elif bar["glyph"]:
            places.put(BAR, bar.time, bar.but(location="middle"))


def place_breaks(places, items):
    """Puts the breaks at the start of their measures.  A page starts a system
    too."""
    pages = {item.time for item in items_of(items, "page-break")}

    for item in items_of(items, "line-break", "page-break"):
        is_double = item.kind == "line-break" and item.time in pages

        if 0 < item.time < places.measures.end and not is_double:
            places.put(START, item.time, item)
