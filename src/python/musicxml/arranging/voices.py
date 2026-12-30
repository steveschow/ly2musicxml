"""Orders the voices of a staff and gives them their numbers."""

from collections import defaultdict

from ..model import items_of


def without_overlaps(chords):
    """Returns the chords of a voice as lists in which none overlap.

    MusicXML has one note after the other in a voice.  Of those that start
    together, the shortest stays in the first list.
    """
    result = []
    chords = sorted(chords, key=lambda chord: (chord.now, chord.duration))

    while chords:
        kept = []
        moved = []
        end = 0

        for chord in chords:
            overlaps = not chord.is_grace and chord.time < end

            if overlaps or (kept and kept[-1].now == chord.now):
                moved.append(chord)
            else:
                kept.append(chord)
                end = max(end, chord.end)

        result.append(kept)
        chords = moved

    return result


def do_overlap(first, second):
    """Returns whether any chords of two voices sound at one time."""
    changes = []

    for index, voice in enumerate((first, second)):
        for chord in voice.chords:
            if not chord.is_grace:
                changes.append((chord.time, 1, index))
                changes.append((chord.end, -1, index))

    # Ends come before starts at the same time.
    sounding = [0, 0]

    for _, change, index in sorted(changes):
        sounding[index] += change

        if all(sounding):
            return True

    return False


def time_range(chords):
    """Returns the time at which the first of some chords starts, and that at
    which the last ends."""
    return (min((chord.time for chord in chords), default=0),
            max((chord.end for chord in chords), default=0))


def order_voices(voices):
    """Returns the voices of a staff in the order of their numbers.

    A voice whose stems are all down comes after a later one with all stems
    up, when they overlap and there is no such one before it.
    """
    waiting = list(voices)
    result = []

    # A staff can have many short voices.  Their chords are compared only when
    # there is a time at which both are there.
    ranges = {voice: time_range(voice.chords) for voice in voices}

    def partners(voice, others):
        """Returns the voices with stems up that sound with a voice."""
        start, end = ranges[voice]
        return [other for other in others
                if other.stems == "up" and ranges[other][0] < end
                and start < ranges[other][1] and do_overlap(voice, other)]

    while waiting:
        voice = waiting.pop(0)
        later = []

        if voice.stems == "down" and not partners(voice, result):
            later = partners(voice, waiting)

        if later:
            waiting.insert(waiting.index(later[-1]) + 1, voice)
        else:
            result.append(voice)

    return result


def busy_times(chords):
    """Returns the times that some chords take, as pairs of start and end:
    also those between two notes under one beam, and those of whole
    tuplets."""
    times = {}

    for chord in chords:
        keys = [chord]
        keys += [item["group"] or item["span"]
                 for item in items_of(chord.items, "beam", "tuplet")]

        for key in keys:
            start = times[key][0] if key in times else chord.time
            times[key] = (start, chord.end)

    return list(times.values())


class VoiceNumbers:
    """Gives each list of chords the lowest number that is free all its time.

    One number can go to several voices of a staff that are not there at the
    same time.
    """

    def __init__(self, measures, first):
        """measures: the Measures
        first: the first number for this staff
        """
        self.measures = measures
        self.first = first
        self.next = first

        # The times that are taken, by number and measure.
        self._taken = defaultdict(list)

    def _keys(self, number, time):
        """Returns the keys of the measures through which a time goes."""
        start, end = time
        return [(number, index)
                for index in range(self.measures.index(start),
                                   self.measures.index(end) + 1)]

    def _is_free(self, number, time):
        """Returns whether nothing with a number is at a time."""
        start, end = time
        return not any(start < other_end and other_start < end
                       for key in self._keys(number, time)
                       for other_start, other_end in self._taken[key])

    def take(self, chords):
        """Returns the number for a list of chords, and keeps its time."""
        times = busy_times(chords)
        number = self.first

        while not all(self._is_free(number, time) for time in times):
            number += 1

        for time in times:
            for key in self._keys(number, time):
                self._taken[key].append(time)

        self.next = max(self.next, number + 1)
        return number
