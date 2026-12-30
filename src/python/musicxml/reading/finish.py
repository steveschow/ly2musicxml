"""Makes the finished score from what the other readers have found."""

from fractions import Fraction

from ..facts import is_number
from ..model import (Instrument, Now, PageSize, Part, Score, find_item,
                     items_of, items_without, make_item, same_item)
from .measures import build_measures
from .structure import make_groups, part_sources, part_title

# =========================================================================
# Notes and voices
# =========================================================================


def join_notes(notes):
    """Returns the notes of a chord, in which those that LilyPond prints at
    the same place are one, with the items of all."""
    result = []

    for note in notes:
        same = next((other for other in result
                     if note.pitch and note.place and other.pitch
                     and note.place == other.place), None)

        if same is None:
            result.append(note)
            continue

        for item in note.items:
            if not any(same_item(item, other, "span", "pair")
                       for other in same.items):
                same.items.append(item)

    return result


def finish_chord(state, chord, own, contexts):
    """Gives a chord the number of its staff, and joins its notes.

    own: the context of the staff that has its voice
    contexts: those of the staves of the part
    """
    context = state.chord_staffs[chord]

    if context not in contexts:
        state.warn("a note on a staff of another part is written on its own "
                   "staff")
    elif context is not own:
        chord.staff = contexts.index(context) + 1

    chord.notes = join_notes(chord.notes)


def stems_of(chords):
    """Returns up or down when the score sets the stems of all notes so, or
    None."""
    directions = set()

    for chord in chords:
        if chord.kind == "notes" and not chord.is_grace:
            stem = find_item(chord.items, "stem")
            is_written = stem is not None and stem["written"]
            directions.add(stem["direction"] if is_written else None)

    return directions.pop() if directions in ({"up"}, {"down"}) else None


class Heights:
    """The heights at which LilyPond has placed the objects."""

    def __init__(self, report):
        """report: the ScoreReport"""
        # The number of the system in which an object starts, and its height.
        self.places = {}
        # The top line of the staves in each system, by their contexts.
        self.tops = []

        for number, heights in enumerate(report.heights):
            tops = {}

            for item, height in heights.items():
                if item.name == "StaffSymbol":
                    tops[item.context] = height
                else:
                    self.places.setdefault(item, (number, height))

            self.tops.append(tops)

    def place(self, item, context, or_highest=False):
        """Returns an item with the height of its object, if that is known,
        instead of the object.  It is in tenths of the space between two staff
        lines, from the top line of a staff.

        context: that of the staff
        or_highest: whether the highest staff of the system replaces one that
            is not there
        """
        found = self.places.get(item["object"])
        item = item.but(object=None)

        if found is None:
            return item

        number, height = found
        tops = self.tops[number]
        top = tops.get(context)

        if top is None and or_highest:
            top = max(tops.values(), default=None)

        if top is None:
            return item

        return item.but(height=Fraction((height - top + 5) // 10, 10))


def finish_items(state, voice, contexts):
    """Gives the items of a voice its side, and the number of the staff on
    which it is when that is not its own.

    Both ends of a line have the staff of its start.
    voice: the VoiceSource
    contexts: those of the staves of the part
    """
    own = voice.moves[0][0]
    starts = {}
    result = []

    for item in voice.voice.items:
        span = item["span"]
        staff = starts.get(span) if span is not None else None

        if staff is None:
            staff = state.staff_at(voice, item.now).context

        if span is not None:
            starts[span] = staff

        if voice.side is not None and item["type"] != "stop":
            item = item.but(side=voice.side)

        if staff is not own and staff in contexts:
            item = item.but(staff=contexts.index(staff) + 1)

        result.append(state.heights.place(item, staff))

    return result


# =========================================================================
# Endings of repeats
# =========================================================================

def repeat_ends(state):
    """Returns the times at which a repeat ends, printed or not, or at which a
    sign for one stands."""
    items = state.items + [item for source in state.staves
                           for item in source.staff.items]
    return {item.time for item in items_of(items, "repeat-end", "bar-line")
            if item.kind == "repeat-end" or ":" in (item["end"] or "")}


def ending_items(state):
    """Returns the items for the endings of repeats, with the texts that
    LilyPond prints.  One that starts inside another is left out."""
    texts = {}

    for item in items_of(state.items, "ending-text"):
        texts.setdefault(item.time, item)

    if not set(texts) <= {ending[1] for ending in state.endings}:
        state.warn("a volta bracket without a repeat is not exported")

    ends = repeat_ends(state)
    result = []
    last_end = 0

    for numbers, start, end in state.endings:
        end = state.end if end is None else end
        text = texts.get(start)

        if text is None:
            continue

        if start < last_end:
            state.warn("an ending inside another is not exported")
            continue

        shared = {"numbers": numbers, "color": text["color"]}
        stop = "stop" if end in ends else "discontinue"
        result.append(make_item("ending", Now(start, 0), type="start",
                                text=text["text"], **shared))
        result.append(make_item("ending", Now(end, 0), type=stop, **shared))
        last_end = end

    return result


# =========================================================================
# The score
# =========================================================================

def finish_part(state, owner, sources):
    """Returns a Part.

    owner: the context that is the part
    sources: its staves
    """
    contexts = [source.context for source in sources]

    def start_value(name):
        """Returns the first value that a staff has at its start."""
        values = [source.start_values[name] for source in sources
                  if source.start_values]
        return next(filter(None, values), None)

    for source in sources:
        for voice in source.staff.voices:
            for chord in voice.chords:
                finish_chord(state, chord, source.context, contexts)

            voice.stems = stems_of(voice.chords)

        source.staff.items = [state.heights.place(item, source.context)
                              for item in source.staff.items]

    for voice in state.voices:
        if voice.moves and voice.moves[0][0] in contexts:
            voice.voice.items = finish_items(state, voice, contexts)

    name, short_name = part_title(state, owner, sources)
    return Part(name, short_name, [source.staff for source in sources],
                Instrument(None, False, start_value("musicxmlInstrument"),
                           start_value("musicxmlSound"), None, None),
                bool(start_value("ensemble")))


def read_page_size(end):
    """Returns the PageSize, or None.

    end: the last line of the report
    """
    paper = end.get("paper") or {}
    names = ("paper-width", "paper-height", "left-margin", "right-margin",
             "top-margin", "bottom-margin")
    lengths = [paper.get(name) for name in names]
    scale = paper.get("output-scale")

    if not scale or not all(map(is_number, lengths)):
        return None

    return PageSize(*(scale * length for length in lengths))


def finish_score(state, titles):
    """Returns the Score.

    titles: the texts of the header
    """
    sources = part_sources(state)
    state.heights = Heights(state.report)

    if sources:
        first_staff = sources[0][1][0].context
        state.items = [state.heights.place(item, first_staff, or_highest=True)
                       for item in state.items]

    groups = make_groups(state, sources)
    end = state.report.end

    # A scale of LilyPond is the space between two lines, in millimeters.
    scale = end.get("scale")
    return Score([finish_part(state, owner, staves)
                  for owner, staves in sources],
                 groups, build_measures(state),
                 items_without(state.items, "ending-text")
                 + ending_items(state),
                 titles, 4 * scale if scale else None, read_page_size(end))
