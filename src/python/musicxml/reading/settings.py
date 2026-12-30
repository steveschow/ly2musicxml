"""Reads the clefs, keys, time signatures and other settings of the staves."""

from collections import namedtuple
from fractions import Fraction
from math import floor

from ..facts import Pair, entries
from ..model import (BEFORE_GRACE, Clef, Form, Key, KeyStep, Meter, Now,
                     Pitch, Setting, Transposition, written_clef)
from .state import object_color

# The sign of a clef by its glyph.  Other glyphs are not exported.
CLEF_SIGNS = {
    "clefs.G": "G", "clefs.GG": "G", "clefs.tenorG": "G",
    "clefs.F": "F", "clefs.C": "C", "clefs.varC": "C",
    "clefs.percussion": "percussion", "clefs.varpercussion": "percussion",
    "clefs.tab": "TAB", "markup.moderntab": "TAB",
}


# =========================================================================
# Values
# =========================================================================

def line_count(context):
    """Returns the number of lines of a staff.

    context: the staff, or a voice in it
    """
    # LilyPond has a function here unless the score sets a list.
    positions = context.items("StaffSymbol.line-positions")
    staff = context.get("staff")

    if positions:
        return len(positions)

    if staff is not None and staff.is_a("TabStaff"):
        return len(context.items("stringTunings"))

    return context.number("StaffSymbol.line-count", 5)


def octaves_of(transposition):
    """Returns the whole octaves in the transposition of a clef, which
    LilyPond counts in steps."""
    return int(Fraction(transposition, 7))


def read_clef(context):
    """Returns the Clef of a staff, or None for one that is not exported."""
    prefix = "cueClef" if context.text("cueClefGlyph") else "clef"
    sign = CLEF_SIGNS.get(context.get(prefix + "Glyph"))

    if sign is None:
        return None

    return Clef(sign, floor(context.number(prefix + "Position")),
                octaves_of(context.number(prefix + "Transposition")),
                line_count(context), prefix == "cueClef")


def read_key(context):
    """Returns the Key of a staff, or None when it has none."""
    tonic = context.get("tonic")

    if not isinstance(tonic, Pitch):
        return None

    alterations = []

    for step, alteration in entries(context.get("keyAlterations")):
        octave = None

        # The octave of the middle C is 0 for LilyPond, and 4 here.
        if isinstance(step, Pair):
            octave, step = step.first + 4, step.second

        if alteration != 0:
            alterations.append(KeyStep(octave, step, alteration))

    return Key((tonic.step, tonic.alteration), alterations)


def read_fraction(value):
    """Returns a part of a time signature as whole numbers, or None.

    value: a pair of a number of beats, or a list of them, and a unit.  A beat
        that is a dotted note, as in 2 and 8/3, gives whole numbers: 6 and 8.
    """
    if not isinstance(value, Pair) or isinstance(value.second, (bool, str)):
        return None

    beats, unit = value
    beats = beats if isinstance(beats, list) else [beats]

    if (not isinstance(unit, (int, Fraction)) or unit <= 0
            or not all(isinstance(beat, int) for beat in beats)):
        return None

    unit = Fraction(unit)
    return tuple(beat * unit.denominator for beat in beats), unit.numerator


def read_meter(context):
    """Returns the Meter of a staff, or None for one that cannot be read.

    Music without a time signature has a Meter without fractions.
    """
    # LilyPond 2.24 has another name for the property.
    names = ("timeSignature", "timeSignatureFraction")
    value = next((context.values[name] for name in names
                  if name in context.values), None)

    if value is False:
        parts = []
    elif isinstance(value, Pair):
        parts = [value]
    elif isinstance(value, list):
        parts = value
    else:
        return None

    fractions = [read_fraction(part) for part in parts]

    if None in fractions:
        return None

    return Meter(fractions, context.get("TimeSignature.style"))


def read_transposition(context):
    """Returns the Transposition of a staff."""
    pitch = context.get("instrumentTransposition")

    if not isinstance(pitch, Pitch):
        return Transposition(0, 0)

    middle = Pitch(0, 0, 4)
    return Transposition(pitch.height - middle.height,
                         pitch.semitones - middle.semitones)


