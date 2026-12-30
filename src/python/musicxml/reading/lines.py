"""Reads the lines without a staff: lyrics, chord names, chord diagrams and
figured bass."""

from collections import defaultdict
from dataclasses import dataclass
from fractions import Fraction
from itertools import groupby
from typing import Any, Optional

from ..facts import Context, Markup
from ..model import Figure, Now, Pitch, make_item
from .frets import object_frame
from .state import object_color
from .text import object_pieces, plain_text

RIGHT = 1

# The events that each kind of line keeps until all staves are known.
LINE_EVENTS = {
    "lyrics": ("lyric-event", "hyphen-event", "extender-event"),
    "chords": ("note-event", "rest-event", "percent-event",
               "double-percent-event", "repeat-slash-event"),
    "frets": ("note-event",),
    "figures": ("bass-figure-event",),
}


@dataclass(eq=False)
class LineEvent:
    """An event of a line.

    kind is its class in LINE_EVENTS.  extra is the context that lyrics
    follow, or the side of alterations in figured bass.
    """
    kind: str
    now: Now
    event: Any
    extra: Any = None


def followed_voice(state, context):
    """Returns the context that a line of lyrics follows, or None: the one
    that LilyPond has found, or the voice with the name that the score
    gives."""
    voice = context.get("associatedVoiceContext")
    name = context.text("associatedVoice")

    if isinstance(voice, Context):
        return voice

    return next((source.context for source in state.voices
                 if name and source.context.id == name), None)


def keep_event(state, line, event):
    """Keeps an event for its line, if the line has events of its class."""
    for kind in LINE_EVENTS.get(line.kind, ()):
        if kind not in event.classes:
            continue

        extra = None

        if line.kind == "lyrics":
            extra = followed_voice(state, line.context)
        elif line.kind == "figures":
            extra = line.context.get("figuredBassAlterationDirection")

        line.events.append(LineEvent(kind, event.now, event, extra))


def by_time(events):
    """Returns the events of a line in a list for each time."""
    return [list(group)
            for _, group in groupby(events, key=lambda event: event.now)]


def object_at(state, events, name):
    """Returns the first object of a name that one of some events has
    caused, or None."""
    for event in events:
        for item in state.caused[event.event]:
            if item.name == name:
                return item

    return None


# =========================================================================
# Lyrics
# =========================================================================

@dataclass(eq=False)
class Syllable:
    """A syllable.

    texts is None for a blank one, and has several when they share a note.
    styles are those that all of it has.  before and after say whether there
    is a hyphen, and extends whether an extender follows.
    """
    now: Now
    voice: Optional[Context]
    texts: Optional[list] = None
    styles: frozenset = frozenset()
    color: Optional[str] = None
    before: bool = False
    after: bool = False
    extends: bool = False
    extend_color: Optional[str] = None


def syllable_content(state, item):
    """Returns the texts and the styles of a syllable.

    item: its LyricText
    """
    pieces = object_pieces(state, item)
    words = [piece for piece in pieces if piece.kind in ("words", "dynamic")]

    if len(words) != len(pieces):
        state.warn("a lyric can hold only words")

    text = "".join(piece.value for piece in words).rstrip()
    styles = (frozenset.intersection(*(piece.styles for piece in words))
              if words else frozenset())
    return text.replace("~", "\u203f").split("\u203f"), styles


class Stanzas:
    """The numbers of stanzas in a line of lyrics."""

    def __init__(self, state, line):
        """line: the LineSource"""
        self.waiting = []

        for item in state.named["StanzaNumber"]:
            if item.context is line.context and item.printed:
                text = "".join(str(piece.value)
                               for piece in object_pieces(state, item))
                self.waiting.append((item.now.time, text))

    def take(self, time):
        """Returns the last number up to a time that no syllable has yet, or
        None."""
        due = [stanza for stanza in self.waiting if stanza[0] <= time]
        self.waiting = [stanza for stanza in self.waiting if stanza[0] > time]
        return due[-1][1] if due else None


def read_syllables(state, line):
    """Returns the syllables of a line of lyrics."""
    stanzas = Stanzas(state, line)
    has_hyphen = False
    result = []

    for group in by_time(line.events):
        kinds = {event.kind for event in group}
        lyric = next((event for event in group
                      if event.kind == "lyric-event"), None)

        if lyric is None:
            continue

        syllable = Syllable(lyric.now, lyric.extra)
        result.append(syllable)
        item = object_at(state, [lyric], "LyricText")
        hyphen_after = "hyphen-event" in kinds

        # A hyphen goes on through a blank syllable.
        if item is None or not item.printed:
            has_hyphen = has_hyphen or hyphen_after
            continue

        syllable.texts, syllable.styles = syllable_content(state, item)
        stanza = stanzas.take(lyric.now.time)

        if stanza is not None:
            syllable.texts[0] = stanza + " " + syllable.texts[0]

        syllable.color = object_color(item)
        syllable.before = has_hyphen
        syllable.after = has_hyphen = hyphen_after
        syllable.extends = "extender-event" in kinds
        extender = object_at(state, group, "LyricExtender")
        syllable.extend_color = object_color(extender) if extender else None

    return result


