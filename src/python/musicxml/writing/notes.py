"""Makes the <note> elements."""

from ..arranging.pieces import CHORD_WIDE
from ..model import Pitch, find_item, items_of, items_without, make_item
from .directions import font_attributes
from .notations import notations_element
from .pitches import accidental_name, pitch_elements, type_name
from .xml import element

# =========================================================================
# Noteheads and places
# =========================================================================

# LilyPond's styles of noteheads.  Those not here change only the drawing.
NOTEHEADS = {"cluster": "cluster", "cross": "x", "xcircle": "circle-x",
             "diamond": "diamond", "triangle": "triangle", "slash": "slash"}

# The names of the shapes in solmization, which LilyPond has in several looks.
SHAPES = {"do": "do", "re": "re", "mi": "mi", "fa": "fa", "sol": "so",
          "la": "la", "ti": "ti"}
SHAPE_LOOKS = ("Thin", "Mirror", "Funk", "Walker")


def notehead_name(style, written):
    """Returns the name for a style of LilyPond, or None.

    style: a string or None
    written: the Written value of the note, or None
    """
    if style is None:
        return None

    if style in NOTEHEADS:
        return NOTEHEADS[style]

    if style.startswith("harmonic"):
        return "diamond"

    # Old notation has diamonds from the whole note on.
    if style.endswith("mensural") or style.startswith("petrucci"):
        return "diamond" if written and written.log >= 0 else None

    for look in SHAPE_LOOKS:
        if style.endswith(look):
            style = style[:-len(look)]
            break

    return SHAPES.get(style)


# The height of the note on the line of each clef.  Others have no pitches.
CLEF_HEIGHTS = {"G": 32, "F": 24, "C": 28}

# The height of the lowest line without such a clef: E4.
LOWEST_LINE = 30


def has_pitches(clef):
    """Returns whether the lines of a clef have pitches.

    clef: a Clef, or None
    """
    return clef is not None and clef.sign in CLEF_HEIGHTS


def is_unpitched(note, clef):
    """Returns whether a note is written as <unpitched>: one with a place of
    its own that is a drum or has a clef without pitches."""
    return note.place is not None and (note.pitch is None
                                       or not has_pitches(clef))


def place_element(note, clef):
    """Returns the <pitch> or <unpitched> for a note that is printed at a
    place of its own.

    It is a pitch when the clef has pitches, and its own pitch when that is
    its place.
    clef: the Clef, or None
    """
    height = LOWEST_LINE

    if has_pitches(clef):
        height = (CLEF_HEIGHTS[clef.sign] + 7 * clef.octaves - clef.position
                  - (clef.lines - 1))

    octave, step = divmod(note.place.position + note.place.middle + height, 7)
    printed = Pitch(step, 0, octave)

    if is_unpitched(note, clef):
        return element("unpitched", pitch_elements(printed, "display-"))

    if note.pitch.height == printed.height:
        return element("pitch", pitch_elements(note.pitch))

    return element("pitch", pitch_elements(printed))


# =========================================================================
# Tremolos and lyrics
# =========================================================================

def with_strokes(items, piece):
    """Returns the items of a piece with the strokes of its tremolos.

    The strokes of a tremolo and the flags of a note give the speed together,
    and a piece of a note can have other flags than the note.
    """
    own = piece.written.flags if piece.written else 0
    result = []

    for item in items:
        if item.kind == "tremolo":
            strokes = item["strokes"] + piece.chord.written.flags - own
        elif item.kind == "note-tremolo":
            strokes = item["tremolo"].bit_length() - 3 - own
        else:
            result.append(item)
            continue

        if strokes > 0:
            result.append(item.but(strokes=strokes))

    return result


def syllable_element(item, does_extend):
    """Returns the <lyric> for a syllable.

    does_extend: whether an extender starts at it
    """
    names = {(False, False): "single", (False, True): "begin",
             (True, True): "middle", (True, False): "end"}
    texts = []

    for text in item["texts"]:
        if texts:
            texts.append(element("elision", "\u203f"))

        texts.append(element("text", text, **font_attributes(item["styles"])))

    return element(
        "lyric",
        element("syllabic", names[bool(item["before"]), bool(item["after"])]),
        texts, does_extend and element("extend", type="start",
                                     color=item["extend_color"]),
        number=item["number"], placement=item["side"], color=item["color"])


