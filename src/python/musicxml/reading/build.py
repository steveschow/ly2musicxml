"""Replays the history of a score, and calls the readers in their order."""

from collections import defaultdict

from .events import StaffLines, read_event
from .finish import finish_score
from .lines import keep_event, read_lines
from .measures import MeasureReader, number_bars
from .objects import read_objects, warn_unread
from .repeats import copy_repeats
from .settings import read_settings
from .state import StaffSource, State, VoiceSource, context_kind
from .structure import (add_line, attach_lines, is_ensemble, read_names,
                        warn_of_failures)
from .titles import read_titles
from .tuplets import add_tuplets


class Builder:
    """Replays the history of a score.

    The report has the changes of contexts, the events and the ends of
    moments in the order in which they happened.  After that the objects are
    read, because only then it is known what LilyPond prints.
    """

    def __init__(self, state):
        """state: a new one, which gets everything"""
        self.state = state
        self.measures = MeasureReader(state)
        self.lines = {}
        self.objects_at = defaultdict(list)
        state.staff_lines = StaffLines()

        for item in state.report.objects:
            self.objects_at[item.now].append(item)

    def replay(self):
        """Calls a method for each line of the history."""
        readers = {"context": self.add_context, "set": self.set_values,
                   "event": self.add_event, "step": self.end_moment}

        for kind, data in self.state.report.history:
            readers[kind](data)

    def add_context(self, context):
        """Adds the source for a staff, a voice or a line.

        context: a new Context.  What it has set comes in the next lines, so
            that a voice gets its staff with those.
        """
        kind = context_kind(context)

        if kind == "staff":
            source = StaffSource(context)
            self.state.sources[context] = source
            self.state.staves.append(source)
        elif kind == "dynamics":
            source = VoiceSource(context)
            self.state.sources[context] = source
            self.state.voices.append(source)

        if kind != "voice":
            self.lines[context] = add_line(self.state, context)

    def set_values(self, data):
        """Changes the values of a context.

        A voice is added when it gets its staff, and afterwards it is moved.
        data: the line of the report
        """
        context = data["context"]
        context.values.update(data["values"])
        staff = context.get("staff")

        if "staff" not in data["values"] or not self.state.staff_of(staff):
            return

        voice = self.state.voice_of(context)

        if voice is None and context_kind(context) == "voice":
            voice = VoiceSource(context)
            self.state.sources[context] = voice
            self.state.voices.append(voice)
            self.state.staff_of(staff).staff.voices.append(voice.voice)
            voice.move(staff, data["time"])
        elif (voice is not None and voice.moves
              and voice.moves[-1][0] is not staff):
            voice.move(staff, data["time"])

    def add_event(self, event):
        """Reads an event.  An error leaves out only that one."""
        state = self.state
        failure = "%s is not exported" % event.classes[0]
        place = {"now": event.now, "context": event.context}
        state.attempt(failure, read_event, state, event, **place)

        # A voice with figured bass is also a line of figures.
        if ("bass-figure-event" in event.classes
                and event.context not in self.lines):
            self.lines[event.context] = add_line(state, event.context)

        line = self.lines.get(event.context)

        if line is not None:
            state.attempt(failure, keep_event, state, line, event, **place)

    def end_moment(self, data):
        """Reads the measures, names and settings at the end of a moment.

        data: the line of the report
        """
        state = self.state
        now = data["time"]
        here = self.objects_at[now]
        has_bar_line = any(item.name == "BarLine" for item in here)
        self.measures.read_step(now.time, data["timings"], has_bar_line)
        state.end = now.time

        for staff in state.staves:
            context = staff.context

            for around in [context] + context.around():
                read_names(state, around)

            if staff.start_values is None:
                staff.start_values = {
                    "ensemble": is_ensemble(context),
                    "musicxmlInstrument": context.text("musicxmlInstrument"),
                    "musicxmlSound": context.text("musicxmlSound")}

            read_settings(state, staff, now,
                          [item for item in here if item.context is context])


def read_score(report, options, warnings):
    """Returns the Score for a report, or raises an error.

    report: a ScoreReport
    options: the value of each option
    warnings: gets the warnings
    """
    state = State(report, options, warnings)

    try:
        return read_all(state)
    finally:
        warn_of_failures(state)


def read_all(state):
    """Returns the Score, once everything in the report has been read."""
    # Finds the staves, voices and lines, the measures and settings, and all
    # notes and rests.
    Builder(state).replay()

    # Now that all lines are known: the order of the staves, and the staff of
    # each line.
    attach_lines(state)
    number_bars(state)

    # An object belongs to the notes of its event, or to those at its time.
    # Lines of dynamics have got their staff above.
    state.place_objects()
    read_objects(state)

    # The objects have told what is printed of tuplets and octave lines.
    add_tuplets(state)
    state.staff_lines.add_items(state)

    # Copies the notes with all items that they have now.  The lyrics come
    # after it, because a repetition has none; VoiceSource.chords and
    # StaffSource.chords, in which they look for their notes, are without the
    # copies.
    copy_repeats(state)
    read_lines(state)

    warn_unread(state)
    return finish_score(state, read_titles(state, state.report.headers))
