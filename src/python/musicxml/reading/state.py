"""What the reading stage knows of a score, and where things belong.

A source is a staff, a voice or a line of LilyPond together with what has been
made of it.  A place says where an event or object is: its source, its time
and its note or chord.  All modules of this package use one State, which
finds places and adds items to the model.
"""

from bisect import bisect_left, bisect_right
from collections import defaultdict
from dataclasses import dataclass, field
from typing import Any, Optional

from ..facts import Context, Event, entries, is_number
from ..model import (Chord, Now, Ratio, Staff, Voice, Written, make_item,
                     same_item)
from ..warnings import error_text

# The types of contexts by what the exporter makes of them.  Lines without a
# staff come before staves, from which LilyPond derives them.
CONTEXT_KINDS = {
    "lyrics": ("Lyrics", "GregorianTranscriptionLyrics", "VaticanaLyrics"),
    "dynamics": ("Dynamics",),
    "chords": ("ChordNames",),
    "figures": ("FiguredBass",),
    "frets": ("FretBoards",),
    "nothing": ("NullVoice", "Devnull"),
    "other": ("NoteNames", "ChordGrid", "OneStaff"),
    "staff": ("Staff", "DrumStaff", "TabStaff", "RhythmicStaff",
              "GregorianTranscriptionStaff", "KievanStaff", "MensuralStaff",
              "PetrucciStaff", "VaticanaStaff", "InnerStaffGroup"),
    "voice": ("Voice", "DrumVoice", "TabVoice", "CueVoice",
              "GregorianTranscriptionVoice", "KievanVoice", "MensuralVoice",
              "PetrucciVoice", "VaticanaVoice"),
}

# Objects that hold others in a line, which then have the side of that line.
LINE_SPANNERS = ("DynamicLineSpanner", "SustainPedalLineSpanner",
                 "SostenutoPedalLineSpanner", "UnaCordaPedalLineSpanner")


def context_kind(context):
    """Returns the kind of a context, a key of CONTEXT_KINDS, or None.

    Its own name decides, or else the types from which it is derived.
    """
    for kind, names in CONTEXT_KINDS.items():
        if context.type in names:
            return kind

    for kind, names in CONTEXT_KINDS.items():
        if any(context.is_a(name) for name in names):
            return kind

    return None


# The direction of an event that starts something; that of an end is 1.
START = -1

# =========================================================================
# Sources and places
# =========================================================================

@dataclass(eq=False)
class StaffSource:
    """A staff.

    start_values are the properties for the export that it has at its start.
    stopped is True after \\stopStaff, or the time of the last \\startStaff.
    chords has those of all its voices by their Now; latest has the last
    setting of each kind.
    """
    context: Context
    staff: Staff = field(default_factory=Staff)
    start_values: Optional[dict] = None
    stopped: Any = None
    chords: dict = field(default_factory=lambda: defaultdict(list))
    latest: dict = field(default_factory=dict)


@dataclass(eq=False)
class VoiceSource:
    """A voice, or a line of dynamics, which is like a voice without notes.

    moves are pairs of the context of a staff and the Now from which the voice
    is there, and move_times are the latter.  tuplets has those that can still
    be open, the innermost last.
    side is that of all items of a line of dynamics.  skips are pairs of start
    and end.  nows are those of its chords, in the same order.  repeats are
    the events for the repetitions of percent repeats.
    """
    context: Context
    voice: Voice = field(default_factory=Voice)
    moves: list = field(default_factory=list)
    move_times: list = field(default_factory=list)
    tuplets: list = field(default_factory=list)
    chords: dict = field(default_factory=lambda: defaultdict(list))
    nows: list = field(default_factory=list)
    side: Optional[str] = None
    skips: list = field(default_factory=list)
    repeats: list = field(default_factory=list)

    def last_chord(self, now):
        """Returns the last chord or rest that starts before a Now, or
        None."""
        index = bisect_left(self.nows, now)
        return self.voice.chords[index - 1] if index > 0 else None

    def latest_chord(self, now):
        """Returns the last chord or rest that starts before a Now or at it,
        or None."""
        index = bisect_right(self.nows, now)
        return self.voice.chords[index - 1] if index > 0 else None

    def chords_after(self, chord):
        """Yields the chords and rests after one of the voice."""
        chords = self.voice.chords
        index = bisect_left(self.nows, chord.now)

        while chords[index] is not chord:
            index += 1

        yield from chords[index + 1:]

    def move(self, staff, now):
        """Puts the voice on a staff from a Now on.

        staff: the context of the staff
        """
        self.moves.append((staff, now))
        self.move_times.append(now)

    def staff_context(self, now):
        """Returns the context of the staff on which the voice is at a Now,
        or None when it has none."""
        if not self.moves:
            return None

        index = bisect_right(self.move_times, now) - 1
        return self.moves[max(0, index)][0]