def lyric_elements(items):
    """Returns the <lyric> elements of a note.  An extender that ends on its
    own note is left out."""
    syllables = {item["number"] for item in items if item["type"] is None}
    ends = {item["number"] for item in items if item["type"] == "stop"}
    result = []

    for item in sorted(items, key=lambda item: item["number"]):
        number = item["number"]

        if item["type"] is None:
            result.append(syllable_element(
                item, item["extends"] and number not in ends))
        elif number not in syllables:
            result.append(element("lyric", element("extend", type="stop",
                                                   color=item["color"]),
                                  number=number, placement=item["side"]))

    return result


# =========================================================================
# Notes
# =========================================================================

# The largest number of a beam that MusicXML has.
MOST_BEAMS = 8


class NoteWriter:
    """Makes the <note> elements of a part."""

    def __init__(self, part_id, instruments, are_listed, divisions, numbers,
                 options, warn):
        """part_id: that of the part
        instruments: the PartInstruments
        are_listed: whether the part has a list of its instruments
        divisions: those of a quarter note
        numbers: the SpanNumbers of the part
        options: the value of each option
        warn: called with the text of a warning
        """
        self.part_id = part_id
        self.instruments = instruments
        self.are_listed = are_listed
        self.divisions = divisions
        self.numbers = numbers
        self.options = options
        self.warn = warn

    def elements(self, entry):
        """Returns the elements for the notes of a piece, or for its rest.

        entry: the Entry of a ChordPiece
        """
        notes = entry.content.notes or [(None, [])]
        return [self.note_element(entry, note, items, is_first=index == 0)
                for index, (note, items) in enumerate(notes)]

    def is_wanted(self, option, item):
        """Returns whether an option wants a beam or the direction of a stem.

        option: the name of the option
        """
        choice = self.options[option]
        return choice == "all" or (choice == "written" and item["written"])

    def note_element(self, entry, note, own_items, is_first):
        """Returns the element for a note or rest.

        entry: that of the piece
        note: a Note, or None for a rest
        own_items: those of the note at this piece
        is_first: whether it is the first note of the chord, which has the
            items of the chord
        """
        piece = entry.content
        chord = piece.chord
        written = piece.written
        chord_items = (piece.items if is_first
                       else items_of(piece.items, *CHORD_WIDE))
        items = own_items + chord_items

        def find(kind):
            """Returns the item of a kind, first that of the note itself."""
            return find_item(own_items, kind) or find_item(chord_items, kind)

        type_of_note = type_name(written) if written else None

        if written and type_of_note is None:
            self.warn("a note value that has no name in MusicXML is written "
                      "without it")

        ties = self.ties(piece, note, items)
        is_cue = note is not None and find("cue") is not None
        rest = find("rest")
        others = with_strokes(items_without(items, "tie"), piece)
        return element(
            "note",
            chord.is_grace and element("grace",
                                       slash=find("slash") is not None),
            is_cue and element("cue"),
            not is_first and element("chord"),
            self.pitch_element(piece, note, find("height")),
            not chord.is_grace and element(
                "duration", 4 * self.divisions * piece.duration),
            not is_cue and [
                element("tie", type=end) for end in ("stop", "start")
                if any(tie["type"] == end for tie in ties)],
            note is not None and self.instrument_element(piece, note),
            element("voice", entry.voice),
            type_of_note and [
                element("type", type_of_note, size="cue" if is_cue else None),
                [element("dot") for _ in range(written.dots)]],
            self.accidental_element(items_of(items, "accidental")),
            self.ratio_element(chord.ratio),
            written and self.stem_element(written, find("stem")),
            self.notehead_element(written, find("notehead"),
                                  find("parentheses"), find("harmonic")),
            entry.staff is not None and element("staff", entry.staff),
            is_first and self.beam_elements(piece, find("beam")),
            notations_element(ties + others, self.numbers,
                              note is not None and self.is_blown(note),
                              self.warn),
            lyric_elements(items_of(items, "lyric")),
            print_object="no" if find("hidden") else None,
            color=rest["color"] if rest else None)

    # --- The parts of a note ----------------------------------------------

    @staticmethod
    def ties(piece, note, items):
        """Returns the tie items of a note, with those between its pieces."""
        result = items_of(items, "tie")

        # In tablature the tie between two pieces is not printed.
        is_hidden = piece.clef is not None and piece.clef.sign == "TAB"

        if note is not None and not piece.is_first:
            result.insert(0, make_item("tie", type="stop", hidden=is_hidden))

        if note is not None and not piece.is_last:
            result.append(make_item("tie", type="start", hidden=is_hidden))

        return result

    @staticmethod
    def pitch_element(piece, note, height):
        """Returns the element for the pitch of a note, or for a rest.

        height: the item for a rest that is typed at a pitch, or None
        """
        if note is None:
            place = None

            if height is not None:
                place = pitch_elements(height["pitch"]._replace(alteration=0),
                                       "display-")

            return element("rest", place,
                           measure=piece.chord.kind == "bar-rest")

        if note.place is not None:
            return place_element(note, piece.clef)

        return element("pitch", pitch_elements(note.pitch))

    def accidental_element(self, accidentals):
        """Returns the element for an accidental, or None.  Notes that are
        printed at one place can have several, but MusicXML allows one."""
        if not accidentals:
            return None

        if len(accidentals) > 1:
            self.warn("only one of several accidentals at a note is exported")

        first = accidentals[0]
        return element("accidental", accidental_name(first["alteration"]),
                       parentheses=first["parentheses"], color=first["color"])

    def instrument_element(self, piece, note):
        """Returns the element that names the instrument of a note, or None
        when the part itself says it."""
        if self.instruments.are_several or (
                self.are_listed and is_unpitched(note, piece.clef)):
            return element("instrument", id=instrument_id(
                self.part_id, self.instruments.number(note)))

        return None

    def is_blown(self, note):
        """Returns whether an open mark on a note is not an open string: on a
        drum and on the brass, which General MIDI counts from 56 to 63."""
        instrument = self.instruments.written[
            self.instruments.number(note) - 1]
        return (instrument.drum
                or (instrument.sound or "").startswith("brass.")
                or 56 <= (instrument.program or 0) <= 63)

    @staticmethod
    def ratio_element(ratio):
        """Returns the element for the Ratio of a tuplet, or None."""
        if ratio.actual == ratio.normal == 1:
            return None

        return element("time-modification",
                       element("actual-notes", ratio.actual),
                       element("normal-notes", ratio.normal))

    def stem_element(self, written, stem):
        """Returns the element for a stem, or None.

        written: the Written value of the note
        stem: the item, or None
        """
        if stem is None or written.log < 1:
            return None

        if (stem["direction"] != "none"
                and not self.is_wanted("musicxmlStems", stem)):
            return None

        return element("stem", stem["direction"], color=stem["color"])

    @staticmethod
    def notehead_element(written, notehead, parentheses, harmonic):
        """Returns the element for a notehead that is not an ordinary one, or
        None.

        written: the Written value of the note, or None
        notehead, parentheses, harmonic: the items, or None
        """
        name = None
        color = None

        if notehead is not None:
            name = notehead_name(notehead["style"], written)
            color = notehead["color"]

        if not (name or color or parentheses or harmonic):
            return None

        return element("notehead",
                       name or ("diamond" if harmonic else "normal"),
                       parentheses=parentheses is not None, color=color)

    def beam_elements(self, piece, beam):
        """Returns the elements for the beams at a chord.

        beam: the item, or None
        """
        if piece.levels is None or not self.is_wanted("musicxmlBeams", beam):
            return []

        return [element("beam", level, number=number,
                        fan=beam["fan"] if level == "begin" else None,
                        color=beam["color"])
                for number, level in enumerate(piece.levels[:MOST_BEAMS], 1)]


def instrument_id(part_id, number):
    """Returns the ID of an instrument of a part."""
    return "%s-I%d" % (part_id, number)