def chord_with_notes(chords):
    """Returns the first of some chords and rests that has notes, or None."""
    return next((chord for chord in chords if chord.kind == "notes"), None)


def syllable_chord(state, line, syllable):
    """Returns the chord to which a syllable belongs, or None: one in the
    voice that the lyrics follow, or else on its staff."""
    now = syllable.now
    context = syllable.voice
    voice = state.voice_of(context) if context else None

    if voice is not None:
        chord = chord_with_notes(voice.chords.get(now, []))

        if chord is not None:
            return chord

        staff = state.staff_at(voice, now)
    elif context is None:
        staff = line.staff
    else:
        # The context can be a staff, or something else in one.
        staff = next((state.staff_of(other)
                      for other in [context] + context.around()
                      if state.staff_of(other)), None)

    return chord_with_notes(staff.chords.get(now, [])) if staff else None


class LineNumbers:
    """Gives each line of lyrics the lowest number that no other line of its
    voice has at the same time."""

    def __init__(self):
        """Has no lines yet."""
        self.used = defaultdict(list)

    def add(self, voice, start, end):
        """Returns the number for a line from one time to another."""
        others = {number for number, other_start, other_end in self.used[voice]
                  if other_start <= end and start <= other_end}
        number = next(number for number in range(1, len(others) + 2)
                      if number not in others)
        self.used[voice].append((number, start, end))
        return number


def extender_end(voice, chord, following):
    """Returns the last note under an extender: that before the next syllable
    or a rest.

    chord: that of the syllable
    following: the next Syllable, or None
    """
    last = chord

    for other in voice.chords_after(chord):
        if (other.kind != "notes"
                or (following and other.time >= following.now.time)):
            break

        if not other.is_grace:
            last = other

    return last


def read_lyrics(state, line, numbers):
    """Adds the syllables of a line to their notes.

    numbers: the LineNumbers of the score
    """
    sung = [syllable for syllable in read_syllables(state, line)
            if syllable.texts is not None]
    chords = [syllable_chord(state, line, syllable) for syllable in sung]
    side = "above" if line.side == "above" else None
    times = {}
    number_of = {}

    for syllable, chord in zip(sung, chords):
        if chord is not None:
            times.setdefault(state.chord_voices[chord], []).append(
                syllable.now.time)

    for voice, voice_times in times.items():
        number_of[voice] = numbers.add(voice, min(voice_times),
                                       max(voice_times))

    for syllable, chord, following in zip(sung, chords, sung[1:] + [None]):
        if chord is None:
            state.warn("a syllable without a note is not exported")
            continue

        voice = state.chord_voices[chord]
        chord.items.append(make_item(
            "lyric", number=number_of[voice], side=side, color=syllable.color,
            texts=syllable.texts, styles=syllable.styles,
            before=syllable.before, after=syllable.after,
            extends=syllable.extends, extend_color=syllable.extend_color))

        if syllable.extends:
            extender_end(voice, chord, following).items.append(make_item(
                "lyric", type="stop", number=number_of[voice], side=side,
                color=syllable.extend_color))


# =========================================================================
# Chord names
# =========================================================================

def chord_steps(root, pitches):
    """Returns the notes of a chord above its root, as pairs of a number and
    an alteration in whole tones from the major scale.

    9, 11 and 13 are the only numbers above the octave.
    """
    result = []

    for pitch in pitches:
        distance = pitch.height - root.height
        octaves, step = divmod(distance, 7)
        natural = Pitch(step, 0, octaves).semitones
        alteration = Fraction(pitch.semitones - root.semitones - natural) / 2
        number = distance + 1 if distance + 1 in (9, 11, 13) else step + 1

        if step != 0 and (number, alteration) not in result:
            result.append((number, alteration))

    return result


def chord_properties(events):
    """Returns the properties of the symbol for the notes of a chord.

    LilyPond marks the notes that it has moved down for an inversion, and an
    added bass.
    events: the LineEvents of its notes
    """
    def pitch_of(event):
        """Returns the pitch of a note before an inversion."""
        pitch = event.event.get("pitch")
        return pitch._replace(
            octave=pitch.octave - event.event.number("octavation"))

    bass = next((event for event in events
                 if event.event.get("bass") or event.event.get("inversion")),
                None)
    pitches = sorted((pitch_of(event) for event in events
                      if not event.event.get("bass")),
                     key=lambda pitch: (pitch.height, pitch.alteration))
    root = pitches[0]
    result = {"root": (root.step, root.alteration),
              "steps": chord_steps(root, pitches[1:])}

    if bass is not None:
        result["bass"] = pitch_of(bass)[:2]

    return result


