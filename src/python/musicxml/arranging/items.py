"""Decides which items are written once for a staff, and joins those that are
one element in MusicXML."""

from collections import defaultdict
from dataclasses import dataclass
from typing import Optional

from ..model import Item, find_item, items_of, same_item

# =========================================================================
# Items of several voices
# =========================================================================


@dataclass(eq=False)
class PlacedItem:
    """An item of a staff, with the number of that staff.

    line is the number of the voice among whose notes it stands, or None for
    an item of the staff or of a voice without notes.  voice is the number
    that is written for it, or None when it holds for the whole staff.
    """
    item: Item
    staff: int
    line: Optional[int]
    in_cue: bool = False
    voice: Optional[int] = None


def placed_items(staff_items, voices, number):
    """Returns a PlacedItem for each item of a staff and of its voices.

    staff_items: those of the staff
    voices: pairs of a voice and its number, or None without notes
    number: that of the staff
    """
    result = [PlacedItem(item, number, None) for item in staff_items]

    for voice, line in voices:
        in_cue = any(find_item(chord.items, "cue") for chord in voice.chords)
        result += [PlacedItem(item, number, line, in_cue)
                   for item in voice.items]

    return result


class ItemSharing:
    """Finds which items in a part hold for all of a staff.

    An item is for the whole staff, and equal ones at a time are written once.
    It has a voice only among cue notes, or where another voice has a
    different item of its kind at that time.  All staves of a part are looked
    at together, because a voice can go to another staff.
    """

    def __init__(self, entries, has_drums):
        """entries: the PlacedItems of all staves
        has_drums: whether the part has drums, whose items get no voice
        """
        self.has_drums = has_drums
        self.entries = entries
        self.stops = {entry.item["span"]: entry.item
                      for entry in self.entries
                      if entry.item["type"] == "stop"}
        self.places = defaultdict(list)

        for entry in self.entries:
            if entry.item["type"] != "stop":
                self.places[self._place(entry)].append(entry)

    @staticmethod
    def _place(entry):
        """Returns what items have in common that can be one: their staff,
        time and kind.  A text with dashes and one with another line are of
        one kind."""
        item = entry.item
        kind = "bracket" if item.kind == "dashes" else item.kind
        return item["staff"] or entry.staff, item.now, kind

    def _is_same(self, first, second):
        """Returns whether two items at one place, and the ends of their
        lines, say the same.  They can have different sides and colors, and
        only that of a voice from another staff has a staff."""
        ignored = ("span", "side", "color", "staff", "height")
        stops = [self.stops.get(item["span"]) if item["span"] else None
                 for item in (first, second)]

        return (same_item(first, second, *ignored)
                and (None in stops or same_item(*stops, *ignored)))

    def _decide(self, entry):
        """Sets the voice of an entry, and returns whether it is written."""
        others = self.places[self._place(entry)]

        if entry.in_cue:
            entry.voice = None if self.has_drums else entry.line
            return True

        first = next(other for other in others
                     if not other.in_cue
                     and self._is_same(other.item, entry.item))

        if first is not entry:
            return False

        if (entry.line is not None and not self.has_drums
                and any(other.line not in (None, entry.line)
                        and not self._is_same(other.item, entry.item)
                        for other in others)):
            entry.voice = entry.line

        return True

    def result(self):
        """Returns the entries that are written.  The end of a line follows
        its start."""
        starts = [entry for entry in self.entries
                  if entry.item["type"] != "stop" and self._decide(entry)]
        lines = {entry.item["span"]: entry.voice for entry in starts
                 if entry.item["span"] is not None}
        ends = []

        for entry in self.entries:
            span = entry.item["span"]

            if entry.item["type"] == "stop" and span in lines:
                entry.voice = lines[span]
                ends.append(entry)

        return starts + ends


# =========================================================================
# Items that are one element
# =========================================================================

def join_at_time(items, kind, other_kind, name):
    """Joins items of two kinds that have the same time.

    The first of the one kind gets a property of the first of the other, which
    then goes.  Further ones stay as they are.
    name: the property
    """
    firsts = {}

    for item in items_of(items, kind, other_kind):
        firsts.setdefault((item.kind, item.time), item)

    result = []

    for item in items:
        owner = firsts.get((kind, item.time))
        other = firsts.get((other_kind, item.time))

        if item is owner and other is not None:
            result.append(item.but(**{name: other[name]}))
        elif owner is None or item is not other:
            result.append(item)

    return result


def join_pedals(items):
    """Makes one change of a pedal with a line that is released and pressed
    at one time.  All its lines then have the same span."""
    def is_line(item):
        """Returns whether an item is the end of a pedal line."""
        return (item.kind in ("sustain", "sostenuto")
                and item["style"] in ("bracket", "mixed"))

    ends = {(item.kind, item["type"], item.now): item
            for item in items if is_line(item)}
    first_spans = {}
    result = []

    for item in sorted(items, key=lambda item: item.now):
        if not is_line(item):
            result.append(item)
            continue

        is_start = item["type"] == "start"
        other = ends.get((item.kind, "stop" if is_start else "start",
                          item.now))

        if other is not None and not is_start:
            continue

        span = item["span"]

        if other is not None:
            earlier = other["span"]
            first_spans[span] = first_spans.get(earlier, earlier)
            item = item.but(type="change", side=None)

        result.append(item.but(span=first_spans.get(span, span)))

    return result


# =========================================================================
# Figured bass
# =========================================================================

def join_figures(items):
    """Returns the figures of all lines in the order of their times.

    Those at one time are one item, which lasts until the next at most.
    """
    groups = defaultdict(list)

    for item in items:
        groups[item.time].append(item)

    result = []
    times = sorted(groups)

    for time, following in zip(times, times[1:] + [None]):
        group = groups[time]
        length = max(item["length"] for item in group)

        if following is not None:
            length = min(length, following - time)

        result.append(group[0].but(
            figures=[figure for item in group for figure in item["figures"]],
            length=length,
            parentheses=all(item["parentheses"] for item in group)))

    return result
