"""Makes the <notations> of a note.

MARKS has a row for each mark that LilyPond knows by a name, and NOTATIONS one
for each other kind of item.  A row names the group inside <notations> in
which the element stands, or None when it stands there directly.
"""

from collections import namedtuple

from .pitches import accidental_name
from .spans import pool_of
from .xml import element

# =========================================================================
# Marks
# =========================================================================

Mark = namedtuple("Mark", "group element attributes", defaults=({},))

MARKS = {
    "accent": Mark("articulations", "accent"),
    "staccato": Mark("articulations", "staccato"),
    "tenuto": Mark("articulations", "tenuto"),
    "staccatissimo": Mark("articulations", "staccatissimo"),
    "marcato": Mark("articulations", "strong-accent"),
    "portato": Mark("articulations", "detached-legato"),
    "espressivo": Mark("articulations", "soft-accent"),
    "upbow": Mark("technical", "up-bow"),
    "downbow": Mark("technical", "down-bow"),
    "flageolet": Mark("technical", "harmonic"),
    "open": Mark("technical", "open-string"),
    "halfopen": Mark("technical", "half-muted"),
    "stopped": Mark("technical", "stopped"),
    "snappizzicato": Mark("technical", "snap-pizzicato"),
    "thumb": Mark("technical", "thumb-position"),
    "heel": Mark("technical", "heel"),
    "lheel": Mark("technical", "heel"),
    "rheel": Mark("technical", "heel"),
    "varheel": Mark("technical", "heel"),
    "toe": Mark("technical", "toe"),
    "ltoe": Mark("technical", "toe"),
    "rtoe": Mark("technical", "toe"),
    "vartoe": Mark("technical", "toe"),
    "trill": Mark("ornaments", "trill-mark"),
    "turn": Mark("ornaments", "turn"),
    "reverseturn": Mark("ornaments", "inverted-turn"),
    "haydnturn": Mark("ornaments", "haydn"),
    "slashturn": Mark("ornaments", "turn", {"slash": True}),
    "prall": Mark("ornaments", "inverted-mordent"),
    "mordent": Mark("ornaments", "mordent"),
    "prallprall": Mark("ornaments", "inverted-mordent", {"long": True}),
    "bachschleifer": Mark("ornaments", "schleifer"),
}

# On a wind instrument and on a drum an open mark is not an open string.
BLOWN_OPEN = Mark("technical", "open")

FERMATAS = {
    "fermata": "normal", "shortfermata": "angled",
    "veryshortfermata": "double-angled", "longfermata": "square",
    "verylongfermata": "double-square", "henzeshortfermata": "half-curve",
    "henzelongfermata": "double-dot",
}

# The symbols of marks that have no element of their own.
SYMBOLS = {
    "prallmordent": "ornamentPrecompTrillWithMordent",
    "signumcongruentiae": "mensuralSignumUp",
}


def other_mark(name):
    """Returns the Mark for a name without a row, whose element has the name
    as its text."""
    if any(part in name for part in ("prall", "mordent", "turn")):
        return Mark("ornaments", "other-ornament")

    if name in ("halfopenvertical", "heelcircle"):
        return Mark("technical", "other-technical")

    return Mark("articulations", "other-articulation")


def mark_notation(item, is_blown):
    """Returns the group and the element for a mark.

    is_blown: whether an open mark is no open string
    """
    name = item["name"]

    if name in FERMATAS:
        return None, element(
            "fermata", FERMATAS[name], color=item["color"],
            type="inverted" if item["side"] == "below" else None)

    row = MARKS.get(name)
    content = None

    if is_blown and name == "open":
        row = BLOWN_OPEN
    elif name == "flageolet":
        content = element("natural")
    elif row is None:
        row = other_mark(name)
        content = name

    return row.group, element(row.element, content, placement=item["side"],
                              color=item["color"], smufl=SYMBOLS.get(name),
                              **row.attributes)


# =========================================================================
# Other kinds of items
# =========================================================================
#
# Each function gets the item, a dictionary with the placement, number and
# color of its element, and a function for warnings.  It returns the element
# or a list of elements.


def line_attributes(item):
    """Returns the type of the end of a line, and at its start its look."""
    is_start = item["type"] == "start"
    return {"type": item["type"],
            "line_type": item["line"] if is_start else None}


def make_line(name):
    """Makes a function for a line whose element has only attributes."""
    return lambda item, common, warn: element(name, **line_attributes(item),
                                              **common)


def make_text(name):
    """Makes a function for an element with the text of the item."""
    return lambda item, common, warn: element(name, item["text"], **common)


def make_tie(item, common, warn):
    """Returns the sign of a tie, unless LilyPond does not print it."""
    if item["hidden"]:
        return []

    return element("tied", **line_attributes(item), **common)


def make_half_tie(tie_type):
    """Makes a function for a tie with one end."""
    return lambda item, common, warn: element("tied", type=tie_type, **common)


def make_glissando(item, common, warn):
    """Returns the element for a glissando: a wavy one has its own name."""
    return element(pool_of(item), **line_attributes(item), **common)


def make_arpeggio(item, common, warn):
    """Returns the element for an arpeggio."""
    return element("arpeggiate", direction=item["direction"], **common)


def make_non_arpeggio(item, common, warn):
    """Returns the element for an end of the bracket before a chord."""
    return element("non-arpeggiate", type=item["end"], **common)


