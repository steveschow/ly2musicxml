"""Writes out percent repeats: copies the notes for which the sign stands."""

from bisect import bisect_left
from collections import Counter
from dataclasses import dataclass, replace
from typing import Any

from ..model import Now, make_item

# The properties that join an item to others: the ends of a line or a tie, or
# the notes under a beam.
LINKS = ("span", "pair", "group")


def link_of(item):
    """Returns the name and value of the property that joins an item to
    others, or None."""
    for name in LINKS:
        if item[name] is not None:
            return name, item[name]

    return None


def later(now, shift):
    """Returns a Now that is later by a time; None stays None."""
    return None if now is None else Now(now.time + shift, now.grace)


def copy_chords(state, chords, shift):
    """Returns copies of some chords, later by a time.

    Of lines and beams only those are kept that have all their ends or notes
    among the chords.  Each gets a number of its own.
    """
    items = [item for chord in chords
             for owner in [chord] + chord.notes for item in owner.items]
    counts = Counter(link_of(item) for item in items)
    spans = {}

    def is_whole(item):
        """Returns whether everything to which an item is joined is here."""
        link = link_of(item)

        if link is None:
            return True

        # An arpeggio has no ends.
        size = item["size"] or (2 if item["type"] else counts[link])
        return counts[link] == size

    def copy_item(item):
        """Returns the copy of an item."""
        changes = {}
        link = link_of(item)

        if item["at"] is not None:
            changes["at"] = item["at"] + shift

        if link is not None:
            if link not in spans:
                spans[link] = state.new_span()

            changes[link[0]] = spans[link]

        result = item.but(**changes)
        result.now = later(item.now, shift)
        return result

    def copy_items(owner):
        """Returns the copies of the items of a chord or note."""
        return [copy_item(item) for item in owner.items if is_whole(item)]

    result = []

    for chord in chords:
        copy = replace(chord, now=later(chord.now, shift),
                       items=copy_items(chord),
                       notes=[replace(note, items=copy_items(note))
                              for note in chord.notes])
        state.chord_staffs[copy] = state.chord_staffs[chord]
        result.append(copy)

    return result


# =========================================================================
# One repetition
# =========================================================================

@dataclass(eq=False)
class Repetition:
    """One repetition on a staff: from start to end stands what has started
    by shift earlier."""
    staff: Any
    start: Any
    length: Any
    count: int
    slashes: int

    @property
    def end(self):
        """The time at which it ends."""
        return self.start + self.length

    @property
    def shift(self):
        """The time from the notes that it repeats."""
        return self.length * (self.count - 1)

    def content(self):
        """Returns what tells it from others."""
        return (self.staff, self.start, self.length, self.count, self.slashes)


def make_sign(state, repetition):
    """Returns the kind and properties of the sign: whole measures or
    beats."""
    first = state.bars.get(repetition.start)
    after = state.bars.get(repetition.end)

    if first is not None and after is not None:
        return "measure-repeat", {"measures": after - first}

    # Without slashes the sign is that for beats of different notes.
    slashes = repetition.slashes
    return "beat-repeat", {"slashes": slashes or 2, "dots": slashes == 0}


def overlaps(start, end, repetition):
    """Returns whether a time is partly inside a repetition."""
    return start < repetition.end and repetition.start < end