def read_form(context):
    """Returns the Form of a staff."""
    tuning = []

    if context.is_a("TabStaff"):
        tuning = [pitch for pitch in context.items("stringTunings")
                  if isinstance(pitch, Pitch)]

    return Form(line_count(context), tuning)


# Each kind of setting: how it is read, its name in a warning when that cannot
# be done, and the objects that LilyPond prints for it.
SettingRow = namedtuple("SettingRow", "read name objects")

SETTINGS = {
    "clef": SettingRow(read_clef, "clef", ("Clef", "CueClef", "CueEndClef")),
    "key": SettingRow(read_key, None, ("KeySignature",)),
    "meter": SettingRow(read_meter, "time signature", ("TimeSignature",)),
    "transposition": SettingRow(read_transposition, None, ()),
    "form": SettingRow(read_form, None, ("StaffSymbol",)),
}


# =========================================================================
# Changes
# =========================================================================

def is_hidden(kind, value, source, found):
    """Returns whether LilyPond does not print a setting.

    kind, value: the setting
    source: the StaffSource
    found: the objects that LilyPond has made for it now
    """
    printed = any(item.printed for item in found)

    if kind == "transposition":
        return False

    if kind == "form":
        if source.stopped is True:
            return True

        if not found and kind in source.latest:
            return source.latest[kind].hidden

    # A key without alterations has no object.
    if kind == "key" and not found:
        return bool(value.alterations)

    return not printed


def stays(last, value, hidden):
    """Returns whether a setting is the same as before.

    last: the last Setting of this kind, or None
    value, hidden: the present ones
    """
    if last is None:
        return False

    # The line of a clef counts from the lowest one.
    if last.kind == "clef":
        return written_clef(last.value) == written_clef(value)

    # Another style counts only when LilyPond prints it.
    if last.kind == "meter" and hidden:
        return last.value.fractions == value.fractions

    if last.kind == "form" and last.hidden != hidden:
        return False

    return last.value == value


def warn_of_clef(state, context, clef):
    """Warns of what is lost of a clef.

    context: the staff
    clef: its Clef
    """
    name = "cueClefTransposition" if clef.cue else "clefTransposition"

    if context.number(name) % 7 != 0:
        state.warn("a clef is moved by octaves only")

    if clef.sign in "GFC" and (clef.position + clef.lines + 1) % 2 != 0:
        state.warn("a clef between two lines is written on the lower one")


def add_setting(source, setting):
    """Adds a setting to a staff.

    source: the StaffSource
    """
    source.staff.settings.append(setting)
    source.latest[setting.kind] = setting


def read_settings(state, source, now, objects):
    """Adds the settings of a staff that differ from the last ones.

    source: the StaffSource
    now: the present time.  The first settings hold from the start of the
        score.  Later the first one at a time stands before all grace notes,
        and another one at its own grace time.
    objects: those that LilyPond has made for the staff now
    """
    # A staff that LilyPond creates later has the time signatures of the
    # others until then.
    if not source.staff.settings and now.time > 0 and not state.own_bars:
        for setting in state.staves[0].staff.settings:
            if setting.kind == "meter" and setting.now.time < now.time:
                add_setting(source, setting)

    for kind in SETTINGS:
        state.attempt("a %s is not exported" % kind, read_setting, state,
                      source, now, kind, objects, now=now,
                      context=source.context)


def read_setting(state, source, now, kind, objects):
    """Adds the setting of one kind when it differs from the last one.

    source, now, objects: as for read_settings
    kind: that in SETTINGS
    """
    row = SETTINGS[kind]
    value = row.read(source.context)
    found = [item for item in objects if item.name in row.objects]

    if value is None:
        if row.name and any(item.printed for item in found):
            state.warn("a %s is of a kind that is not exported" % row.name)

        return

    last = source.latest.get(kind)
    hidden = is_hidden(kind, value, source, found)

    if stays(last, value, hidden):
        return

    if kind == "clef":
        warn_of_clef(state, source.context, value)

    is_second = last is not None and last.now.time == now.time
    colors = [object_color(item) for item in found if object_color(item)]
    add_setting(source, Setting(
        kind,
        Now(now.time if last else 0, now.grace if is_second else BEFORE_GRACE),
        value, hidden, colors[0] if colors else None))
