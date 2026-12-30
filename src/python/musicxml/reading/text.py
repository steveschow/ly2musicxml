"""Takes the texts of LilyPond apart into the pieces of an item.

A text is a string or a Markup, which is a command with arguments that can be
texts again.  read_markup turns it into a list of Piece, by a table that says
what each command does.  The other functions then join the pieces and find
metronome marks and note equations among them.

The kinds of pieces, and their values:

    words      a string
    dynamic    a string in the font for dynamics
    symbol     the SMuFL name of a symbol
    signs      a list of Sign: notes and rests
    metronome  a Metronome
    equation   two lists of Sign
    harp       the seven pedals D C B E F G A, as -1, 0 or 1
    diagram    the Markup of a chord diagram, and LilyPond's details for it
    graphic    None, for what cannot be exported
    separator  a string between the texts of a command
"""

import re
from collections import namedtuple
from fractions import Fraction

from ..facts import Markup, entries
from ..beams import beam_levels
from ..model import Metronome, Piece, Sign, SignTuplet, Written

PLAIN = frozenset()
GRAPHIC = Piece("graphic", None, PLAIN)

# =========================================================================
# Symbols
# =========================================================================

# The symbol for each glyph of LilyPond's fonts that has one.
GLYPH_SYMBOLS = {
    "accidentals.flatflat": "accidentalDoubleFlat",
    "accidentals.flat": "accidentalFlat",
    "accidentals.natural": "accidentalNatural",
    "accidentals.sharp": "accidentalSharp",
    "accidentals.doublesharp": "accidentalDoubleSharp",
    "accidentals.mirroredflat.flat":
        "accidentalThreeQuarterTonesFlatZimmermann",
    "accidentals.mirroredflat": "accidentalQuarterToneFlatStein",
    "accidentals.sharp.slashslash.stem": "accidentalQuarterToneSharpStein",
    "accidentals.sharp.slashslash.stemstemstem":
        "accidentalThreeQuarterTonesSharpStein",
    "scripts.segno": "segno",
    "scripts.coda": "coda",
    "scripts.varcoda": "codaSquare",
    "scripts.trill": "ornamentTrill",
    "scripts.turn": "ornamentTurn",
    "scripts.mordent": "ornamentMordent",
    "scripts.prall": "ornamentShortTrill",
    "scripts.ufermata": "fermataAbove",
    "scripts.dfermata": "fermataBelow",
    "pedal.Ped": "keyboardPedalPed",
    "pedal.*": "keyboardPedalUp",
}

# The symbol for each alteration in whole tones.
ALTERATION_SYMBOLS = {
    Fraction(-1): "accidentalDoubleFlat",
    Fraction(-3, 4): "accidentalThreeQuarterTonesFlatZimmermann",
    Fraction(-1, 2): "accidentalFlat",
    Fraction(-1, 4): "accidentalQuarterToneFlatStein",
    Fraction(0): "accidentalNatural",
    Fraction(1, 4): "accidentalQuarterToneSharpStein",
    Fraction(1, 2): "accidentalSharp",
    Fraction(3, 4): "accidentalThreeQuarterTonesSharpStein",
    Fraction(1): "accidentalDoubleSharp",
}

# From a breve; those of rests from a maxima.
NOTE_SYMBOLS = (
    "metNoteDoubleWhole", "metNoteWhole", "metNoteHalfUp", "metNoteQuarterUp",
    "metNote8thUp", "metNote16thUp", "metNote32ndUp", "metNote64thUp",
    "metNote128thUp", "metNote256thUp", "metNote512thUp", "metNote1024thUp")
REST_SYMBOLS = (
    "restMaxima", "restLonga", "restDoubleWhole", "restWhole", "restHalf",
    "restQuarter", "rest8th", "rest16th", "rest32nd", "rest64th", "rest128th",
    "rest256th", "rest512th", "rest1024th")


def sign_symbol(sign):
    """Returns the symbol for a Sign, or None."""
    names = REST_SYMBOLS if sign.rest else NOTE_SYMBOLS
    index = sign.written.log + (3 if sign.rest else 1)
    return names[index] if 0 <= index < len(names) else None


