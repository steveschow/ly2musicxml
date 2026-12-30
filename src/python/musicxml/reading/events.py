"""The table from events to what is made of them.

Every event of a score comes here in the order in which LilyPond sent it.
VOICE_EVENTS and SCORE_EVENTS have a function for each class of event.
"""

from fractions import Fraction

from ..facts import Duration, Pair
from ..model import (Instrument, Metronome, Now, Note, Pitch, StaffPlace,
                     Written, make_item)
from .settings import line_count
from .state import START, Place, color_text, context_kind, new_chord
from .tuplets import (note_tuplet_ends, open_tuplets, read_tremolo,
                      read_tuplet, tuplet_ratio, tuplets_around)

# Events that are not exported, and give a warning.
UNREAD_EVENTS = (
    "duration-line-event", "finger-glide-event", "vowel-transition-event",
    "staff-highlight-event", "measure-counter-event", "measure-spanner-event",
    "optional-material-event", "note-grouping-event", "footnote-event",
    "episema-event", "ligature-event", "pes-or-flexa-event")

# Events that are not exported from one kind of line without a staff.
UNREAD_IN_LINES = {
    "other": ("note-event",),
    "dynamics": ("note-event",),
    "figures": ("percent-event", "double-percent-event",
                "repeat-slash-event"),
}


# LilyPond prints and plays a note without a pitch as the middle C.
MIDDLE_C = Pitch(0, 0, 4)


def warn_of_event(state, event):
    """Warns that an event is not exported."""
    state.warn("%s is not exported" % event.classes[0])


# =========================================================================
# Notes and rests
# =========================================================================

def read_instrument(state, context, drum):
    """Returns the Instrument that plays a note.

    context: the voice
    drum: the name of the drum, or None
    """
    midi_name = None if drum else context.text("midiInstrument") or None
    program = key = None

    if midi_name:
        program = state.programs.get(midi_name)

        if not isinstance(program, int):
            program = None
            state.warn('the midiInstrument "%s" is not known' % midi_name)

    if drum:
        pitch = state.drums.get(drum)

        # The number 60 is the middle C, which is C of octave 4 here.
        if isinstance(pitch, Pitch):
            key = pitch.semitones + 12

    return Instrument(drum or midi_name, drum is not None,
                      context.text("musicxmlInstrument") or None,
                      context.text("musicxmlSound") or None, program, key)


def drum_style(context, drum):
    """Returns what LilyPond's drum style has for a drum: its sign or None,
    and its position."""
    table = context.get("drumStyleTable")
    row = table.get(drum) if drum and isinstance(table, dict) else None

    if not row:
        return None, 0

    _, sign, position = row

    # A sign can have properties after it.
    if isinstance(sign, Pair):
        sign = sign.first
    elif isinstance(sign, list) and sign:
        sign = sign[0]

    return sign if isinstance(sign, str) else None, position


def moves_notes(context):
    """Returns whether LilyPond need not print the notes of a voice at their
    pitch."""
    squashed = context.get("squashedPosition")
    return ((isinstance(squashed, int) and not isinstance(squashed, bool))
            or context.get("clefGlyph") in ("clefs.percussion",
                                            "clefs.varpercussion"))


def has_length(state, event):
    """Returns whether an event lasts, which MusicXML needs."""
    if event.length > 0:
        return True

    state.warn("a note or rest of length zero is not exported")
    return False


def add_chord(state, voice, kind, event):
    """Adds a chord or rest to a voice, and returns it.

    kind: notes, rest or bar-rest
    """
    context = voice.context
    now = event.now
    tuplets = tuplets_around(state, voice, now, event.get("duration").scale)
    chord = new_chord(kind, event, tuplet_ratio(tuplets))

    if context.get("skipTypesetting") is True:
        state.warn("marks in a passage that LilyPond leaves out are not "
                   "exported")

    if context.is_a("CueVoice"):
        chord.items.append(make_item("cue"))

    voice.tuplets = open_tuplets(voice, now)
    note_tuplet_ends(voice, chord)
    voice.voice.chords.append(chord)
    voice.nows.append(now)
    voice.chords[now].append(chord)
    state.chord_voices[chord] = voice
    state.chord_staffs[chord] = context.get("staff")
    state.staff_of(context.get("staff")).chords[now].append(chord)
    return chord


def read_note(state, voice, event):
    """Adds a note, to the chord that starts and ends with it or to a new
    one."""
    if not has_length(state, event):
        return

    context = voice.context
    drum = event.get("drum-type")
    sign, position = drum_style(context, drum)
    pitch = None if drum else event.get("pitch") or MIDDLE_C
    place = None

    if drum or moves_notes(context):
        place = StaffPlace(position, line_count(context) - 1)

    note = Note(pitch, place, read_instrument(state, context, drum))
    chord = next((chord for chord in voice.chords[event.now]
                  if chord.kind == "notes"
                  and chord.duration == event.length), None)

    if chord is None:
        chord = add_chord(state, voice, "notes", event)

    chord.notes.append(note)
    marks = event.items("articulations")

    for mark in [event] + marks:
        state.places[mark] = Place(voice, event.now, chord, note,
                                   drum_sign=sign)

        if "harmonic-event" in mark.classes:
            note.items.append(make_item("harmonic"))

    for mark in marks:
        if mark.classes[0] in UNREAD_EVENTS:
            warn_of_event(state, mark)

    if "cluster-note-event" in event.classes:
        note.items.append(make_item("notehead", style="cluster"))


