"""Reads the objects that go from one note to another: ties, slurs, bends,
arpeggios, hairpins and trills.
"""

from collections import defaultdict

from ..facts import Procedure, is_number, lookup
from ..model import Chord, Now, Pitch, items_without, make_item
from .helpers import (Line, chords_of, curve_type, end_of, event_value,
                      line_type, text_items)
from .state import object_color, object_side
from .text import object_pieces

# =========================================================================
# Lines from chord to chord, or from note to note
# =========================================================================

def line_reader(kind, owner_of, properties, link="span"):
    """Makes a reader that adds both ends of a line to what is at its ends.

    A line whose ends are one note is left out: LilyPond has divided it.
    owner_of: the method of State that finds what is at an end
    properties: returns those of the start, and those of both ends
    link: the name of the property that joins the ends
    """
    def add(state, line):
        """Adds both ends of the line."""
        left = end_of(line, "left")
        right = end_of(line, "right")
        start = owner_of(state, left)
        stop = owner_of(state, right)

        if start is None or stop is None:
            if left is not None and right is not None:
                state.warn("a %s without both ends is not exported"
                           % line.name)

            return

        # A glissando from a divided note goes to the note after it.
        if start is stop and kind == "glissando":
            stop = next_note(state, state.chord_of(left))

        if stop is None or start is stop:
            return

        own, shared = properties(line)
        from_grace = (isinstance(start, Chord) and start.is_grace
                      and start.time == stop.time)
        state.add_span(kind, start, stop,
                       {**shared, "color": object_color(line)}, own,
                       {"from_grace": from_grace}, link=link)

    return add


def next_note(state, chord):
    """Returns the first note of the chord after a chord, or None."""
    after = next(state.chord_voices[chord].chords_after(chord), None)
    return after.notes[0] if after and after.notes else None


def curve_properties(curve):
    """Returns the properties of a slur, for line_reader."""
    return {"side": object_side(curve), "line": curve_type(curve)}, {}


def tie_properties(tie):
    """Returns the properties of a tie, for line_reader.  One that is not
    printed still joins its notes."""
    return curve_properties(tie)[0], {"hidden": not tie.printed}


def glissando_properties(line):
    """Returns the properties of a glissando, for line_reader."""
    return {}, {"line": line_type(line)}


add_tie = line_reader("tie", lambda state, item: state.note_of(item),
                      tie_properties, "pair")
add_slur = line_reader("slur", lambda state, item: state.chord_of(item),
                       curve_properties)
add_glissando = line_reader(
    "glissando", lambda state, item: state.note_of(item),
    glissando_properties)


def half_tie_reader(kind):
    """Makes a reader for a tie with one end.

    kind: that of the item
    """
    def add(state, tie):
        """Gives the note at the end of the tie an item."""
        note = state.note_of(end_of(tie, "note-head"))

        if note is not None:
            note.items.append(make_item(kind, side=object_side(tie),
                                        color=object_color(tie)))

    return add


def add_bend(state, bend):
    """Gives each note at the start of a bend its interval: that to the note
    on the same line in the next chord."""
    style = bend.get("style")

    if style == "hold":
        state.warn("a held bend is not exported")
        return

    targets = {}

    for head in reversed(end_of(bend, "right").related("note-heads")):
        targets[head.get("staff-position")] = state.note_of(head)

    for head in end_of(bend, "left").related("note-heads"):
        note = state.note_of(head)
        target = targets.get(head.get("staff-position"))
        change = target.pitch.semitones - note.pitch.semitones if target else 0
        form = "release" if change < 0 else None

        if style in ("pre-bend", "pre-bend-hold"):
            form = "pre-bend"

        if change != 0:
            note.items.append(make_item("bend", semitones=change, form=form,
                                        color=object_color(bend)))


