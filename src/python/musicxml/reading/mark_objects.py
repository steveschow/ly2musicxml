"""Reads the objects for marks at a note: articulations, fingerings, breaths
and texts.
"""

from ..facts import Markup, lookup
from ..model import Piece, make_item
from .frets import markup_frame
from .helpers import event_value, raw_text, text_items
from .state import is_from, object_color, object_side
from .text import PLAIN, object_pieces

# =========================================================================
# Marks
# =========================================================================

SIGNS = {"segno": "segno", "coda": "coda", "varcoda": "codaSquare"}


def read_script(state, script):
    """Reads an articulation or another sign at a note."""
    place = state.places[script]
    name = event_value(script, "articulation-type")
    side = object_side(script)

    if name is None:
        # The sign of a drum belongs to it, and not to the chord.
        if place.drum_sign is not None and place.note is not None:
            place.note.items.append(make_item(
                "mark", name=place.drum_sign, side=side,
                color=object_color(script)))

        return []

    if name in SIGNS:
        place.source.voice.items.append(make_item(
            "words", place.now, text=[Piece("symbol", SIGNS[name], PLAIN)],
            side=side, color=object_color(script)))
        return []

    return [make_item("mark", name=name, side=side)]


def has_text(content, text):
    """Returns whether a string is anywhere in a text or list."""
    if isinstance(content, Markup):
        content = content.arguments

    if isinstance(content, list):
        return any(has_text(part, text) for part in content)

    return content == text


def text_reader(kind):
    """Makes a reader for a short text at a note.

    kind: that of the item
    """
    def read(state, item):
        """Reads the text and its side."""
        return [make_item(kind, text=raw_text(state, item.get("text")),
                          side=object_side(item))]

    return read


read_finger = text_reader("fingering")


def read_fingering(state, fingering):
    """Reads a fingering, as which LilyPond also treats a thumb sign."""
    if has_text(event_value(fingering, "text"), "scripts.thumb"):
        return [make_item("mark", name="thumb", side=object_side(fingering))]

    return read_finger(state, fingering)


def read_string_number(state, item):
    """Reads the number of a string."""
    return [make_item("string", text=event_value(item, "string-number"),
                      side=object_side(item))]


def read_stem_tremolo(state, tremolo):
    """Reads the strokes of a tremolo on one note."""
    strokes = tremolo.number("flag-count")
    return [make_item("tremolo", strokes=strokes)] if strokes > 0 else []


def read_bend_after(state, bend):
    """Reads a fall or doit."""
    is_down = (event_value(bend, "delta-step") or 0) < 0
    return [make_item("bend-after", direction="down" if is_down else "up")]


def chord_ending_at(state, place):
    """Returns the note to which a breath or caesura belongs: the one that
    ends there in its voice, or else the last one before it on the staff."""
    before = place.voice.last_chord(place.now) if place.voice else None

    if before is not None and (before.is_grace
                               or before.end == place.now.time):
        return before

    return state.chord_before(place)


def add_breath(state, sign):
    """Gives the note before a breath or caesura that sign."""
    place = state.places[sign]
    chord = chord_ending_at(state, place)

    if chord is None:
        state.warn("a breath or caesura before the first note of a staff is "
                   "not exported")
        return

    kind = "caesura" if is_from(sign.event, "caesura-event") else "breath"
    mark_type = place.mark_type

    if isinstance(mark_type, list):
        mark_type = lookup(mark_type, "breath")

    chord.items.append(make_item(kind, type=mark_type, side=object_side(sign),
                                 color=object_color(sign)))


def add_caesura_script(state, script):
    """Gives the note before a caesura the marks on it.

    Those that LilyPond makes itself all have the caesura as their event; the
    first of them adds them all.
    """
    place = state.places[script]
    chord = chord_ending_at(state, place)
    name = event_value(script, "articulation-type")

    if chord is None:
        return

    if name is not None:
        names = [name]
    elif script is next(item for item in state.caused[script.event]
                        if item.name == "CaesuraScript"):
        names = lookup(place.mark_type, "scripts", [])
    else:
        names = []

    for name in names:
        chord.items.append(make_item("mark", name=name,
                                     side=object_side(script),
                                     color=object_color(script)))


# =========================================================================
# Texts
# =========================================================================

def read_text(state, item):
    """Reads a text.  A chord diagram in it is an item of the staff."""
    pieces = object_pieces(state, item, diagrams=True)
    place = state.places[item]

    for piece in pieces:
        if piece.kind != "diagram":
            continue

        frame = markup_frame(*piece.value)

        if frame is None:
            state.warn("an empty chord diagram is not exported")
        else:
            state.staff_of_place(place).staff.items.append(make_item(
                "chord-diagram", place.now, frame=frame,
                side=object_side(item)))

    return text_items("words",
                      [piece for piece in pieces if piece.kind != "diagram"],
                      side=object_side(item))


def read_dynamic(state, dynamic):
    """Reads a dynamic sign."""
    return text_items("dynamic",
                      object_pieces(state, dynamic, styles=("dynamic",)),
                      side=object_side(dynamic))
