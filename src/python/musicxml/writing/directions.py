"""Makes the <direction> elements: texts, dynamics, speeds and the lines that
are not part of a note."""

from fractions import Fraction
from itertools import groupby

from .pitches import type_name
from .xml import element, flat, value_text

# =========================================================================
# Pieces of a text
# =========================================================================

# The dynamics that have an element of their own.
DYNAMICS = ("p pp ppp pppp ppppp pppppp f ff fff ffff fffff ffffff mp mf sf "
            "sfp sfpp fp rf rfz sfz sffz fz n pf sfzp").split()

# Each enclosure, by the frame around a text.
ENCLOSURES = {"box": "rectangle", "circle": "circle", "oval": "oval"}


def font_attributes(styles):
    """Returns the attributes for italic and bold."""
    return {"font_style": "italic" if "italic" in styles else None,
            "font_weight": "bold" if "bold" in styles else None}


def style_attributes(styles):
    """Returns the attributes for all styles of a text."""
    enclosure = next((ENCLOSURES[name] for name in ENCLOSURES
                      if name in styles), None)
    return {**font_attributes(styles), "enclosure": enclosure}


def beat_elements(written):
    """Returns the elements for the note of a metronome mark."""
    return [element("beat-unit", type_name(written)),
            [element("beat-unit-dot") for _ in range(written.dots)]]


def make_words(piece, color):
    """Returns the element for words."""
    return element("words", piece.value, **style_attributes(piece.styles),
                   color=color)


def make_symbol(piece, color):
    """Returns the element for a symbol."""
    enclosure = style_attributes(piece.styles)["enclosure"]
    return element("symbol", piece.value, enclosure=enclosure, color=color)


def make_dynamic(piece, color):
    """Returns the element for a dynamic sign."""
    if piece.value in DYNAMICS:
        sign = element(piece.value)
    else:
        sign = element("other-dynamics", piece.value)

    return element("dynamics", sign, color=color)


def tempo_text(number):
    """Returns a number of a tempo as text, with at most 4 decimals."""
    return value_text(round(Fraction(number), 4))


def make_metronome(piece, color):
    """Returns the element for a speed."""
    speed = piece.value
    numbers = tempo_text(speed.low)

    if speed.high is not None:
        numbers += "-" + tempo_text(speed.high)

    return element("metronome", beat_elements(speed.written),
                   element("per-minute", numbers),
                   parentheses=speed.parentheses, color=color)


def metronome_note(sign):
    """Returns the element for a note in an equation of rhythms."""
    beams = [element("metronome-beam", level, number=number)
             for number, level in enumerate(sign.levels, 1)]
    tuplet = None

    if sign.tuplet is not None:
        tuplet = element("metronome-tuplet",
                         element("actual-notes", sign.tuplet.actual),
                         element("normal-notes", sign.tuplet.normal),
                         type=sign.tuplet.type)

    return element("metronome-note",
                   element("metronome-type", type_name(sign.written)),
                   [element("metronome-dot")
                    for _ in range(sign.written.dots)],
                   beams,
                   [element("metronome-tied", type=tie) for tie in sign.ties],
                   tuplet)


def make_equation(piece, color):
    """Returns the element for an equation of notes.  With one note on each
    side it has a simple form."""
    left, right = piece.value

    if len(left) == len(right) == 1:
        content = [beat_elements(sign.written) for sign in left + right]
    else:
        content = [[metronome_note(sign) for sign in left],
                   element("metronome-relation", "equals"),
                   [metronome_note(sign) for sign in right]]

    return element("metronome", content, color=color)


def make_harp(piece, color):
    """Returns the element for the pedals of a harp."""
    return element("harp-pedals",
                   [element("pedal-tuning", element("pedal-step", step),
                            element("pedal-alter", alteration))
                    for step, alteration in zip("DCBEFGA", piece.value)],
                   color=color)


PIECES = {"words": make_words, "symbol": make_symbol,
          "dynamic": make_dynamic, "metronome": make_metronome,
          "equation": make_equation, "harp": make_harp}


# =========================================================================
# Texts
# =========================================================================
#
# The functions for texts return a list with the content of each
# <direction-type>.


def text_types(pieces, color):
    """Returns the types for a text: words and symbols together, and
    everything else on its own."""
    result = []

    for is_words, group in groupby(
            pieces, lambda piece: piece.kind in ("words", "symbol")):
        made = [PIECES[piece.kind](piece, color) for piece in group
                if piece.kind in PIECES]
        result += [made] if is_words else [[part] for part in made]

    return result