def add_arpeggio(state, arpeggio):
    """Gives the chords at an arpeggio its sign, or the outer notes of each
    staff the ends of a bracket."""
    heads = [head for stem in arpeggio.related("stems")
             for head in stem.related("note-heads")]
    chords = chords_of(state, heads)
    stencil = arpeggio.settings.get("stencil")
    drawn = stencil.name if isinstance(stencil, Procedure) else ""
    direction = arpeggio.get("arpeggio-direction")
    color = object_color(arpeggio)
    span = state.new_span()

    # One through several voices takes the place of theirs.
    if len(chords) > 1:
        for chord in chords:
            chord.items = items_without(chord.items, "arpeggio")

            for note in chord.notes:
                note.items = items_without(note.items, "non-arpeggio")

    if "bracket" in str(drawn) or "slur" in str(drawn):
        staffs = defaultdict(list)

        for chord in chords:
            staffs[state.chord_staffs[chord]].extend(chord.notes)

        for notes in staffs.values():
            notes.sort(key=lambda note: note.pitch.height if note.pitch else 0)

            for note, end in ((notes[0], "bottom"), (notes[-1], "top")):
                note.items.append(make_item("non-arpeggio", span=span, end=end,
                                            color=color))

        return

    if is_number(direction):
        direction = "up" if direction > 0 else "down"
    else:
        direction = None

    for chord in chords:
        chord.items.append(make_item("arpeggio", span=span, color=color,
                                     direction=direction))


# =========================================================================
# Lines with a time
# =========================================================================

def read_hairpin(state, hairpin):
    """Reads a hairpin.  The circle for silence is at its thin end."""
    is_up = hairpin.number("grow-direction", 1) > 0
    niente = hairpin.get("circled-tip") is True
    return Line("hairpin",
                {"grow": "crescendo" if is_up else "diminuendo",
                 "niente": is_up and niente, "side": object_side(hairpin)},
                {"niente": not is_up and niente})


def text_line_reader(start_text, stop_text):
    """Makes a reader for a text with a line: the texts at its ends, and
    dashes or a bracket.  Without a line it is only the texts.

    start_text, stop_text: functions that return the pieces for the ends
    """
    def read(state, line):
        """Reads the line and its texts."""
        style = line.get("style", "line")
        side = object_side(line)
        start = start_text(state, line)

        if style == "none":
            if line.end is not None:
                for item in text_items("words", stop_text(state, line),
                                       side=side, color=object_color(line)):
                    item.now = line.end
                    state.places[line].source.voice.items.append(item)

            return text_items("words", start, side=side)

        is_dashed = style == "dashed-line"
        return Line("dashes" if is_dashed else "bracket",
                    {"text": start, "side": side,
                     "line": None if is_dashed else line_type(line)},
                    {"text": stop_text(state, line)})

    return read


def bound_text(end):
    """Makes a function that returns the pieces of the text at an end of a
    line.

    end: left or right
    """
    def pieces(state, line):
        """Returns the pieces, or an empty list."""
        text = lookup(lookup(line.get("bound-details"), end), "text")
        return object_pieces(state, line, text) if text else []

    return pieces


def no_text(state, line):
    """Returns the pieces for a text that a line does not have."""
    return []


read_dynamic_line = text_line_reader(object_pieces, no_text)
read_text_line = text_line_reader(bound_text("left"), bound_text("right"))


def add_trill(state, line):
    """Adds a trill with a line to the notes at its ends."""
    place = state.places[line]
    start = state.chord_at(place)
    voice = state.chord_voices.get(start)

    # Without an end the line goes to the end of the voice.
    end = line.end or Now(float("inf"), 0)
    stop = voice.last_chord(end) if voice else None

    if stop is None:
        state.warn("a trill line without both ends is not exported")
        return

    pitch = event_value(line, "pitch")
    semitones = alteration = None

    if isinstance(pitch, Pitch) and start.notes:
        semitones = pitch.semitones - start.notes[0].pitch.semitones

    for item in state.caused[line.event]:
        if item.name == "TrillPitchAccidental" and item.printed:
            alteration = item.get("alteration")

    # A semitones of 0 says something, so it is not left out.
    state.add_span("trill", start, stop, {"color": object_color(line)},
                   {"side": object_side(line),
                    "semitones": semitones, "alteration": alteration},
                   stop_now=end)
