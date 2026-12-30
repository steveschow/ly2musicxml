"""Makes the <part> elements with their measures."""

from fractions import Fraction
from itertools import groupby
from math import lcm

from ..arranging.pieces import ChordPiece
from ..arranging.places import START
from ..model import Item, Setting
from ..warnings import place_text
from .attributes import attributes_element
from .bars import bar_element
from .directions import direction_element
from .harmony import figures_element, harmony_element
from .notes import NoteWriter, instrument_id
from .spans import SpanNumbers
from .xml import element


def find_divisions(parts):
    """Returns the smallest number of divisions of a quarter note that makes
    all times whole numbers.

    parts: the ArrangedParts
    """
    times = set()

    for part in parts:
        for measure in part.measures:
            times.add(measure.length)

            for entry in measure.entries:
                times.add(entry.position.offset)

                if isinstance(entry.content, ChordPiece):
                    times.add(entry.content.duration)
                elif isinstance(entry.content, Item):
                    times.add(entry.content["length"] or 0)

    return lcm(*(Fraction(4 * time).denominator for time in times))


def style_element(entry, name, *content, **attributes):
    """Returns the element for a sign of a repetition on a staff.

    name: that of the sign
    """
    return element("attributes",
                   element("measure-style",
                           element(name, *content, **attributes),
                           number=entry.staff))


class PartWriter:
    """Makes the element of one part."""

    def __init__(self, arranged, part_id, are_listed, divisions, arpeggios,
                 options, warn):
        """arranged: the ArrangedPart
        part_id: its ID
        are_listed: whether the part has a list of its instruments
        divisions: those of a quarter note
        arpeggios: what arpeggio_numbers has returned
        options: the value of each option
        warn: called with the text of a warning
        """
        self.arranged = arranged
        self.part_id = part_id
        self.divisions = divisions
        self.warn = warn
        self.numbers = SpanNumbers(arranged.measures, arpeggios, warn)
        self.notes = NoteWriter(part_id, arranged.instruments, are_listed,
                                divisions, self.numbers, options, warn)

        # The kinds of items that are no directions.
        self.makers = {
            "bar-line": lambda entry: bar_element(entry.content, warn),
            "chord-symbol": self.make_harmony,
            "chord-diagram": self.make_harmony,
            "figures": self.make_figures,
            "instrument-change": self.make_change,
            "multiple-rest": self.make_multiple_rest,
            "measure-repeat": self.make_measure_repeat,
            "beat-repeat": self.make_beat_repeat,
        }

    def part_element(self):
        """Returns the <part>.  An error gets the place in the score."""
        measures = []

        for index, measure in enumerate(self.arranged.measures):
            try:
                measures.append(self.measure_element(measure, index == 0))
            except Exception as error:
                error.place = place_text(measure.number, self.shown_name())
                raise

        return element("part", measures, id=self.part_id)

    def shown_name(self):
        """Returns the name of the part for a warning, or its number when it
        has none."""
        name = self.arranged.part.name
        return '"%s"' % name if name else "part " + self.part_id[1:]

    # --- Items ------------------------------------------------------------

    def make_harmony(self, entry):
        """Returns the element for a chord symbol or diagram."""
        return harmony_element(entry.content, entry.staff)

    def make_figures(self, entry):
        """Returns the element for figured bass."""
        return figures_element(entry.content,
                               4 * self.divisions * entry.content["length"])

    def make_change(self, entry):
        """Returns the element for a change of instrument."""
        return element("sound", element(
            "instrument-change",
            id=instrument_id(self.part_id, entry.content["number"])))

    def make_multiple_rest(self, entry):
        """Returns the element for a rest of several measures."""
        return style_element(entry, "multiple-rest",
                             entry.content["measures"])

    def make_measure_repeat(self, entry):
        """Returns the element for an end of the sign that repeats
        measures."""
        end = entry.content["type"]
        return style_element(entry, "measure-repeat",
                             end == "start" and entry.content["measures"],
                             type=end)

    def make_beat_repeat(self, entry):
        """Returns the element for an end of the sign that repeats beats."""
        item = entry.content
        return style_element(entry, "beat-repeat", type=item["type"],
                             slashes=item["slashes"], use_dots=item["dots"])

    def content_elements(self, entry):
        """Returns the elements for a piece or an item, as a list."""
        content = entry.content

        if isinstance(content, ChordPiece):
            return self.notes.elements(entry)

        if content.kind in self.makers:
            made = self.makers[content.kind](entry)
        else:
            made = direction_element(content, self.numbers.number(content),
                                     entry.voice, entry.staff)

        return [made] if made is not None else []

    # --- Measures ---------------------------------------------------------

    def move(self, start, end):
        """Returns the element that goes from one time in the measure to
        another, or None."""
        distance = 4 * self.divisions * (end - start)

        if distance == 0:
            return None

        return element("forward" if distance > 0 else "backup",
                       element("duration", abs(distance)))

    def layer_elements(self, entries, start, length):
        """Returns the elements of a layer.

        entries: its entries
        start: the time in the measure at which the layer before has ended
        length: that of the measure, to whose end each layer goes
        Returns an empty list when nothing is written.
        """
        result = []
        time = start

        for (offset, is_setting), group in groupby(
                entries, lambda entry: (entry.position.offset,
                                        isinstance(entry.content, Setting))):
            group = list(group)

            if is_setting:
                made = [attributes_element(group)]
            else:
                made = [part for entry in group
                        for part in self.content_elements(entry)]

            if made:
                result += [self.move(time, offset), made]
                time = offset + sum(
                    entry.content.duration for entry in group
                    if isinstance(entry.content, ChordPiece)
                    and not entry.content.chord.is_grace)

        return result + [self.move(time, length)] if result else []

    def measure_element(self, measure, is_first):
        """Returns a <measure>.

        measure: the ArrangedMeasure
        is_first: whether it is the first one of the part
        """
        breaks = []
        settings = []
        others = []

        for entry in measure.entries:
            content = entry.content

            if (isinstance(content, Item)
                    and content.kind in ("line-break", "page-break")):
                is_page = content.kind == "page-break"
                breaks.append(element("print", new_page=is_page,
                                      new_system=not is_page))
            elif (isinstance(content, Setting)
                  and entry.position.layer == START):
                settings.append(entry)
            else:
                others.append(entry)

        result = []

        for _, entries in groupby(others,
                                  lambda entry: entry.position.layer):
            # The first layer starts at the start of the measure, and each
            # other one where the last one has ended.
            result += self.layer_elements(
                list(entries), measure.length if result else 0,
                measure.length)

        if is_first or settings:
            settings = attributes_element(
                settings, self.divisions if is_first else None,
                len(self.arranged.part.staves))

        return element("measure", breaks, settings,
                       result or self.move(0, measure.length),
                       number=measure.number, implicit=measure.implicit)
