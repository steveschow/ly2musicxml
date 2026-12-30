"""Keeps everything that stands in the measures of a part, with its place.

MusicXML writes a measure as one list.  Everything of one voice stands in it
together, and then <backup> goes back to the start for the next voice.  Such a
run is a layer here.  Each thing has an Entry, whose position says in which
layer and where in it that is, so that sorting the entries gives the list.
"""

from collections import defaultdict
from dataclasses import dataclass
from typing import Any, NamedTuple, Optional

from ..model import Item

# The layers of a measure in their order.  Those of staves and voices have a
# number too.
START = (0, 0)
BAR = (1, 0)
SCORE = (4, 0)
END = (5, 0)


def staff_layer(number):
    """Returns the layer for what belongs to a staff and to no voice."""
    return (2, number)


def voice_layer(number):
    """Returns the layer for what stands among the notes of a voice."""
    return (3, number)


# The order of what stands at the same time in a layer.
STOP_RANK = 0
SETTING_RANK = 1
ITEM_RANK = 2
CHANGE_RANK = 3
FIGURE_RANK = 4
PIECE_RANK = 5


class Position(NamedTuple):
    """Where something stands in a measure.  Positions sort in the order of
    writing.  offset is the time from the start of the measure."""
    layer: tuple
    offset: Any
    grace: Any
    rank: int


@dataclass(eq=False)
class Entry:
    """One thing in a measure: a ChordPiece, an Item or a Setting.

    staff and voice are the numbers that are written for it, or None.
    """
    position: Position
    content: Any
    staff: Optional[int]
    voice: Optional[int]


@dataclass(eq=False)
class ArrangedMeasure:
    """A measure with its entries in the order of writing.  implicit says that
    its number does not count."""
    number: Any
    implicit: bool
    length: Any
    entries: list


# =========================================================================
# Directions above each other
# =========================================================================

def stack(entries):
    """Puts the items that stand above each other in the order from the staff
    outward.

    entries: those of a measure in the order of writing, which it changes
    """
    stacks = defaultdict(list)

    for index, entry in enumerate(entries):
        item = entry.content

        if isinstance(item, Item) and item["height"] is not None:
            stacks[entry.position, entry.staff, item["side"]].append(index)

    for (_, _, side), indexes in stacks.items():
        ordered = sorted((entries[index] for index in indexes),
                         key=lambda entry: entry.content["height"],
                         reverse=side == "below")

        for index, entry in zip(indexes, ordered):
            entries[index] = entry


# =========================================================================
# Places
# =========================================================================

class Places:
    """The entries of each measure of a part, while they are collected."""

    def __init__(self, measures, has_staves):
        """measures: the Measures
        has_staves: whether the part has several staves, whose numbers must
            then be written
        """
        self.measures = measures
        self.has_staves = has_staves
        self.entries = [[] for _ in measures.list]

        # The layers with grace notes, by staff and time.
        self._grace_layers = defaultdict(set)

    def put(self, layer, time, content, staff=None, voice=None, grace=0,
            rank=ITEM_RANK, at_end=False):
        """Puts something in its measure.

        time: from the start of the score
        at_end: whether it stands at the end of a measure when it is between
            two
        """
        index = self.measures.index(time)

        if at_end and index > 0 and self.measures.list[index].start == time:
            index -= 1

        offset = time - self.measures.list[index].start
        self.entries[index].append(
            Entry(Position(layer, offset, grace, rank), content,
                  staff if self.has_staves else None, voice))

        if rank == PIECE_RANK and grace != 0:
            self._grace_layers[staff, time].add(layer)

    def has_grace_notes(self, staff, time):
        """Returns whether a staff has grace notes at a time."""
        return (staff, time) in self._grace_layers

    def grace_layer(self, staff, time):
        """Returns the layer for what stands among the grace notes of a staff:
        that of the first voice with grace notes at a time."""
        layers = self._grace_layers.get((staff, time), ())
        return min(layers, default=staff_layer(staff))

    def arranged(self):
        """Returns the ArrangedMeasures."""
        result = []

        for measure, entries in zip(self.measures.list, self.entries):
            is_counted = isinstance(measure.number, str) or not measure.pickup
            entries.sort(key=lambda entry: entry.position)
            stack(entries)
            result.append(ArrangedMeasure(
                measure.number if is_counted else 0, measure.pickup,
                measure.length, entries))

        return result
