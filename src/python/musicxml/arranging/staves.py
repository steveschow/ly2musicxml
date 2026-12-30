"""Puts the voices, items and figures of a staff in place."""

from bisect import bisect_right
from functools import partial

from ..model import items_of, items_without, make_item
from .items import (ItemSharing, join_at_time, join_figures, join_pedals,
                    placed_items)
from .jumps import plain_jump
from .pieces import chord_pieces
from .places import (CHANGE_RANK, FIGURE_RANK, ITEM_RANK, PIECE_RANK,
                     STOP_RANK, staff_layer, voice_layer)
from .voices import VoiceNumbers, order_voices, without_overlaps


def place_item(places, jumps, item, layer, staff=None, voice=None):
    """Puts an item at its time, with what it means for playing.

    jumps: the Jumps of the score
    staff, voice: the numbers to write
    """
    sound = jumps.sounds.get(item)
    staff = item["staff"] or staff
    has_own_place = sound is not None and sound.place not in ("here",
                                                              "before")

    if item["made_by_lilypond"]:
        item = plain_jump(item)

    if sound is not None and not has_own_place:
        item = item.but(sound=sound.attributes)

    if sound is not None and sound.place == "before":
        places.put(layer, item.time, item, staff, voice, at_end=True)
    else:
        # Lines end before others start.
        places.put(layer, item.time, item, staff, voice, item.now.grace,
                   STOP_RANK if item["type"] == "stop" else ITEM_RANK)

    if has_own_place:
        places.put(layer, sound.place,
                   make_item("sound", sound=sound.attributes), staff, voice,
                   at_end=True)


class Clefs:
    """The clefs of the staves of a part, with a quick search for a time."""

    def __init__(self, staves):
        """staves: those of the part"""
        self._clefs = [[setting for setting in staff.settings
                        if setting.kind == "clef"] for staff in staves]
        self._times = [[clef.now.time for clef in clefs]
                       for clefs in self._clefs]

    def at(self, staff, time):
        """Returns the Clef on a staff at a time, or None.

        staff: its number
        """
        clefs = self._clefs[staff - 1]
        index = max(0, bisect_right(self._times[staff - 1], time) - 1)
        return clefs[index].value if clefs else None


class VoiceLine:
    """The chords of a voice without overlaps, divided into pieces."""

    def __init__(self, number, staff, chords, measures, clefs):
        """number: that of the voice
        staff: that of its staff
        chords: in the order of time
        measures: the Measures
        clefs: the Clefs of the part
        """
        self.number = number
        self.staff = staff
        self.chords = chords
        self.pieces_of = {
            chord: chord_pieces(chord, measures,
                                partial(clefs.at, chord.staff or staff))
            for chord in chords}

        self._pieces = [piece for chord in chords if not chord.is_grace
                        for piece in self.pieces_of[chord]]
        self._starts = [piece.time for piece in self._pieces]

    def piece_at(self, time):
        """Returns the piece that sounds at a time, or None.  Grace notes do
        not count."""
        index = bisect_right(self._starts, time) - 1

        if index >= 0 and time < self._pieces[index].end:
            return self._pieces[index]

        return None

    def _grace_time(self, time):
        """Returns where grace notes are written.  Those after a divided note
        stand in its last piece."""
        around = self.piece_at(time)

        if around is None:
            return time

        last = self.pieces_of[around.chord][-1]

        if not last.is_first and around.chord.time < time <= last.time:
            return last.time + last.duration / 2

        return time

    def place(self, places, changes):
        """Puts all pieces in place, and the changes of instrument before
        them.

        changes: the number of the new instrument by chord
        """
        layer = voice_layer(self.number)

        for chord in self.chords:
            grace = chord.now.grace

            if chord in changes:
                change = make_item("instrument-change", number=changes[chord])
                places.put(layer, chord.time, change, self.staff,
                           self.number, grace, CHANGE_RANK)

            for piece in self.pieces_of[chord]:
                time = piece.time

                if chord.is_grace:
                    time = self._grace_time(time)

                places.put(layer, time, piece, chord.staff or self.staff,
                           self.number, grace, PIECE_RANK)