def sign_types(pieces, color):
    """Returns the types for a text of only segnos or only codas, which are
    elements of their own, or None."""
    names = {piece.value if piece.kind == "symbol" else None
             for piece in pieces}

    for name, symbols in (("segno", {"segno"}),
                          ("coda", {"coda", "codaSquare"})):
        if names and names <= symbols:
            return [[element(name, color=color) for _ in pieces]]

    return None


def words_types(item):
    """Returns the types for a text."""
    pieces = item["text"]
    return (sign_types(pieces, item["color"])
            or text_types(pieces, item["color"]))


def rehearsal_types(item):
    """Returns the types for a rehearsal mark."""
    pieces = item["text"]

    if any(piece.kind != "words" for piece in pieces):
        return words_types(item)

    result = []

    for piece in pieces:
        attributes = style_attributes(piece.styles)
        attributes["enclosure"] = attributes["enclosure"] or "none"
        result.append(element("rehearsal", piece.value, **attributes,
                              color=item["color"]))

    return [result]


# =========================================================================
# Lines
# =========================================================================
#
# These functions get the item and the number of its line.


def hairpin_types(item, number):
    """Returns the types for an end of a hairpin."""
    is_start = item["type"] == "start"
    return [[element("wedge", type=item["grow"] if is_start else "stop",
                     number=number, niente=item["niente"],
                     color=item["color"])]]


def text_line_types(item, line):
    """Returns the types for an end of a line with its text before it.

    line: the element for that end
    """
    return text_types(item["text"] or [], item["color"]) + [[line]]


def dashes_types(item, number):
    """Returns the types for an end of a text with dashes."""
    return text_line_types(item, element(
        "dashes", type=item["type"], number=number, color=item["color"]))


def bracket_types(item, number):
    """Returns the types for an end of a text with another line."""
    return text_line_types(item, element(
        "bracket", type=item["type"], number=number, line_end="none",
        line_type=item["line"], color=item["color"]))


def octave_types(item, number):
    """Returns the types for an end of an octave line.  Its type says where
    the written notes are, which is the other way."""
    octaves = item["number"]
    line_type = "stop"

    if item["type"] == "start":
        line_type = "down" if octaves > 0 else "up"

    return [[element("octave-shift", type=line_type, number=number,
                     size=7 * abs(octaves) + 1, color=item["color"])]]


def pedal_types(item, number):
    """Returns the types for a sign or line of a pedal."""
    has_line = item["style"] in ("bracket", "mixed")
    is_sostenuto = item.kind == "sostenuto" and item["type"] == "start"
    return [[element("pedal",
                     type="sostenuto" if is_sostenuto else item["type"],
                     number=number, line="yes" if has_line else "no",
                     sign="no" if item["style"] == "bracket" else "yes",
                     color=item["color"])]]


# =========================================================================
# Directions
# =========================================================================

# A function for each kind of text, and one for each kind of line.
TEXTS = {"words": words_types, "rehearsal": rehearsal_types,
         "dynamic": words_types, "tempo": words_types}
LINES = {"hairpin": hairpin_types, "dashes": dashes_types,
         "bracket": bracket_types, "octave-line": octave_types,
         "sustain": pedal_types, "sostenuto": pedal_types}


def direction_element(item, number, voice, staff):
    """Returns the <direction> for an item, or only its <sound> when it has
    nothing to print, or None.

    number: that of its line, or None
    voice, staff: the numbers that are written, or None
    """
    sound = None
    types = []

    if item["speed"] is not None or item["sound"]:
        speed = item["speed"]
        tempo = None if speed is None else tempo_text(speed)
        sound = element("sound", tempo=tempo, **(item["sound"] or {}))

    if item.kind in TEXTS:
        types = TEXTS[item.kind](item)
    elif item.kind in LINES:
        if number is not None:
            types = LINES[item.kind](item, number)
    elif item.kind not in ("sound", "speed"):
        raise ValueError("no element for an item of the kind " + item.kind)

    if not types:
        return sound

    if item["height"] is not None:
        for part in flat(types):
            part.attributes["default-y"] = item["height"]

    return element("direction",
                   [element("direction-type", content) for content in types],
                   voice is not None and element("voice", voice),
                   staff is not None and element("staff", staff), sound,
                   placement=item["side"], directive=item.kind == "tempo")