# =========================================================================
# What the commands do
# =========================================================================
#
# An action gets the styles, the Markup and a function that reads one text
# with these styles, and returns pieces.  The functions of this section make
# actions; COMMANDS below has one for each command.


def print_texts(styles, markup, read):
    """The action of a command that only prints its texts."""
    return read_all(markup, styles) if texts_of(markup) else [GRAPHIC]


def styled(style):
    """Makes an action that adds a style to all texts of a command."""
    def action(styles, markup, read):
        """Returns the pieces of the command."""
        return read_all(markup, styles | {style})

    return action


class Shape(namedtuple("Shape", "name")):
    """A frame around a text.  Each command makes one of its own, so that the
    words in two boxes are not joined."""

    __slots__ = ()
    __eq__ = object.__eq__
    __hash__ = object.__hash__


def shaped(name):
    """Makes an action that puts a frame around all texts of a command."""
    def action(styles, markup, read):
        """Returns the pieces of the command."""
        return read_all(markup, styles | {Shape(name)})

    return action


def unstyled(*names):
    """Makes an action that takes styles away."""
    def action(styles, markup, read):
        """Returns the pieces of the command."""
        return read_all(markup, styles - set(names))

    return action


def joined(separator):
    """Makes an action that puts a separator between the texts of a
    command."""
    def action(styles, markup, read):
        """Returns the pieces of the command."""
        return join([read(text) for text in texts_of(markup)], separator)

    return action


def only(index):
    """Makes an action that prints one argument of a command."""
    return lambda styles, markup, read: read(markup.arguments[index])


def worded(make_text):
    """Makes an action that prints words.

    make_text: returns the words for the arguments
    """
    def action(styles, markup, read):
        """Returns the pieces of the command."""
        return [Piece("words", make_text(*markup.arguments), styles)]

    return action


def symbolized(find_symbol):
    """Makes an action that prints a symbol.

    find_symbol: returns its name for the arguments, or None
    """
    def action(styles, markup, read):
        """Returns the pieces of the command."""
        name = find_symbol(*markup.arguments)
        return [Piece("symbol", name, styles) if name else GRAPHIC]

    return action


def signed(make_signs):
    """Makes an action that prints notes and rests.

    make_signs: returns a list of Sign for the arguments
    """
    def action(styles, markup, read):
        """Returns the pieces of the command."""
        signs = make_signs(*markup.arguments)

        # It is a graphic when one of them has no symbol.
        if not all(sign_symbol(sign) for sign in signs):
            return [GRAPHIC]

        return [Piece("signs", signs, styles)]

    return action


def print_nothing(styles, markup, read):
    """The action of a command that takes only space."""
    return []


def print_graphic(styles, markup, read):
    """The action of a command that draws something."""
    return [GRAPHIC]


def print_diagram(styles, markup, read):
    """The action of a chord diagram."""
    return [Piece("diagram", (markup, []), styles)]


def print_override(styles, markup, read):
    """The action of \\override.  Only the details of a chord diagram count;
    those nearest to it come first."""
    details = [entry for name, value in entries([markup.arguments[0]])
               if name == "fret-diagram-details" for entry in value]
    result = []

    for piece in read(markup.arguments[1]):
        if piece.kind == "diagram":
            diagram, inner = piece.value
            piece = piece._replace(value=(diagram, inner + details))

        result.append(piece)

    return result


def print_first(styles, markup, read):
    """The action of \\first-visible: the first text that prints anything."""
    lists = (read(text) for text in texts_of(markup))
    return next(filter(None, lists), [])


def print_in_parentheses(styles, markup, read):
    """The action of \\parenthesize."""
    return ([Piece("words", "(", styles)] + read(markup.arguments[0])
            + [Piece("words", ")", styles)])


def print_fraction(styles, markup, read):
    """The action of \\fraction."""
    above, below = markup.arguments
    return read(above) + [Piece("words", "/", styles)] + read(below)


def print_harp(styles, markup, read):
    """The action of \\harp-pedal, whose text has ^, - or v for each pedal."""
    pedals = [{"^": -1, "-": 0, "v": 1}[character]
              for character in markup.arguments[0] if character in "^-v"]

    if len(pedals) != 7:
        return [GRAPHIC]

    return [Piece("harp", pedals, styles)]


