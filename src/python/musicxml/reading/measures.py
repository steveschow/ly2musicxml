"""Finds the measures of a score from how LilyPond counts bars."""

from dataclasses import dataclass
from typing import Any

from ..facts import is_number
from ..model import Measure, Now


@dataclass
class BarStart:
    """The start of a bar: its time and number, whether it is that of a
    pickup, the time at which the bar should end, and the length of a bar."""
    time: Any
    number: Any
    pickup: bool
    end: Any
    length: Any


def as_length(value):
    """Returns a length that LilyPond gives as a moment or as a number, which
    can be infinite, or 0 for anything else."""
    if isinstance(value, Now):
        return value.time

    return value if is_number(value) else 0


class MeasureReader:
    """Follows the bars from one moment to the next."""

    def __init__(self, state):
        """state: gets the starts of the measures."""
        self.state = state
        self.is_free = False

    def add_passed_bars(self, time):
        """Adds the bars that LilyPond has passed over.

        It does so in compressed rests, and in version 2.24 while it skips
        music.
        time: the present time
        Returns whether the last of these bars ends now.
        """
        starts = self.state.starts

        while True:
            last = starts[-1]

            if (last.pickup or last.length <= 0 or last.end > time
                    or self.state.end >= last.end):
                return False

            if last.end == time:
                return time > last.time

            starts.append(BarStart(last.end, last.number + 1, False,
                                   last.end + last.length, last.length))

    def read_step(self, time, timings, has_bar_line):
        """Adds a measure when one starts now.

        A measure starts where all timings start a bar.  In a passage without
        time, and where it ends, one starts at each bar line.
        time: the present time
        timings: what each context that counts bars says, first that of the
            highest staff
        has_bar_line: whether LilyPond has made a bar line now
        """
        starts = self.state.starts
        first = timings[0]
        position = as_length(first["measurePosition"])
        length = as_length(first["measureLength"])
        number = first["currentBarNumber"]
        number = number if is_number(number) else len(starts) + 1
        end = (time if position < 0 else time + length) - position
        has_passed = False

        if starts and not self.is_free and all(
                timing["measureLength"] == first["measureLength"]
                for timing in timings):
            has_passed = self.add_passed_bars(time) and position == 0

        if not starts:
            starts.append(BarStart(time, number, position < 0, end, length))
        elif time > starts[-1].time and (
                has_bar_line if self.is_free
                else has_passed or all(timing["starts"]
                                       for timing in timings)):
            starts.append(BarStart(time, number, False, end, length))
        else:
            # A new time signature or a free passage changes the end.
            starts[-1].end = end
            starts[-1].length = length

        if len(timings) > 1:
            self.state.own_bars = True

        self.is_free = first["timing"] is False


def number_bars(state):
    """Gives the start of each measure its number, from 0.

    The end of the score counts as the start of another measure.
    """
    for index, start in enumerate(state.starts):
        state.bars[start.time] = index

    state.bars.setdefault(state.end, len(state.starts))


def build_measures(state):
    """Returns the measures of the score."""
    ends = [start.time for start in state.starts[1:]] + [state.end]
    result = [Measure(start.time, end, start.number, start.pickup)
              for start, end in zip(state.starts, ends) if start.time != end]

    # A score of only grace notes has one measure without length.
    return result or [Measure(0, 0, 1, False)]