class Progress:
    """The chords of a voice in two lists: those before the present
    repetition, and those after its start.

    end is that of the last chord before, and notes_end that of the last with
    notes.
    """

    def __init__(self, voice):
        """voice: the VoiceSource"""
        self.voice = voice
        self.before = []
        self.before_times = []
        self.after = list(reversed(voice.voice.chords))
        self.end = self.notes_end = 0

    def advance(self, time):
        """Moves the chords that start before a time to the first list."""
        while self.after and self.after[-1].time < time:
            chord = self.after.pop()
            self.before.append(chord)
            self.before_times.append(chord.time)
            self.end = max(self.end, chord.end)

            if chord.kind == "notes":
                self.notes_end = max(self.notes_end, chord.end)

    def here(self, repetition):
        """Returns the chords after the start that are in a repetition."""
        result = []

        for chord in reversed(self.after):
            if chord.time >= repetition.end:
                break

            if overlaps(chord.time, chord.end, repetition):
                result.append(chord)

        return result

    def has_music(self, repetition):
        """Returns whether the voice has anything of its own there."""
        return (self.end > repetition.start or bool(self.here(repetition))
                or any(overlaps(start, end, repetition)
                       for start, end in self.voice.skips))

    def has_notes(self, repetition):
        """Returns whether the voice has notes of its own there."""
        return (self.notes_end > repetition.start
                or any(chord.kind == "notes"
                       for chord in self.here(repetition)))

    def pattern(self, repetition):
        """Returns the chords that a repetition repeats."""
        first = repetition.start - repetition.shift
        start = bisect_left(self.before_times, first)
        end = bisect_left(self.before_times, first + repetition.length)
        return self.before[start:end]

    def insert(self, chords):
        """Adds copies to the chords after the start."""
        self.after = sorted(self.after + chords, key=lambda chord: chord.now,
                            reverse=True)

    def finish(self, state):
        """Gives the voice all chords.

        Its tables of chords by time stay without the copies (see read_score).
        """
        chords = self.before + self.after[::-1]
        self.voice.voice.chords = chords
        self.voice.nows = [chord.now for chord in chords]
        state.chord_voices.update(dict.fromkeys(chords, self.voice))


def copy_repetition(state, voices, repetition):
    """Copies the notes of one repetition into the voices of its staff.

    voices: the Progress of each voice there
    Returns whether its sign can stand there: not beside notes of another
    voice.
    """
    for progress in voices:
        progress.advance(repetition.start)

    busy = [progress for progress in voices if progress.has_music(repetition)]
    free = [progress for progress in voices if progress not in busy]
    patterns = [progress.pattern(repetition) for progress in free]

    # All are copied together, because a line can go to another voice.
    originals = [chord for pattern in patterns for chord in pattern]
    copies = copy_chords(state, originals, repetition.shift)

    # Copies has those for the first voice, then those for the next, and so on.
    for progress, pattern in zip(free, patterns):
        progress.insert(copies[:len(pattern)])
        copies = copies[len(pattern):]

    if any(progress.has_notes(repetition) for progress in busy):
        state.warn("the sign of a percent repeat is not exported beside the "
                   "notes of another voice")
        return False

    return True


# =========================================================================
# All repetitions
# =========================================================================

def find_repetitions(state):
    """Returns the repetitions of all staves in the order of time.  Several
    voices of a staff can have the same one."""
    found = {}

    for voice in state.voices:
        for event in voice.repeats:
            start = event.now.time
            repetition = Repetition(
                state.staff_at(voice, Now(start, 0)), start, event.length,
                event.number("repeat-count", 2),
                event.number("slash-count", 1))
            found.setdefault(repetition.content(), repetition)

    return sorted(found.values(), key=lambda repetition: repetition.start)


def add_signs(state, staff, signs):
    """Adds the signs of a staff.  Those of one kind that follow each other
    are one.

    signs: lists of start, end, and what make_sign has returned
    """
    joined = []

    for sign in signs:
        if joined and joined[-1][1] == sign[0] and joined[-1][2] == sign[2]:
            joined[-1][1] = sign[1]
        else:
            joined.append(sign)

    for start, end, (kind, properties) in joined:
        span = state.new_span()
        staff.staff.items.append(make_item(kind, Now(start, 0), type="start",
                                           span=span, **properties))

        if end < state.end:
            staff.staff.items.append(make_item(kind, Now(end, 0), type="stop",
                                               span=span, **properties))


def copy_repeats(state):
    """Writes out all percent repeats, and adds their signs."""
    repetitions = find_repetitions(state)

    if not repetitions:
        return

    voices = [Progress(voice) for voice in state.voices]
    signs = {}

    for repetition in repetitions:
        now = Now(repetition.start, 0)
        here = [progress for progress in voices
                if state.staff_at(progress.voice, now) is repetition.staff]

        if copy_repetition(state, here, repetition):
            signs.setdefault(repetition.staff, []).append(
                [repetition.start, repetition.end,
                 make_sign(state, repetition)])

    for progress in voices:
        progress.finish(state)

    for staff, staff_signs in signs.items():
        if staff is not None:
            add_signs(state, staff, staff_signs)