# --- Words and signs that commands make of their arguments ----------------

def number_letters(number, letters):
    """Returns a number as letters: A is 1, and after the last letter come two
    letters."""
    quotient, index = divmod(number - 1, len(letters))
    before = number_letters(quotient, letters) if quotient > 0 else ""
    return before + letters[index]


def mark_letters(number):
    """Returns a number as in \\markletter, which has no I."""
    return number_letters(number, "ABCDEFGHJKLMNOPQRSTUVWXYZ")


def mark_alphabet(number):
    """Returns a number as in \\markalphabet."""
    return number_letters(number, "ABCDEFGHIJKLMNOPQRSTUVWXYZ")


def one_sign(log, dots, rest):
    """Returns the list of one Sign without beam, tie and tuplet."""
    return [Sign(Written(log, dots), rest, [], [], None, True)]


def written_of(duration):
    """Returns the Written for a Duration of LilyPond."""
    return Written(duration.log, duration.dots)


# --- Rhythms --------------------------------------------------------------

def rhythm_notes(music, tuplets=()):
    """Returns pairs of a note or rest in some Music and the tuplets around
    it, from the inside.

    tuplets: those around the music
    """
    if music["duration"] is not None:
        return [(music, tuplets)]

    if music["name"] == "TimeScaledMusic":
        tuplets = (music,) + tuplets

    parts = list(music["elements"] or [])

    if music["element"]:
        parts.append(music["element"])

    return [note for part in parts for note in rhythm_notes(part, tuplets)]


def has_mark(note, name, direction=None):
    """Returns whether a note in a rhythm has something typed on it.

    name: that of the event, such as TieEvent
    direction: -1 for a start, 1 for an end, or None for any
    """
    return any(mark["name"] == name
               and direction in (None, mark["span-direction"])
               for mark in note["articulations"] or [])


def rhythm_levels(notes):
    """Returns the levels of the beam at each note of a rhythm."""
    result = []
    index = 0

    while index < len(notes):
        count = 1

        # The notes up to the end of the beam that starts here.
        if has_mark(notes[index], "BeamEvent", -1):
            for later in range(index, len(notes)):
                if has_mark(notes[later], "BeamEvent", 1):
                    count = later - index + 1
                    break

        flags = [written_of(note["duration"]).flags
                 for note in notes[index:index + count]]

        if count == 1:
            result.append([])
        else:
            result += beam_levels(list(zip([0] + flags[1:],
                                           flags[:-1] + [0])))

        index += count

    return result


def read_rhythm(music):
    """Returns the Signs of a \\rhythm.

    A sign is plain when it can stand in a note equation: not in a tuplet
    inside another, or in one of a single note.
    """
    pairs = rhythm_notes(music)
    notes = [note for note, _ in pairs]
    levels = rhythm_levels(notes)
    result = []

    for index, (note, tuplets) in enumerate(pairs):
        ties = []
        tuplet = None
        is_plain = True

        if index > 0 and has_mark(notes[index - 1], "TieEvent"):
            ties.append("stop")

        if has_mark(note, "TieEvent"):
            ties.append("start")

        if tuplets:
            same = [other for other, others in pairs if tuplets[0] in others]
            is_plain = len(tuplets) == 1 and len(same) > 1
            ends = {id(same[-1]): "stop", id(same[0]): "start"}

            if id(note) in ends:
                tuplet = SignTuplet(ends[id(note)], tuplets[0]["denominator"],
                                    tuplets[0]["numerator"])

        result.append(Sign(written_of(note["duration"]),
                           note["name"] == "RestEvent", levels[index], ties,
                           tuplet, is_plain))

    return result


# --- The table ------------------------------------------------------------

