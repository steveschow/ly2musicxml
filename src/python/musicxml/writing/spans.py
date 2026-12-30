"""Numbers the lines that are open at the same time."""

from collections import Counter, defaultdict

from ..arranging.pieces import ChordPiece
from ..model import Item

# The largest number that MusicXML has.
MOST_LINES = 16


def pool_of(item):
    """Returns what lines have in common that share their numbers, because
    they are one element in MusicXML."""
    if item.kind == "glissando":
        return "glissando" if item["line"] == "wavy" else "slide"

    if item.kind in ("sustain", "sostenuto"):
        return "pedal"

    return item.kind


def items_with_span(content):
    """Returns the items in an entry that belong to a line.

    content: that of the entry
    """
    items = []

    if isinstance(content, ChordPiece):
        items = content.items + [item for _, note_items in content.notes
                                 for item in note_items]
    elif isinstance(content, Item):
        items = [content]

    return [item for item in items if item["span"] is not None]


def placed_spans(measures):
    """Yields the place of each entry in some measures that has items of a
    line, and these items.

    measures: the ArrangedMeasures of a part
    """
    for index, measure in enumerate(measures):
        for entry in measure.entries:
            items = items_with_span(entry.content)

            if items:
                yield (index, entry.position.offset,
                       entry.position.grace), items


def warn_of_many(warn):
    """Warns of a line that is left out because MusicXML has no number."""
    warn("of more than %d open lines of a kind only %d are exported"
         % (MOST_LINES, MOST_LINES))


def arpeggio_numbers(parts, warn):
    """Returns the numbers of all arpeggios of a score by their spans.

    Chords in several parts are played as one arpeggio when they have the same
    number, so the numbers count for the whole score.
    parts: the ArrangedParts
    warn: called with the text of a warning
    """
    count = Counter()
    result = {}

    for part in parts:
        for place, items in placed_spans(part.measures):
            for item in items:
                if item["type"] is not None or item["span"] in result:
                    continue

                count[item.kind, place] += 1
                number = count[item.kind, place]
                result[item["span"]] = (number if number <= MOST_LINES
                                        else None)

                if number > MOST_LINES:
                    warn_of_many(warn)

    return result


class SpanNumbers:
    """The number of each line of a part, by its span.

    It is the lowest that no other open line of its pool has.  At one note,
    lines end before others start, but one can start and end there.
    """

    def __init__(self, measures, arpeggios, warn):
        """measures: the ArrangedMeasures
        arpeggios: what arpeggio_numbers has returned
        warn: called with the text of a warning
        """
        self._numbers = dict(arpeggios)
        self._warn = warn

        # The spans of the open lines and their numbers, by pool.
        self._open = defaultdict(dict)

        for _, items in placed_spans(measures):
            self._read(items)

    def number(self, item):
        """Returns the number for an item, or None when it has none."""
        return self._numbers.get(item["span"])

    def _add(self, pool, span):
        """Opens a line."""
        taken = self._open[pool]
        number = next(number for number in range(1, len(taken) + 2)
                      if number not in taken.values())
        taken[span] = number

        if number <= MOST_LINES:
            self._numbers[span] = number
        else:
            warn_of_many(self._warn)

    def _read(self, items):
        """Opens and closes the lines at a place.

        items: those of an entry
        """
        # The pool of each line with an end here, and how many ends that are.
        # The first end in the file opens a line, also when it is a stop.
        pools = {item["span"]: pool_of(item) for item in items
                 if item["type"] in ("start", "stop")}
        ends = Counter(item["span"] for item in items
                       if item["type"] in ("start", "stop"))
        opening = [span for span, pool in pools.items()
                   if span not in self._open[pool]]

        # A line that ends here leaves its number to those that start here.
        for span, pool in pools.items():
            self._open[pool].pop(span, None)

        for span in opening:
            self._add(pools[span], span)

        # A line with both ends here is not open after it.
        for span in opening:
            if ends[span] == 2:
                self._open[pools[span]].pop(span)