def place_items(places, jumps, placed_items):
    """Puts the items of the staves and their voices in the layers of their
    voices or of the staves.

    When one of a staff is at a grace note, all at its time stand among the
    notes of the voice that has it.
    placed_items: what ItemSharing has returned
    """
    grace_times = {(placed.staff, placed.item.time)
                   for placed in placed_items
                   if placed.line is None and placed.item.now.grace != 0}

    for placed in placed_items:
        item = placed.item

        if placed.line is not None:
            layer = voice_layer(placed.line)
        elif (placed.staff, item.time) in grace_times:
            layer = places.grace_layer(placed.staff, item.time)
        else:
            layer = staff_layer(placed.staff)

        place_item(places, jumps, item, layer, placed.staff, placed.voice)


def place_figures(places, number, lines, figures):
    """Puts the figures of a staff in place.

    Figures have no time of their own in MusicXML.  They are written before
    the note or rest that sounds at their time, and follow each other from the
    start of that note.
    number: that of the staff
    lines: the VoiceLines
    """
    last_piece = None
    last_end = None

    for item in join_figures(figures):
        time = item.time
        rest_of_measure = places.measures.at(time).end - time
        item = item.but(length=min(item["length"], rest_of_measure))
        line = next((line for line in lines if line.piece_at(time)), None)

        if line is None:
            places.put(staff_layer(number), time, item, number,
                       rank=FIGURE_RANK)
            last_piece = None
            continue

        layer = voice_layer(line.number)
        piece = line.piece_at(time)
        start = piece.time
        filled = last_end if piece is last_piece else start

        # An item without figures fills the time before.
        if filled < time:
            places.put(layer, start,
                       make_item("figures", length=time - filled), number,
                       rank=FIGURE_RANK)

        places.put(layer, start, item, number, rank=FIGURE_RANK)
        last_piece = piece
        last_end = time + item["length"]


def staff_lines(staff, number, numbers, measures, clefs):
    """Returns the VoiceLines of a staff, and pairs of each of its voices and
    the number of that, or None for one without notes.

    number: that of the staff
    numbers: the VoiceNumbers of the staff
    measures: the Measures
    clefs: the Clefs of the part
    """
    lines = []
    voices = []

    for voice in order_voices(staff.voices):
        own_lines = [VoiceLine(numbers.take(chords), number, chords, measures,
                               clefs)
                     for chords in without_overlaps(voice.chords)]
        voices.append((voice, own_lines[0].number if own_lines else None))
        lines += own_lines

    return lines, voices


def ordered_items(staff):
    """Returns the items of a staff that are directions or chord symbols."""
    # Diagrams in a text, which have no root, come after others.
    items = sorted(items_without(staff.items, "bar-line", "figures"),
                   key=lambda item: (item.kind == "chord-diagram"
                                     and item["root"] is None))
    items = join_at_time(items, "chord-symbol", "chord-diagram", "frame")
    return join_pedals(items)


def place_staves(places, staves, jumps, changes, has_drums):
    """Puts everything on the staves of a part but their settings and bar
    lines in place.

    changes: the number of the new instrument by chord
    has_drums: whether the part has drums
    """
    clefs = Clefs(staves)
    lines_of = []
    entries = []
    first_voice = 1

    # All notes come first, because items look for grace notes.
    for number, staff in enumerate(staves, 1):
        numbers = VoiceNumbers(places.measures, first_voice)
        lines, voices = staff_lines(staff, number, numbers, places.measures,
                                    clefs)
        first_voice = numbers.next
        lines_of.append(lines)
        entries += placed_items(ordered_items(staff), voices, number)

        for line in lines:
            line.place(places, changes)

    place_items(places, jumps, ItemSharing(entries, has_drums).result())

    for number, (staff, lines) in enumerate(zip(staves, lines_of), 1):
        place_figures(places, number, lines, items_of(staff.items, "figures"))