@dataclass(eq=False)
class TupletSource:
    """A tuplet, or a tremolo between two notes, while it is read.

    first and last are its chords; properties are those of the later item.
    tremolo is the speed of a tremolo, or None.
    """
    span: int
    ratio: Ratio
    end: Now
    first: Optional[Chord] = None
    last: Optional[Chord] = None
    tremolo: Optional[int] = None
    properties: dict = field(default_factory=dict)


@dataclass(eq=False)
class Place:
    """Where an event or an object is.

    source is a VoiceSource, a StaffSource or None.  Two more things are read
    with the event: drum_sign is the mark that belongs to a drum, and mark_type
    is what LilyPond prints for a breath or a caesura.
    """
    source: Any
    now: Now
    chord: Optional[Chord] = None
    note: Any = None
    drum_sign: Optional[str] = None
    mark_type: Any = None

    @property
    def voice(self):
        """The VoiceSource, or None when the place is not in a voice."""
        return self.source if isinstance(self.source, VoiceSource) else None


# =========================================================================
# The state
# =========================================================================

class State:
    """Everything that the readers share while they read one score.

    The replay of the history (see build) fills the sources, the measures and
    the places of events.  What comes after it adds the places of objects and
    the items.
    """

    def __init__(self, report, options, warnings):
        """report: the ScoreReport
        options: the value of each option
        warnings: gets the warnings
        """
        self.report = report
        self.options = options
        self.warnings = warnings
        self.warn = warnings.warn

        # Errors in the form of ScoreReport.errors.  Their warnings are given
        # when the score has been read, because only then the bars and names
        # are known.
        self.failures = list(report.errors)

        # LilyPond's tables of drums and of General MIDI instruments.
        self.drums = dict(entries(report.head["drums"]))
        self.programs = dict(entries(report.head["programs"]))

        # Sources: staves and voices, and also lines (see structure).
        self.sources = {}
        self.staves = []
        self.voices = []
        self.lines = []
        self.ordered = []

        # Measures (see measures).
        self.end = 0
        self.starts = []
        self.bars = {}
        self.own_bars = False

        # What belongs to the score, and what becomes items at the end.
        self.items = []
        self._items_at = defaultdict(list)
        self.tuplets = []
        self.endings = []
        self.names = defaultdict(list)
        self.signs = []
        self.connected = []
        self.staff_lines = None

        # Places by event or object, tuplets by the event that starts them, and
        # of each chord the voice and the context of the staff.
        self.places = {}
        self.tuplet_of = {}
        self.chord_voices = {}
        self.chord_staffs = {}

        # Objects by the event that has caused them, and by name.
        self.caused = defaultdict(list)
        self.named = defaultdict(list)
        self._spans = 0

        for item in report.objects:
            self.named[item.name].append(item)

            if item.event is not None:
                self.caused[item.event].append(item)

    def attempt(self, failure, process, *arguments, now=None, context=None):
        """Calls a reader.  An error leaves out only what it reads.

        failure: what is left out then, as the start of the warning
        process, arguments: the function and what it gets
        now, context: where this is in the score, if that is known
        Returns the result of the function, or None after an error.
        """
        try:
            return process(*arguments)
        except Exception as error:
            self.failures.append((failure, error_text(error), now, context))
            return None

    def new_span(self):
        """Returns a number that joins the ends of a line."""
        self._spans += 1
        return self._spans

    # --- Sources ---------------------------------------------------------

    def staff_of(self, context):
        """Returns the StaffSource of a context, or None."""
        source = self.sources.get(context)
        return source if isinstance(source, StaffSource) else None

    def voice_of(self, context):
        """Returns the VoiceSource of a context, or None."""
        source = self.sources.get(context)
        return source if isinstance(source, VoiceSource) else None

    def staff_at(self, voice, now):
        """Returns the StaffSource on which a voice is at a Now, or None."""
        return self.staff_of(voice.staff_context(now))

    def staff_of_place(self, place):
        """Returns the StaffSource at a place, or None."""
        if place.voice is not None:
            return self.staff_at(place.source, place.now)

        return place.source

    # --- Chords ----------------------------------------------------------

    def chord_at(self, place):
        """Returns the chord or rest to which something at a place belongs.

        It is that of the event, or one that starts there in the voice or
        else on the staff, or a rest of several measures that lasts there.
        """
        voice = place.voice

        if voice is None:
            return None

        if place.chord is not None:
            return place.chord

        staff = self.staff_of_place(place)
        tables = [voice.chords] + ([staff.chords] if staff else [])

        for table in tables:
            here = table.get(place.now, [])

            for chord in here:
                if chord.kind == "notes":
                    return chord

            if here:
                return here[0]

        return self._last_on_staff(
            place, VoiceSource.latest_chord,
            lambda chord: (chord.kind == "bar-rest"
                           and place.now.time < chord.end))

    def chord_before(self, place):
        """Returns the last chord or rest on the staff before a place."""
        return self._last_on_staff(place, VoiceSource.last_chord,
                                   lambda chord: True)

    def _last_on_staff(self, place, find, fits):
        """Returns the latest chord of the voices on the staff of a place.

        find: a method that gives the candidate of a voice for a Now
        fits: whether a candidate counts
        """
        staff = self.staff_of_place(place)
        best = None

        if staff is None:
            return None

        for voice in self.voices:
            if voice.voice not in staff.staff.voices:
                continue

            chord = find(voice, place.now)

            if (chord is not None and fits(chord)
                    and (best is None or chord.time > best.time)):
                best = chord

        return best

    # --- Places ----------------------------------------------------------

    def place_objects(self):
        """Finds the place of every object, once all events are read.

        The event that caused an object can be a copy, which LilyPond makes
        for each piece of a note that it divides.  The note is then the last
        one of the voice with that pitch.
        """
        for item in self.report.objects:
            if item.event in self.places:
                self.places[item] = self.places[item.event]
                continue

            voice = self.voice_of(item.context)

            if voice is None:
                self.places[item] = Place(self.staff_of(item.context),
                                          item.now)
                continue

            chord = voice.latest_chord(item.now)
            note = None

            if chord is not None and item.event is not None:
                pitch = item.event.get("pitch")

                for other in chord.notes:
                    if pitch is not None and other.pitch == pitch:
                        note = other

            self.places[item] = Place(voice, item.now, chord, note)

    def note_of(self, item):
        """Returns the note of a notehead, or None."""
        place = self.places.get(item)
        return place.note if place else None

    def chord_of(self, item):
        """Returns the chord of a notehead, rest or column of notes, or
        None."""
        if item is not None and item.name == "NoteColumn":
            for part in item.related("note-heads") + item.related("rest"):
                chord = self.chord_of(part)

                if chord is not None:
                    return chord

        place = self.places.get(item)
        return place.chord if place else None

    # --- Items -----------------------------------------------------------

    def add_score_item(self, item):
        """Adds an item of the score, unless it has an equal one: several
        voices can send the same event."""
        here = self._items_at[item.now]

        if not any(same_item(item, other, "object") for other in here):
            here.append(item)
            self.items.append(item)

    def add_span(self, kind, start, stop, shared, start_properties=None,
                 stop_properties=None, start_now=None, stop_now=None,
                 link="span"):
        """Adds both ends of something that goes from one owner to another.

        kind: that of both items
        start, stop: the owners: notes, chords, voices or staves
        shared: the properties of both ends
        start_properties, stop_properties: those of one end
        start_now, stop_now: the times, or None for those of the owners
        link: the name of the property that joins the ends
        """
        joined = {**shared, link: self.new_span()}
        start.items.append(make_item(kind, start_now, type="start",
                                     **{**joined, **(start_properties or {})}))
        stop.items.append(make_item(kind, stop_now, type="stop",
                                    **{**joined, **(stop_properties or {})}))