def repeat_events(events):
    """Returns the events of a line of chord names with those for which the
    sign of a percent repeat stands."""
    result = []

    for event in events:
        if event.kind in ("note-event", "rest-event"):
            result.append(event)
            continue

        length = event.event.length
        shift = length * (event.event.number("repeat-count", 2) - 1)
        first = event.now.time - shift
        result += [LineEvent(other.kind,
                             Now(other.now.time + shift, other.now.grace),
                             other.event, other.extra)
                   for other in result
                   if first <= other.now.time < first + length]

    return result


def read_chord_name(state, line, events):
    """Adds a chord name of a line to its staff.

    events: the LineEvents at one time
    """
    item = object_at(state, events, "ChordName")
    notes = [event for event in events if event.kind == "note-event"]

    # LilyPond prints one with this property only at the start of a line.
    if (item is None or not item.printed
            or item.get("begin-of-line-visible") is True):
        return

    properties = chord_properties(notes) if notes else {"none": True}
    line.staff.staff.items.append(make_item(
        "chord-symbol", Now(events[0].now.time, 0), color=object_color(item),
        side=line.side, **properties))


def read_chord_names(state, line):
    """Adds the chord names of a line to its staff."""
    for events in by_time(repeat_events(line.events)):
        state.attempt("a chord name is not exported", read_chord_name, state,
                      line, events, now=events[0].now,
                      context=line.staff.context)


def read_fret_board(state, line, events):
    """Adds a chord diagram of a line to its staff.

    events: the LineEvents at one time
    """
    item = object_at(state, events, "FretBoard")

    if item is None or not item.printed:
        return

    frame = object_frame(item)

    if frame is None:
        state.warn("an empty chord diagram is not exported")
        return

    line.staff.staff.items.append(make_item(
        "chord-diagram", Now(events[0].now.time, 0), side=line.side,
        frame=frame, **chord_properties(events)))


def read_fret_boards(state, line):
    """Adds the chord diagrams of a line to its staff."""
    for events in by_time(line.events):
        state.attempt("a chord diagram is not exported", read_fret_board,
                      state, line, events, now=events[0].now,
                      context=line.staff.context)


# =========================================================================
# Figured bass
# =========================================================================

def read_figure(state, event):
    """Returns the Figure for an event of figured bass."""
    values = event.event
    number = values.get("text", values.get("figure"))
    mark = None

    for name, sign in (("augmented", "plus"), ("diminished", "slash"),
                       ("augmented-slash", "back-slash")):
        if mark is None and values.get(name):
            mark = sign

    if isinstance(number, (str, Markup)):
        number = plain_text(state, number)
    elif number is not None:
        number = str(number)

    item = object_at(state, [event], "BassFigure")
    return Figure(number, values.get("alteration"),
                  "right" if event.extra == RIGHT else "left", mark,
                  object_color(item) if item else None)


def is_replaced(state, event):
    """Returns whether LilyPond prints a line instead of a figure."""
    item = object_at(state, [event], "BassFigure")
    return (item is not None and event.event.get("figure") is not None
            and item.get("transparent") is True)


def are_all_in_brackets(events):
    """Returns whether every figure at a time is in brackets."""
    is_inside = False

    for event in events:
        is_inside = is_inside or bool(event.event.get("bracket-start"))

        if not is_inside:
            return False

        if event.event.get("bracket-stop"):
            is_inside = False

    return True


def read_figures(state, line):
    """Adds the figures of a line to its staff, and joins those that LilyPond
    replaces by a line to the ones before."""
    last = []

    for events in by_time(line.events):
        figures = [read_figure(state, event) for event in events]

        for figure, event in zip(figures, events):
            before = next((other for other in last if other.same(figure)),
                          None)

            if before is not None and is_replaced(state, event):
                before.line = "continue" if before.line else "start"
                figure.line = "stop"

        last = figures
        has_brackets = are_all_in_brackets(events)

        if not has_brackets and any(event.event.get("bracket-start")
                                    for event in events):
            state.warn("brackets around some of the figures at a time are not "
                       "exported")

        if any(figure.number is not None or figure.alteration is not None
               or figure.mark for figure in figures):
            line.staff.staff.items.append(make_item(
                "figures", Now(events[0].now.time, 0),
                length=events[0].event.length, figures=figures,
                side=line.side, parentheses=has_brackets))


# =========================================================================
# All lines
# =========================================================================

def read_lines(state):
    """Reads all lines that have a staff, and lyrics first."""
    numbers = LineNumbers()
    readers = {"chords": read_chord_names, "frets": read_fret_boards,
               "figures": read_figures}

    def read(line, process, *arguments):
        """Calls the reader of a line, unless it has no staff."""
        if line.staff is not None:
            state.attempt(
                "a line of %s is not exported" % line.kind, process, state,
                line, *arguments, context=line.staff.context)

    # The order in which LilyPond has created them gives the numbers.
    for line in state.lines:
        if line.kind == "lyrics":
            read(line, read_lyrics, numbers)

    for line in state.ordered:
        if line.kind in readers:
            read(line, readers[line.kind])
