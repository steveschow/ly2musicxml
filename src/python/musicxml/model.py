"""The model of a score, which the reading stage makes for the others.

All times are in whole notes from the start of the score, as int or Fraction.
Names of things that LilyPond knows by a symbol are strings.  The classes with
eq=False are compared by identity: two notes can have the same content.
"""

from collections import namedtuple
from dataclasses import dataclass, field
from fractions import Fraction
from typing import Any, Optional

# =========================================================================
# Values
# =========================================================================

# A place in time.  Grace is negative for grace notes, which stand before the
# time, and 0 for everything else.  Places can be compared with <.
Now = namedtuple("Now", "time grace")

# The grace time of what stands before all grace notes at its time.
BEFORE_GRACE = -1000


class Pitch(namedtuple("Pitch", "step alteration octave")):
    """A pitch: step 0 to 6 from C, alteration in whole tones, and octave, of
    which 4 starts at the middle C."""

    __slots__ = ()

    @property
    def height(self):
        """The number of steps from the C of octave 0, without alteration."""
        return self.step + 7 * self.octave

    @property
    def semitones(self):
        """The number of semitones from the C of octave 0."""
        return ((0, 2, 4, 5, 7, 9, 11)[self.step] + 2 * self.alteration
                + 12 * self.octave)


class Written(namedtuple("Written", "log dots")):
    """A written value: the base-2 logarithm of its fraction, such as 2 for a
    quarter note, and the number of dots."""

    __slots__ = ()

    @property
    def length(self):
        """The length in whole notes."""
        return (Fraction(2) ** -self.log) * (2 - Fraction(1, 2) ** self.dots)

    @property
    def flags(self):
        """How many flags or beams the value has."""
        return max(0, self.log - 2)


# So many notes in the time of so many.
Ratio = namedtuple("Ratio", "actual normal")

# The place of a note that LilyPond need not print at its pitch: the steps
# above the middle of the staff, and from the lowest line to that middle.
StaffPlace = namedtuple("StaffPlace", "position middle")

# What plays a note.  drum says that name is a drum of LilyPond, and otherwise
# it is a midiInstrument.  The export name and the sound are those that the
# score sets for the export.  Program and key are numbers of MIDI, from 0.
Instrument = namedtuple("Instrument",
                        "name drum export_name sound program key")

# =========================================================================
# Items
# =========================================================================


@dataclass(eq=False)
class Item:
    """Anything that is not a note, a rest or a setting.

    kind says what it is, and the properties depend on the kind.  now is None
    for an item that has the time of the note or chord to which it belongs.
    A line is two items with the same span, and with the property type: start
    and stop.  An ending can also discontinue, and a pedal can change.
    """
    kind: str
    now: Optional[Now]
    properties: dict

    def __getitem__(self, name):
        """Returns a property by its name, or None when it is not set."""
        return self.properties.get(name)

    @property
    def time(self):
        """The time without grace time."""
        return self.now.time

    def but(self, **changes):
        """Returns a copy with other properties.

        changes: the new values; None takes a property away
        """
        return Item(self.kind, self.now,
                    clean({**self.properties, **changes}))


def clean(properties):
    """Returns properties without those that say nothing.

    properties: a dictionary; None and False count as not set
    """
    return {name: value for name, value in properties.items()
            if value is not None and value is not False}


def make_item(kind, now=None, **properties):
    """Returns an item.

    kind: what it is
    now: its time, or None for that of its owner
    properties: those that are None or False are left out
    """
    return Item(kind, now, clean(properties))


def items_of(items, *kinds):
    """Returns the items that are of one of some kinds."""
    return [item for item in items if item.kind in kinds]


def items_without(items, *kinds):
    """Returns the items that are of none of some kinds."""
    return [item for item in items if item.kind not in kinds]


def find_item(items, kind):
    """Returns the last item of a kind, or None."""
    for item in reversed(items):
        if item.kind == kind:
            return item

    return None


def same_item(first, second, *ignored):
    """Returns whether two items say the same.

    ignored: names of properties that do not count
    """
    def content(item):
        """Returns the properties of an item that count."""
        return {name: value for name, value in item.properties.items()
                if name not in ignored}

    return (first.kind == second.kind and first.now == second.now
            and content(first) == content(second))


# =========================================================================
# The score
# =========================================================================

@dataclass(eq=False)
class Note:
    """A note.  pitch is None for a drum; place is None for a note that is
    printed at its pitch."""
    pitch: Optional[Pitch]
    place: Optional[StaffPlace]
    instrument: Instrument
    items: list = field(default_factory=list)


