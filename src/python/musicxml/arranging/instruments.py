"""Finds the instruments of a part, and the changes between them."""

from itertools import groupby


def note_chords(part):
    """Returns the chords of a part that have notes, in the order of time."""
    return sorted((chord for staff in part.staves for voice in staff.voices
                   for chord in voice.chords if chord.notes),
                  key=lambda chord: chord.now)


class PartInstruments:
    """The instruments of a part, first the drums and then the others, in the
    order of their first notes.

    written has each Instrument once, as it is written.
    """

    def __init__(self, part, warn):
        """part: the Part
        warn: called with the text of a warning
        """
        self._chords = note_chords(part)
        found = dict.fromkeys(note.instrument for chord in self._chords
                              for note in chord.notes)

        # Without notes there is still the instrument of the part.
        found = (sorted(found, key=lambda instrument: not instrument.drum)
                 or [part.instrument])
        complete = [self._complete(instrument, part.instrument,
                                   len(found) == 1)
                    for instrument in found]
        final = [self._without_shared(instrument, complete, warn)
                 if instrument.drum else instrument
                 for instrument in complete]
        self.written = list(dict.fromkeys(final))
        self._numbers = {instrument: self.written.index(result) + 1
                         for instrument, result in zip(found, final)}

    @staticmethod
    def _complete(instrument, defaults, is_alone):
        """Returns an Instrument in which values that are not set come from
        the part, but for a drum only when it is the only instrument.

        defaults: the Instrument of the part
        """
        if instrument.drum and not is_alone:
            return instrument

        return instrument._replace(
            export_name=instrument.export_name or defaults.export_name,
            sound=instrument.sound or defaults.sound)

    @staticmethod
    def _without_shared(drum, others, warn):
        """Returns a drum without the values that another instrument has too,
        because these do not name it.

        others: all instruments of the part
        """
        for name in ("export_name", "sound"):
            value = getattr(drum, name)
            sharing = [other for other in others
                       if value and other.name != drum.name
                       and getattr(other, name) == value]

            if any(other.drum for other in sharing):
                warn("musicxmlInstrument and musicxmlSound cannot name "
                     "several drums")

            if sharing:
                drum = drum._replace(**{name: None})

        return drum

    @property
    def are_several(self):
        """Whether the notes must say which instrument plays them."""
        return len(self.written) > 1

    @property
    def have_drums(self):
        """Whether any of them is a drum."""
        return any(instrument.drum for instrument in self.written)

    def number(self, note):
        """Returns the number of the instrument of a note, from 1."""
        return self._numbers[note.instrument]

    def changes(self):
        """Returns where the part goes to another instrument: the number of
        the instrument by the chord at which it starts.

        That is where no note that starts or still sounds has the instrument
        that was named last.  A part with drums only has no changes.
        """
        result = {}
        sounding = []
        named = None

        if not self.are_several or all(instrument.drum
                                       for instrument in self.written):
            return result

        for now, group in groupby(self._chords, key=lambda chord: chord.now):
            starting = list(group)
            sounding = starting + [chord for chord in sounding
                                   if chord.end > now.time]
            numbers = {self.number(note) for chord in sounding
                       for note in chord.notes}

            if named in numbers:
                continue

            if named is not None:
                result[starting[0]] = self.number(starting[0].notes[0])

            named = self.number(starting[0].notes[0])

        return result