# Commands with one action for all of a group.  Those that are not here are
# read as the texts in them.
COMMAND_GROUPS = (
    (joined(" "), "line fill-line justify wordwrap overlay justify-line"),
    (joined(""), "concat combine"),
    (joined("\n"), "column center-column dir-column left-column right-column "
                   "general-column column-lines"),
    (only(0), "left-align footnote auto-footnote simple"),
    (only(1), "with-outline with-dimensions-from"),
    (only(2), "page-ref"),
    (only(3), "with-dimension-from"),
    (only(4), "align-on-other"),
    (print_nothing, "null hspace vspace strut transparent"),
    (worded(lambda text: " ".join(text.split())),
     "wordwrap-string justify-string"),
    (symbolized(ALTERATION_SYMBOLS.get), "accidental text-accidental"),
    (print_diagram, "fret-diagram fret-diagram-terse fret-diagram-verbose"),
    (print_graphic,
     "draw-line draw-dashed-line draw-dotted-line draw-hline draw-circle "
     "draw-squiggle-line triangle filled-box beam epsfile image postscript "
     "path stencil polygon arrow-head score woodwind-diagram slashed-digit "
     "eyeglasses score-lines customTabClef left-brace right-brace qr-code"),
)

COMMANDS = {
    "bold": styled("bold"),
    "italic": styled("italic"),
    "dynamic": styled("dynamic"),
    "box": shaped("box"),
    "rounded-box": shaped("box"),
    "circle": shaped("circle"),
    "ellipse": shaped("oval"),
    "oval": shaped("oval"),
    "upright": unstyled("italic"),
    "medium": unstyled("bold"),
    "normal-weight": unstyled("bold"),
    "normal-text": unstyled("bold", "italic", "dynamic"),
    "string-lines": worded(
        lambda text: "\n".join(line.strip() for line in text.split("\n"))),
    "char": worded(chr),
    "tied-lyric": worded(lambda text: text.replace("~", "\u203f")),
    "markletter": worded(mark_letters),
    "markalphabet": worded(mark_alphabet),
    "parenthesize": print_in_parentheses,
    "fraction": print_fraction,
    "musicglyph": symbolized(GLYPH_SYMBOLS.get),
    "note": signed(lambda duration, direction:
                   one_sign(duration.log, duration.dots, False)),
    "note-by-number": signed(lambda log, dots, direction:
                             one_sign(log, dots, False)),
    "rest": signed(lambda duration:
                   one_sign(duration.log, duration.dots, True)),
    "rest-by-number": signed(lambda log, dots: one_sign(log, dots, True)),
    "rhythm": signed(read_rhythm),
    "harp-pedal": print_harp,
    "override": print_override,
    "first-visible": print_first,
}

for _action, _names in COMMAND_GROUPS:
    COMMANDS.update(dict.fromkeys(_names.split(), _action))

# Commands without arguments that print one glyph.
GLYPH_COMMANDS = {
    "doubleflat": "accidentals.flatflat",
    "flat": "accidentals.flat",
    "sesquiflat": "accidentals.mirroredflat.flat",
    "semiflat": "accidentals.mirroredflat",
    "natural": "accidentals.natural",
    "semisharp": "accidentals.sharp.slashslash.stem",
    "sharp": "accidentals.sharp",
    "sesquisharp": "accidentals.sharp.slashslash.stemstemstem",
    "doublesharp": "accidentals.doublesharp",
    "text-natural": "accidentals.natural",
    "text-flat": "accidentals.flat",
    "text-sharp": "accidentals.sharp",
    "text-doubleflat": "accidentals.flatflat",
    "text-doublesharp": "accidentals.doublesharp",
    "segno": "scripts.segno",
    "coda": "scripts.coda",
    "varcoda": "scripts.varcoda",
    "fermata": "scripts.ufermata",
}


def print_glyph(styles, markup, read):
    """The action of a command for one symbol."""
    glyph = GLYPH_COMMANDS[command_name(markup)]
    return [Piece("symbol", GLYPH_SYMBOLS[glyph], styles)]


COMMANDS.update(dict.fromkeys(GLYPH_COMMANDS, print_glyph))


# =========================================================================
# Reading a text
# =========================================================================

def command_name(markup):
    """Returns the name of the command of a Markup, as the score writes it."""
    return re.sub("-markup(-list)?$", "", markup.command)