def new_chord(kind, event, ratio):
    """Returns a chord or rest for an event, without notes.

    kind: notes, rest or bar-rest
    ratio: the product of the tuplets around it
    """
    duration = event.get("duration")

    return Chord(kind, event.now, event.length,
                 Written(duration.log, duration.dots), ratio)


# =========================================================================
# Properties of objects
# =========================================================================

def color_text(color):
    """Returns a color as MusicXML writes it, or None.

    color: a list of three or four numbers up to 1, or a text such as #F00
    """
    if isinstance(color, str):
        digits = color[1:]

        if len(digits) < 6:
            digits = "".join(digit * 2 for digit in digits)

        parts = [int(digits[index:index + 2], 16) / 255
                 for index in range(0, len(digits), 2)]
    elif isinstance(color, list) and color:
        parts = [float(part) for part in color]
    else:
        return None

    hexadecimal = ["%02X" % round(255 * part) for part in parts]
    is_opaque = len(parts) < 4 or parts[3] >= 1
    return "#" + ("" if is_opaque else hexadecimal[3]) + "".join(
        hexadecimal[:3])


def object_color(item):
    """Returns the color that the score sets for an object, or None."""
    return color_text(item.get("color"))


def object_side(item):
    """Returns above or below for an object, or None when only the layout
    decides it, or when the object is beside the notes."""
    parents = item.related("y-parent")

    if parents and parents[0].name in LINE_SPANNERS:
        item = parents[0]

    direction = item.settings.get("direction")

    # A side-axis of 0 is horizontal.
    if (not is_number(direction) or direction == 0
            or item.settings.get("side-axis") == 0):
        return None

    return "above" if direction > 0 else "below"


def is_from(event, name):
    """Returns whether an event, or None, is of a class."""
    return isinstance(event, Event) and name in event.classes