def rest_reader(kind):
    """Makes a reader for rests.

    kind: rest or bar-rest
    """
    def read(state, voice, event):
        """Adds a rest.  One with a pitch stands at that height."""
        if (not isinstance(event.get("duration"), Duration)
                or not has_length(state, event)):
            return

        chord = add_chord(state, voice, kind, event)
        state.places[event] = Place(voice, event.now, chord)

        if isinstance(event.get("pitch"), Pitch):
            chord.items.append(make_item("height", pitch=event.get("pitch")))

    return read


def read_skip(state, voice, event):
    """Keeps the time of a skip, which counts beside a percent repeat."""
    start = event.now.time
    voice.skips.append((start, start + event.length))


def read_repeat(state, voice, event):
    """Keeps one repetition of a percent repeat."""
    voice.repeats.append(event)


# =========================================================================
# Events of which the object is read
# =========================================================================

def read_place(state, voice, event):
    """Keeps the place of an event for the objects that it causes."""
    state.places[event] = Place(voice, event.now)


def breath_reader(name):
    """Makes a reader for breaths and caesuras.

    name: the property of the context that says what LilyPond prints for one
    """
    def read(state, voice, event):
        """Keeps the place of the event and of the marks on it, with the
        type."""
        place = Place(voice, event.now, mark_type=voice.context.get(name))

        for mark in [event] + event.items("articulations"):
            state.places[mark] = place

    return read


# =========================================================================
# The staff
# =========================================================================

def read_staff_lines(state, voice, event):
    """Reads \\stopStaff and \\startStaff.

    Both at one time, in any order, leave the lines there.
    """
    staff = state.staff_of(voice.context.get("staff"))

    if staff is None:
        return

    if event.get("span-direction") == START:
        staff.stopped = event.now
    elif staff.stopped != event.now:
        staff.stopped = True


# The objects that LilyPond prints at the start of each line of a staff.  A
# later name counts when there are several.
PRINTED_LINES = {
    "octave-line": ["OttavaBracket"],
    "sustain": ["PianoPedalBracket", "SustainPedal"],
    "sostenuto": ["PianoPedalBracket", "SostenutoPedal"],
}


class StaffLines:
    """Lines of a staff that LilyPond starts and ends with events: octave
    lines and pedals.

    Several voices can send the same event, and a new line can start before
    the old one is ended.  A line is kept until all staves are known.
    """

    def __init__(self):
        """Has no lines yet."""
        self.open = {}
        self.closed = []

    @staticmethod
    def key(voice, kind):
        """Returns what tells one line from another: its staff and kind."""
        return voice.context.get("staff", voice.context), kind

    def start(self, voice, kind, now, properties):
        """Opens a line, unless one of this kind has just started.

        voice: the VoiceSource that got the event
        properties: those of the start
        """
        self.stop(voice, kind, now)
        self.open.setdefault(self.key(voice, kind), (voice, now, properties))

    def stop(self, voice, kind, now):
        """Closes a line, if one is open."""
        self._close(self.key(voice, kind), now)

    def _close(self, key, now):
        """Closes the line with a key, unless it has just started."""
        line = self.open.get(key)

        if line is not None and line[1] != now:
            del self.open[key]
            self.closed.append((key[1],) + line + (now,))

    def add_items(self, state):
        """Adds all lines to their staves.  Open ones end with the score."""
        end = Now(state.end, 0)

        for key in list(self.open):
            self._close(key, end)

        printed = {
            (kind, state.staff_of_place(state.places[item]),
             item.now): item
            for kind, names in PRINTED_LINES.items() for name in names
            for item in state.named[name] if item.printed}

        for kind, voice, start, properties, stop in self.closed:
            staff = state.staff_at(voice, start)

            item = printed.get((kind, staff, start))

            # LilyPond makes no octave line on some staves.
            if staff is None or (kind == "octave-line" and item is None):
                continue

            shared = dict(properties)
            own = {"side": shared.pop("side"), "object": item}
            state.add_span(kind, staff.staff, staff.staff, shared,
                           own, start_now=start, stop_now=stop)


def definition_color(voice, name):
    """Returns the color that a voice sets for all objects of a name."""
    return color_text(voice.context.get(name + ".color"))


def read_ottava(state, voice, event):
    """Starts an octave line, or ends it when the number is 0."""
    number = event.number("ottava-number")
    state.staff_lines.stop(voice, "octave-line", event.now)

    if number != 0:
        state.staff_lines.start(voice, "octave-line", event.now, {
            "number": number,
            "side": "above" if number > 0 else "below",
            "color": definition_color(voice, "OttavaBracket")})