def texts_of(markup):
    """Returns the arguments of a command that are texts."""
    result = []

    for argument, kind in zip(markup.arguments, markup.types):
        if kind == "markup":
            result.append(argument)
        elif kind == "markup-list":
            # A command can also return a list of texts.
            result += (argument if isinstance(argument, list) else [argument])

    return result


def read_all(markup, styles):
    """Returns the pieces of all texts of a command, one after the other."""
    return [piece for text in texts_of(markup)
            for piece in read_markup(text, styles)]


def join(lists, separator):
    """Joins lists of pieces that are not empty.

    separator: the text between them
    """
    result = []

    for pieces in filter(None, lists):
        if result:
            result.append(Piece("separator", separator, PLAIN))

        result += pieces

    return result


def ordinary_spaces(text):
    """Returns a text in which spaces of special widths, some of which
    LilyPond itself writes, are spaces."""
    return re.sub("[\u2000-\u200a]", " ", text)


def read_markup(text, styles):
    """Returns the pieces of a text.

    text: a string or a Markup
    styles: a frozenset of the styles around it
    """
    if isinstance(text, str):
        kind = "dynamic" if "dynamic" in styles else "words"
        return ([Piece(kind, ordinary_spaces(text), styles - {"dynamic"})]
                if text else [])

    if not isinstance(text, Markup):
        return []

    def read(part):
        """Reads a text inside this one."""
        return read_markup(part, styles)

    # A command of the score, which can have the name of one of LilyPond, is
    # what it prints.
    if text.prints is not None:
        if not text.prints:
            return [GRAPHIC]

        return [piece for part in text.prints for piece in read(part)]

    return COMMANDS.get(command_name(text), print_texts)(styles, text, read)


# =========================================================================
# Joining pieces
# =========================================================================

def merge_words(pieces):
    """Joins words of one style, and puts the separators into them.

    A separator belongs to the words before it, or otherwise to those after
    it.  Between them only one counts, and none at an end.  Spaces alone have
    no style.
    """
    result = []
    waiting = ""

    for index, piece in enumerate(pieces):
        last = result[-1] if result else None

        if piece.kind == "separator":
            following = pieces[index + 1:index + 2]

            if (last is None or not following
                    or following[0].kind == "separator"):
                continue

            if last.kind == "words":
                result[-1] = last._replace(value=last.value + piece.value)
            else:
                waiting = piece.value

            continue

        if piece.kind != "words":
            result.append(piece)
        elif (last is not None and last.kind == "words" and not waiting
              and (last.styles == piece.styles or not piece.value.strip())):
            result[-1] = last._replace(value=last.value + piece.value)
        else:
            result.append(piece._replace(value=waiting + piece.value))

        waiting = ""

    return result


# "= 120", "= ca. 120" and "= 120 - 132".
SPEED = re.compile(r"^ *= *(ca?\. *)?([0-9.]*[0-9])( *- *([0-9]+))?")


def number_in(text):
    """Returns a number in a text as int or Fraction."""
    return int(text) if text.isdigit() else Fraction(text)


def is_note(sign):
    """Returns whether a Sign can stand in a note equation."""
    return sign.plain and not sign.rest


def read_metronome(signs, words):
    """Returns the Metronome of "note = 120", and the piece after it.

    signs, words: two pieces
    Returns None when they are something else.
    """
    text = words.value.replace("\u2013", "-")
    found = SPEED.match(re.sub("[\u00a0\u202f]", " ", text))

    if (not found or found.group(1) or len(signs.value) != 1
            or signs.value[0].rest):
        return None

    high = found.group(4)
    tempo = Metronome(signs.value[0].written, number_in(found.group(2)),
                      number_in(high) if high else None, False)
    after = words.value[found.end():]

    # A space here belongs to what follows.
    rest = (Piece("words", after, words.styles) if after.strip()
            else Piece("separator", after, PLAIN))
    return Piece("metronome", tempo, signs.styles), rest