@dataclass(eq=False)
class Chord:
    """Notes that start and end together, or a rest.

    kind is notes, rest or bar-rest.  duration is the sounding length.  staff
    is the number of another staff on which it is printed, or None.
    """
    kind: str
    now: Now
    duration: Fraction
    written: Written
    ratio: Ratio
    staff: Optional[int] = None
    notes: list = field(default_factory=list)
    items: list = field(default_factory=list)

    @property
    def time(self):
        """The time without grace time."""
        return self.now.time

    @property
    def is_grace(self):
        """Whether it stands before its time."""
        return self.now.grace != 0

    @property
    def end(self):
        """The time at which it ends.  Grace notes take no time."""
        return self.time if self.is_grace else self.time + self.duration


@dataclass(eq=False)
class Voice:
    """A voice of a staff.  stems is up or down when the score sets the stems
    of all its notes so, or None."""
    chords: list = field(default_factory=list)
    items: list = field(default_factory=list)
    stems: Optional[str] = None


@dataclass(eq=False)
class Setting:
    """A clef, key, meter, transposition or form (the lines of a staff).

    value has the class for its kind, from those below.  hidden says that
    LilyPond does not print it.
    """
    kind: str
    now: Now
    value: Any
    hidden: bool
    color: Optional[str] = None


# A clef: sign, the number of steps of its line above the middle of the staff,
# the octaves by which it moves the notes, the number of lines of the staff,
# and whether it is the clef of a cue.
Clef = namedtuple("Clef", "sign position octaves lines cue")

# What of a clef is exported: its line counts from 1, the lowest, and is None
# for a sign that needs none.
WrittenClef = namedtuple("WrittenClef", "sign line octaves cue")

# A key: step and alteration of its tonic, and a list of KeyStep.
Key = namedtuple("Key", "tonic alterations")

# A step that a key alters, in one octave or, when that is None, in all.
KeyStep = namedtuple("KeyStep", "octave step alteration")

# A time signature: pairs of a list of beats and a unit, and LilyPond's style.
Meter = namedtuple("Meter", "fractions style")

# How much higher the music sounds than it is written.
Transposition = namedtuple("Transposition", "steps semitones")

# The number of lines of a staff, and the pitches of the strings of a
# tablature, first the highest line.
Form = namedtuple("Form", "lines tuning")


def written_clef(clef):
    """Returns the WrittenClef for a Clef."""
    line = None

    if clef.sign not in ("percussion", "TAB"):
        line = (clef.position + clef.lines + 1) // 2

    return WrittenClef(clef.sign, line, clef.octaves, clef.cue)


@dataclass(eq=False)
class Staff:
    """A staff, with its settings in the order of time."""
    settings: list = field(default_factory=list)
    voices: list = field(default_factory=list)
    items: list = field(default_factory=list)


@dataclass(eq=False)
class Part:
    """A part.  instrument has the values that the score sets for the export
    of the whole part."""
    name: str
    short_name: str
    staves: list
    instrument: Instrument
    ensemble: bool


# A group of parts.  First and last are their numbers, from 0; the sign is
# bracket, brace, line, square or none.
Group = namedtuple("Group", "first last sign name short_name bar_lines")

# The size of a page and its margins, in millimeters.
PageSize = namedtuple("PageSize", "width height left right top bottom")


@dataclass(frozen=True)
class Measure:
    """A measure.  pickup says that its number does not count."""
    start: Fraction
    end: Fraction
    number: Any
    pickup: bool

    @property
    def length(self):
        """The length in whole notes."""
        return self.end - self.start


@dataclass(eq=False)
class Score:
    """A score.  titles has the text of each field of \\header; the staff
    height is in millimeters."""
    parts: list
    groups: list
    measures: list
    items: list
    titles: dict
    staff_height: Optional[float]
    page_size: Optional[PageSize]


# =========================================================================
# Things inside items
# =========================================================================

@dataclass(eq=False)
class Figure:
    """One figure of a figured bass.

    side is that of the alteration.  mark is plus, slash or back-slash; line
    is start, continue or stop for an extender.
    """
    number: Optional[str]
    alteration: Any
    side: str
    mark: Optional[str]
    color: Optional[str]
    line: Optional[str] = None

    def same(self, other):
        """Returns whether another figure has the same number and
        alteration."""
        return (self.number == other.number
                and self.alteration == other.alteration)


# A dot of a chord diagram.  Finger and barre (start or stop) can be None.
Dot = namedtuple("Dot", "string fret finger barre")

# A chord diagram.  First is the lowest fret that is shown, or None when it is
# the first one.  Strings count from the highest.
Frame = namedtuple("Frame", "strings frets first dots muted")

# A part of a text: its kind (see reading.text), a value that depends on the
# kind, and a frozenset of styles.
Piece = namedtuple("Piece", "kind value styles")

# A speed: a written value, the number of beats or the two ends of a range, and
# whether it is in parentheses.
Metronome = namedtuple("Metronome", "written low high parentheses")

# The start or the stop of a tuplet in a text.
SignTuplet = namedtuple("SignTuplet", "type actual normal")

# A note or rest in a text.  Levels are those of its beam; ties are start and
# stop.  A plain one can stand in a note equation.
Sign = namedtuple("Sign", "written rest levels ties tuplet plain")
