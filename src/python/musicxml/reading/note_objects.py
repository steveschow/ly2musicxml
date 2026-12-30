"""Reads the objects of notes and rests: noteheads, accidentals, stems and
beams.
"""

from ..beams import beam_levels
from ..facts import Pair, Procedure, is_number
from ..model import Now, make_item
from .helpers import chords_of, end_of, raw_text
from .state import is_from, object_color, object_side

# =========================================================================
# Notes and rests
# =========================================================================

def read_notehead(state, head):
    """Reads a notehead: its style, and its place on the staff."""
    style = head.get("style")
    note = state.note_of(head)

    if note is not None and note.place is not None:
        note.place = note.place._replace(
            position=round(head.number("staff-position")))

    # A function draws the head of some instruments, which is a cross.
    if isinstance(style, Procedure):
        style = "cross"

    return [make_item("notehead",
                      style=style if isinstance(style, str) else None)]


def read_tab_notehead(state, head):
    """Reads a number in a tablature: its text is the fret, and its line the
    string.  A cross or something else is no fret."""
    place = state.places[head]
    staff = state.staff_at(place.source, place.now)
    lines = next(setting.value.lines
                 for setting in reversed(staff.staff.settings)
                 if setting.kind == "form"
                 and setting.now.time <= place.now.time)
    text = raw_text(state, head.get("text"))
    result = read_notehead(state, head)
    string = int(lines + 1 - head.number("staff-position")) // 2
    result.append(make_item("tab-string", text=string))

    if head.get("parenthesized") is True:
        result.append(make_item("parentheses"))

    if text.isdigit():
        result.append(make_item("fret", text=int(text)))

    return result


def read_rest(state, rest):
    """Reads a rest."""
    return [make_item("rest")]


def read_bar_rest(state, rest):
    """Reads a rest of whole measures.  LilyPond prints several as one when it
    compresses them."""
    place = state.places[rest]
    chord = place.chord
    first = state.bars.get(place.now.time)
    after = state.bars.get(chord.end) if chord else None
    measures = after - first if None not in (first, after) else 1

    if rest.number("measure-count", 1) > 1 and measures > 1 and rest.printed:
        staff = state.staff_at(place.source, place.now)
        staff.staff.items.append(make_item(
            "multiple-rest", Now(place.now.time, 0), measures=measures))

    return read_rest(state, rest)


def read_accidental(state, accidental):
    """Reads an accidental, unless it belongs to a tie at a line break."""
    if accidental.related("tie"):
        return []

    return [make_item("accidental", alteration=accidental.get("alteration"),
                      parentheses=accidental.get("parenthesized") is True)]


def read_accidental_mark(state, accidental):
    """Reads an accidental above or below the note."""
    return [make_item("accidental-mark",
                      alteration=accidental.get("alteration"),
                      side=object_side(accidental))]


def add_parentheses(state, parentheses):
    """Gives the notes in parentheses these."""
    for element in parentheses.related("elements"):
        if element.name in ("NoteHead", "TabNoteHead"):
            note = state.note_of(element)

            if note is not None:
                note.items.append(make_item("parentheses"))
        elif element.name not in ("Accidental", "AccidentalCautionary"):
            state.warn("parentheses around a %s are not exported"
                       % element.name)


def add_flag(state, flag):
    """Gives a grace note the slash through its flag."""
    chord = state.chord_of(end_of(flag, "x-parent"))

    if chord is not None and flag.get("stroke-style") == "grace":
        chord.items.append(make_item("slash"))


# =========================================================================
# Stems and beams
# =========================================================================

def add_stem(state, stem):
    """Gives all chords on a stem its direction.

    Written says that the score has set it.  LilyPond itself sets that of all
    grace notes, up.
    """
    heads = stem.related("note-heads")
    chords = chords_of(state, heads)
    direction = stem.settings.get("direction")
    is_set = is_number(direction) and direction != 0
    color = object_color(stem)
    written = True

    if not chords:
        return

    # A beam finds its chords by the places of its stems.
    state.places[stem] = state.places[heads[0]]

    if not stem.printed:
        name, color = "none", None
    elif is_set and not (chords[0].is_grace and direction > 0):
        name = "up" if direction > 0 else "down"
    elif stem.get("chosen-direction") is not None:
        name = "down" if stem.get("chosen-direction") < 0 else "up"
        written = False
    else:
        return

    for chord in chords:
        chord.items.append(make_item("stem", direction=name, written=written,
                                     color=color))


def add_missing_stems(state):
    """Marks the notes for which LilyPond makes no stem at all."""
    with_stem = {state.chord_of(head) for stem in state.named["Stem"]
                 for head in stem.related("note-heads")}
    heads = (state.named["NoteHead"] + state.named["TabNoteHead"]
             + state.named["ClusterSpannerBeacon"])

    for chord in dict.fromkeys(map(state.chord_of, heads)):
        if chord is not None and chord not in with_stem:
            chord.items.append(make_item("stem", direction="none",
                                         written=True))


def add_beam(state, beam):
    """Gives each chord under a beam the levels of the beam there."""
    stems = [stem for stem in beam.related("stems")
             if stem.related("note-heads") and state.chord_of(stem)]
    growth = beam.number("grow-direction")

    # The beams of a tremolo are its strokes.
    if len(stems) < 2 or is_from(beam.event, "tremolo-span-event"):
        return

    sides = []

    for stem in stems:
        beaming = stem.get("beaming")

        # LilyPond has a list of levels to the left and one to the right.
        if isinstance(beaming, Pair):
            left, right = beaming
        elif beaming:
            left, right = beaming[0], beaming[1:]
        else:
            left, right = [], []

        sides.append((len(left or []), len(right or [])))

    group = state.new_span()
    fan = None

    if growth != 0:
        fan = "accel" if growth > 0 else "rit"

    for stem, levels in zip(stems, beam_levels(sides)):
        state.chord_of(stem).items.append(make_item(
            "beam", levels=levels, group=group, size=len(stems),
            written=(beam.event is not None
                     and beam.event.classes[0] == "beam-event"),
            color=object_color(beam), fan=fan if stem is stems[0] else None))