def find_tempos(pieces):
    """Turns "note = 120" into a metronome, and "notes = notes" into an
    equation."""
    pieces = list(pieces)
    result = []

    while pieces:
        kinds = [piece.kind for piece in pieces[:3]]

        if (kinds == ["signs", "words", "signs"]
                and pieces[1].value.strip() == "="
                and all(is_note(sign)
                        for sign in pieces[0].value + pieces[2].value)):
            result.append(Piece("equation",
                                (pieces[0].value, pieces[2].value),
                                pieces[0].styles))
            del pieces[:3]
            continue

        found = (read_metronome(*pieces[:2])
                 if kinds[:2] == ["signs", "words"] else None)

        if found:
            tempo, rest = found
            result.append(tempo)
            pieces[:2] = [rest] if rest.value else []
        else:
            result.append(pieces.pop(0))

    return result


def join_parentheses(pieces):
    """Gives a metronome alone in parentheses these as its own."""
    pieces = list(pieces)
    index = 0

    while index + 2 < len(pieces):
        before, tempo, after = pieces[index:index + 3]

        if (before.kind == "words" and tempo.kind == "metronome"
                and after.kind == "words" and before.value.endswith("(")
                and after.value.startswith(")")):
            three = [
                before._replace(value=before.value[:-1]),
                tempo._replace(value=tempo.value._replace(parentheses=True)),
                after._replace(value=after.value[1:])]
            pieces[index:index + 3] = [piece for piece in three if piece.value]

        index += 1

    return pieces


def signs_to_symbols(pieces):
    """Writes the notes and rests that are no metronome as symbols."""
    result = []

    for piece in pieces:
        if piece.kind != "signs":
            result.append(piece)
            continue

        for sign in piece.value:
            names = [sign_symbol(sign)]
            names += ["metAugmentationDot"] * sign.written.dots
            result += [Piece("symbol", name, piece.styles) for name in names]

    return result


def trim(pieces):
    """Leaves out texts of spaces alone, and the spaces at the end."""
    result = [piece for piece in pieces
              if piece.kind != "words" or piece.value.strip()]

    if result and result[-1].kind == "words":
        result[-1] = result[-1]._replace(value=result[-1].value.rstrip())

    return result


def plain_styles(piece):
    """Returns a piece with the names of its shapes instead of the shapes."""
    return piece._replace(styles=frozenset(
        style.name if isinstance(style, Shape) else style
        for style in piece.styles))


# =========================================================================
# What the other modules use
# =========================================================================

def text_pieces(state, text, styles=PLAIN, diagrams=False):
    """Returns the pieces of a text, ready for an item.

    text: a string or a Markup
    styles: those that hold for all of it
    diagrams: whether chord diagrams are wanted, after all other pieces
    """
    pieces = read_markup(text, frozenset(styles))
    found = [piece for piece in pieces if piece.kind == "diagram"]
    others = [piece for piece in pieces
              if piece.kind not in ("diagram", "graphic")]

    if GRAPHIC in pieces or (found and not diagrams):
        state.warn("graphics in a text are not exported")

    others = join_parentheses(find_tempos(merge_words(others)))
    others = trim(merge_words(signs_to_symbols(others)))
    return [plain_styles(piece) for piece in others] + (
        found if diagrams else [])


def object_pieces(state, item, text=None, styles=(), diagrams=False):
    """Returns the pieces of the text of an object.

    text: another text in it, or None for its own
    styles: more styles than those that LilyPond gives to the object
    diagrams: as for text_pieces
    """
    text = item.get("text") if text is None else text

    if not isinstance(text, (str, Markup)):
        return []

    styles = set(styles)
    styles |= {"bold"} if item.get("font-series") == "bold" else set()
    styles |= {"italic"} if item.get("font-shape") == "italic" else set()
    return text_pieces(state, text, styles, diagrams)


SIGNS_IN_NAMES = {"accidentalFlat": "\u266d", "accidentalNatural": "\u266e",
                  "accidentalSharp": "\u266f"}


def plain_text(state, text):
    """Returns a text for a name or a title: words alone."""
    result = ""

    for piece in text_pieces(state, text):
        if piece.kind in ("words", "dynamic"):
            result += piece.value
        elif piece.kind == "symbol" and piece.value in SIGNS_IN_NAMES:
            result += SIGNS_IN_NAMES[piece.value]
        elif piece.kind == "symbol":
            state.warn("a symbol in a name or title is left out")

    return result.strip().replace("\n", " ")