def make_trill(item, common, warn):
    """Returns the elements for an end of a trill line."""
    semitones = item["semitones"]
    step = {0: "unison", 1: "half", 2: "whole"}.get(semitones)
    line = element("wavy-line", type=item["type"], **common)

    if semitones is not None and step is None:
        warn("the interval of a trill is not exported")

    if item["type"] != "start":
        return line

    accidental = None

    if item["alteration"] is not None:
        accidental = element("accidental-mark",
                             accidental_name(item["alteration"]))

    return [element("trill-mark", placement=common["placement"],
                    color=common["color"], trill_step=step),
            accidental, line]


def make_accidental_mark(item, common, warn):
    """Returns the element for an accidental above or below the note."""
    return element("accidental-mark", accidental_name(item["alteration"]),
                   **common)


def make_tuplet(item, common, warn):
    """Returns the element for an end of a tuplet.  It has no color of its
    own, but its numbers do."""
    numbers = [element(name, element("tuplet-number", item[key],
                                     color=common["color"]))
               for name, key in (("tuplet-actual", "actual"),
                                 ("tuplet-normal", "normal"))
               if item[key] is not None]
    return element("tuplet", numbers, type=item["type"],
                   placement=common["placement"], number=common["number"],
                   bracket=item["bracket"], show_number=item["number"])


def make_tremolo(item, common, warn):
    """Returns the element for a tremolo on one note."""
    return element("tremolo", item["strokes"], type="single", **common)


def make_note_tremolo(item, common, warn):
    """Returns the element for a tremolo between two notes."""
    return element("tremolo", item["strokes"], type=item["type"])


def make_bend(item, common, warn):
    """Returns the element for a bend."""
    return element("bend", element("bend-alter", item["semitones"]),
                   item["form"] and element(item["form"]),
                   color=common["color"])


def make_harmonic(item, common, warn):
    """Returns the element for a note that is touched for a harmonic."""
    return element("harmonic", element("touching-pitch"), **common)


def make_breath(item, common, warn):
    """Returns the element for a breath mark."""
    names = {"comma": "comma", "tickmark": "tick", "upbow": "upbow"}
    return element("breath-mark", names.get(item["type"]), **common)


def make_caesura(item, common, warn):
    """Returns the element for a caesura."""
    is_curved = item["type"] == "curvedcaesura"
    return element("caesura", "curved" if is_curved else "normal", **common)


def make_bend_after(item, common, warn):
    """Returns the element for a fall or doit."""
    return element("doit" if item["direction"] == "up" else "falloff",
                   **common)


# The kinds of items that are written elsewhere in the <note>.
NOT_NOTATIONS = (
    "accidental", "beam", "cue", "height", "hidden", "lyric", "notehead",
    "parentheses", "rest", "slash", "stem")

Notation = namedtuple("Notation", "group make")

NOTATIONS = {
    "tie": Notation(None, make_tie),
    "let-ring": Notation(None, make_half_tie("let-ring")),
    "repeat-tie": Notation(None, make_half_tie("stop")),
    "slur": Notation(None, make_line("slur")),
    "glissando": Notation(None, make_glissando),
    "arpeggio": Notation(None, make_arpeggio),
    "non-arpeggio": Notation(None, make_non_arpeggio),
    "accidental-mark": Notation(None, make_accidental_mark),
    "tuplet": Notation(None, make_tuplet),
    "trill": Notation("ornaments", make_trill),
    "tremolo": Notation("ornaments", make_tremolo),
    "note-tremolo": Notation("ornaments", make_note_tremolo),
    "bend": Notation("technical", make_bend),
    "harmonic": Notation("technical", make_harmonic),
    "fingering": Notation("technical", make_text("fingering")),
    "string": Notation("technical", make_text("string")),
    "tab-string": Notation("technical", make_text("string")),
    "fret": Notation("technical", make_text("fret")),
    "pluck": Notation("technical", make_text("pluck")),
    "breath": Notation("articulations", make_breath),
    "caesura": Notation("articulations", make_caesura),
    "bend-after": Notation("articulations", make_bend_after),
}


# =========================================================================
# All notations of a note
# =========================================================================

def in_line_order(items):
    """Returns items so that lines end before others start, but one that
    starts and ends at the same note starts first."""
    starting = {item["span"] for item in items if item["type"] == "start"}

    def rank(item):
        """Returns the place of an item."""
        # It is the end of a tie, and another tie can start at the note.
        if item.kind == "repeat-tie":
            return -1

        if item["span"] is None:
            return 0

        if item["type"] != "stop":
            return 1

        return 2 if item["span"] in starting else 0

    return sorted(items, key=rank)


def notations_element(items, numbers, is_blown, warn):
    """Returns the <notations> for the items of a note, or None without any.

    numbers: the SpanNumbers of the part
    is_blown: whether an open mark is no open string
    warn: called with the text of a warning
    """
    groups = {None: [], "ornaments": [], "technical": [], "articulations": []}

    for item in in_line_order(items):
        if item.kind == "mark":
            group, made = mark_notation(item, is_blown)
            groups[group].append(made)
            continue

        if item.kind in NOT_NOTATIONS:
            continue

        row = NOTATIONS[item.kind]
        number = numbers.number(item)

        # A line for which there is no number is left out.
        if item["span"] is not None and number is None:
            continue

        common = {"placement": item["side"], "number": number,
                  "color": item["color"]}
        made = row.make(item, common, warn)
        groups[row.group] += made if isinstance(made, list) else [made]

    direct = groups.pop(None)
    grouped = [element(name, content) for name, content in groups.items()
               if content]
    return element("notations", direct, grouped) if direct or grouped else None