def pedal_reader(kind, style_name, sign_name):
    """Makes a reader for a pedal.

    kind: that of the items
    style_name: the property of the context with its style
    sign_name: the name of the objects for its signs
    """
    def read(state, voice, event):
        """Starts or ends the line of the pedal."""
        if event.get("span-direction") != START:
            state.staff_lines.stop(voice, kind, event.now)
            return

        style = voice.context.get(style_name)
        colored = "PianoPedalBracket" if style == "bracket" else sign_name
        state.staff_lines.start(voice, kind, event.now, {
            "style": style, "side": "below",
            "color": definition_color(voice, colored)})

    return read


# =========================================================================
# The score
# =========================================================================

def read_tempo(state, event):
    """Reads the speed of a \\tempo in quarter notes, also of one that is not
    printed.  For a range it is the middle."""
    unit = event.get("tempo-unit")
    count = event.get("metronome-count")

    if not isinstance(unit, Duration) or count is None:
        return

    low, high = count if isinstance(count, Pair) else (count, None)
    middle = low if high is None else Fraction(low + high) / 2
    written = Written(unit.log, unit.dots)
    state.add_score_item(make_item(
        "speed", Now(event.now.time, 0), speed=4 * written.length * middle,
        metronome=Metronome(written, low, high, False)))


def break_reader(kind):
    """Makes a reader for breaks.

    kind: line-break or page-break
    """
    def read(state, event):
        """Adds a break that the score forces."""
        if event.get("break-permission") == "force":
            state.add_score_item(make_item(kind, Now(event.now.time, 0),
                                           written=True))

    return read


def read_repeat_end(state, event):
    """Reads the end of a repeat, with how many times it is played."""
    state.add_score_item(make_item("repeat-end", Now(event.now.time, 0),
                                   times=event.number("return-count", 1) + 1))


def read_volta(state, event):
    """Reads the start or end of an ending of a repeat."""
    numbers = event.get("volta-numbers", [])
    time = event.now.time
    same = [ending for ending in state.endings if ending[0] == numbers]

    if event.get("span-direction") == START:
        if not any(ending[1] == time for ending in same):
            state.endings.append([numbers, time, None])
    else:
        for ending in reversed(same):
            if ending[2] is None:
                ending[2] = time
                break


# =========================================================================
# The tables
# =========================================================================

# Events that only tell where their objects belong.
PLACE_EVENTS = (
    "articulation-event", "multi-measure-articulation-event",
    "absolute-dynamic-event", "text-script-event", "part-combine-event",
    "multi-measure-text-event", "crescendo-event", "decrescendo-event",
    "text-span-event", "trill-span-event", "tremolo-event", "slur-event",
    "phrasing-slur-event", "bend-after-event")

VOICE_EVENTS = {
    **dict.fromkeys(PLACE_EVENTS, read_place),
    "note-event": read_note,
    "cluster-note-event": read_note,
    "rest-event": rest_reader("rest"),
    "multi-measure-rest-event": rest_reader("bar-rest"),
    "tuplet-span-event": read_tuplet,
    "tremolo-span-event": read_tremolo,
    "skip-event": read_skip,
    "percent-event": read_repeat,
    "double-percent-event": read_repeat,
    "repeat-slash-event": read_repeat,
    "staff-span-event": read_staff_lines,
    "ottava-event": read_ottava,
    "sustain-event": pedal_reader("sustain", "pedalSustainStyle",
                                  "SustainPedal"),
    "sostenuto-event": pedal_reader("sostenuto", "pedalSostenutoStyle",
                                    "SostenutoPedal"),
    "breathing-event": breath_reader("breathMarkType"),
    "caesura-event": breath_reader("caesuraType"),
}

# Those that a line of dynamics cannot have.
SOUNDING_EVENTS = ("note-event", "cluster-note-event", "rest-event",
                   "multi-measure-rest-event")

SCORE_EVENTS = {
    "tempo-change-event": read_tempo,
    "volta-repeat-end-event": read_repeat_end,
    "volta-span-event": read_volta,
    "line-break-event": break_reader("line-break"),
    "page-break-event": break_reader("page-break"),
    "page-turn-event": break_reader("page-break"),
}


def read_event(state, event):
    """Reads an event for its voice or for the score, and gives the warnings
    for one that is not exported."""
    kind = context_kind(event.context)
    voice = state.voice_of(event.context)

    for name in event.classes:
        if name in UNREAD_IN_LINES.get(kind, ()):
            state.warn("%s in %s is not exported" % (name, event.context.type))

        if name in UNREAD_EVENTS:
            warn_of_event(state, event)

        if name in SCORE_EVENTS:
            SCORE_EVENTS[name](state, event)

        if (voice is not None and name in VOICE_EVENTS
                and not (kind == "dynamics" and name in SOUNDING_EVENTS)):
            VOICE_EVENTS[name](state, voice, event)
