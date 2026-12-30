"""Finds the parts and groups of a score from its contexts."""

from dataclasses import dataclass, field
from typing import Optional

from ..facts import Context, lookup
from ..model import Group, Now
from ..warnings import place_text
from .state import StaffSource, context_kind
from .text import plain_text

# =========================================================================
# Lines
# =========================================================================


@dataclass(eq=False)
class LineSource:
    """A staff or a line without a staff, with what it says about its place.

    above and below are the names of the lines next to it that the score
    gives; affinity is 1 or -1 for the staff to which it is closer.  staff is
    the nearest StaffSource, side is where the line stands from it, above or
    below, or None inside it.  events are those of a line without a staff.
    """
    context: Context
    kind: str
    ancestors: list
    staff: Optional[StaffSource] = None
    side: Optional[str] = None
    events: list = field(default_factory=list)

    @property
    def above(self):
        """The name of the line above which it stands, or None."""
        return self.context.text("alignAboveContext")

    @property
    def below(self):
        """The name of the line below which it stands, or None."""
        return self.context.text("alignBelowContext")

    @property
    def affinity(self):
        """The direction in which its staff is, or None."""
        return self.context.get("VerticalAxisGroup.staff-affinity")


def order_lines(lines):
    """Returns staves and lines from top to bottom.

    lines: in the order in which LilyPond has created them, which holds unless
        the score names another line next to them
    """
    ordered = []

    def index_of(name):
        """Returns the index of the line with a name, or None."""
        if name is None:
            return None

        for index, line in enumerate(ordered):
            if line.context.id == name:
                return index

        return None

    for line in lines:
        above = index_of(line.above)
        below = index_of(line.below)

        if above is not None:
            ordered.insert(above, line)
        elif below is not None:
            ordered.insert(below + 1, line)
        else:
            ordered.append(line)

    return ordered


def attach_lines(state):
    """Gives each line its nearest staff, and orders the staves.

    The items of a line of dynamics are then those of a voice of that staff.
    """
    lines = order_lines(state.lines)
    state.ordered = lines

    for index, line in enumerate(lines):
        if line.kind == "staff":
            continue

        above = [other for other in lines[:index] if other.kind == "staff"]
        below = [other for other in lines[index:] if other.kind == "staff"]
        nearest = above[-1:] + below[:1]

        if line.affinity == -1:
            nearest.reverse()

        # A line can also be a voice, which has a staff around it.
        around = line.context.get("staff")
        own = state.staff_of(around) if around is not None else None
        staff = state.staff_of(nearest[0].context) if nearest else None
        line.staff = own or staff

        if line.staff and line.staff.context not in line.ancestors:
            is_above = any(other.context is line.staff.context
                           for other in lines[index:])
            line.side = "above" if is_above else "below"

        if staff is not None and line.kind == "dynamics":
            voice = state.voice_of(line.context)
            voice.move(staff.context, Now(0, 0))
            voice.side = line.side
            staff.staff.voices.append(voice.voice)

    state.staves = [state.staff_of(line.context) for line in lines
                    if line.kind == "staff"]


# =========================================================================
# Names
# =========================================================================

def is_ensemble(context):
    """Returns whether the score marks a staff as played by several."""
    return lookup(context.get("InstrumentName.details"), "ensemble") is True


def read_names(state, context):
    """Keeps the present names of a staff or of a context around staves."""
    names = (context.get("instrumentName"), context.get("shortInstrumentName"))

    if names != (None, None) and names not in state.names[context]:
        state.names[context].append(names)


def names_of(state, context):
    """Returns the names of a context as pairs of a long and a short text,
    first the one that it had first.  Empty ones do not count."""
    result = []

    for names in state.names.get(context, []):
        texts = tuple(
            state.attempt("a name is not exported", plain_text, state,
                          name) or ""
            for name in names)

        if texts != ("", ""):
            result.append(texts)

    return result


def warn_of_failures(state):
    """Gives the warnings for the errors while the score was read, each with
    the bar and the name of the part if they are known."""
    # A name that cannot be read adds a failure to the list.
    for failure, text, now, context in state.failures:
        around = [] if context is None else [context] + context.around()
        names = [name for other in around
                 if context_kind(other) == "staff" or other.is_a("GrandStaff")
                 for name, _ in names_of(state, other) if name]
        place = place_text(state.report.bar_at(now),
                           '"%s"' % names[0] if names else None)
        state.warnings.warn_of_error(failure, text, place)


def part_title(state, owner, sources):
    """Returns the names of a part, and warns of others in it.

    owner: the context that is the part
    sources: its staves
    """
    contexts = [owner] + [source.context for source in sources]
    names = []

    for context in dict.fromkeys(contexts):
        for name in names_of(state, context):
            if name not in names:
                names.append(name)

    chosen = next((name for name in names if name[0]),
                  names[0] if names else ("", ""))

    for text in (text for name in names for text in name):
        if text and text not in chosen:
            state.warn('the name "%s" is not exported: a part has only one '
                       'name' % text)

    return chosen


# =========================================================================
# Parts
# =========================================================================

class PartFinder:
    """Finds the context that is the part of each staff."""

    def __init__(self, state):
        """state: has the staves, in order."""
        self.state = state
        self.ancestors = {line.context: line.ancestors
                          for line in state.lines if line.kind == "staff"}

    def brace_of(self, source):
        """Returns the outermost context with a brace around a staff."""
        for context in reversed(self.ancestors[source.context]):
            if context.is_a("GrandStaff"):
                return context

        return None

    def unit_of(self, source):
        """Returns the context that is a part when its brace is not one."""
        for context in self.ancestors[source.context]:
            if context.is_a("PianoStaff"):
                return context

        return source.context

    def has_several_names(self, sources):
        """Returns whether the units of some staves have different names."""
        names = [names_of(self.state, self.unit_of(source))
                 for source in sources]
        return len({name[0] for name in names if name}) > 1

    def voice_leaves(self, sources):
        """Returns whether a voice goes from one unit of some staves to
        another."""
        for voice in self.state.voices:
            staves = [self.state.staff_of(context)
                      for context, _ in voice.moves]
            units = {self.unit_of(staff) for staff in staves
                     if staff in sources}

            if len(units) > 1:
                return True

        return False

    def owner_of(self, source):
        """Returns the context that is the part of a staff.

        A GrandStaff is several parts when its staves have different names
        and no voice goes from one to another.
        """
        brace = self.brace_of(source)

        if brace is None:
            return source.context

        if brace.is_a("PianoStaff"):
            return brace

        sources = [other for other in self.state.staves
                   if self.brace_of(other) is brace]

        if self.has_several_names(sources) and not self.voice_leaves(sources):
            return self.unit_of(source)

        return brace


def part_sources(state):
    """Returns pairs of the context of each part and its staves, in the order
    of their first staff."""
    finder = PartFinder(state)
    parts = {}

    for source in state.staves:
        parts.setdefault(finder.owner_of(source), []).append(source)

    return list(parts.items())


# =========================================================================
# Groups
# =========================================================================

def unsigned_groups(state):
    """Returns the contexts with a name for which LilyPond makes no sign, in
    the form of State.signs."""
    ancestors = {line.context: line.ancestors for line in state.lines}
    around = dict.fromkeys(context for line in state.lines
                           for context in line.ancestors)
    signed = [sign[0] for sign in state.signs]
    result = []

    for context in around:
        if (context in signed or state.staff_of(context) is not None
                or not names_of(state, context)):
            continue

        result.append((context, "none",
                       [source for source in state.staves
                        if context in ancestors[source.context]]))

    return result


def has_connected_bars(state, context):
    """Returns whether bar lines go through a group, because of the group or
    of a context around it."""
    around = [context] + context.around()
    return any(other in state.connected for other in around)


def make_groups(state, parts):
    """Returns the groups of parts, the outer ones first.

    They are the signs at the start of the system.
    parts: the pairs from part_sources
    """
    owners = [owner for owner, _ in parts]
    part_of = {source: index for index, (_, sources) in enumerate(parts)
               for source in sources}
    named = set()
    groups = []

    for context, sign, sources in state.signs + unsigned_groups(state):
        indices = [part_of[source] for source in sources if source in part_of]
        names = [] if context in named else names_of(state, context)
        name, short_name = names[0] if names else ("", "")
        named.add(context)

        if not indices or context in owners:
            continue

        first, last = min(indices), max(indices)

        # A group of one part is there only for its name.
        if first == last:
            if not name:
                continue

            sign = "none"

        groups.append(Group(first, last, sign, name, short_name,
                            has_connected_bars(state, context)))

    return sorted(groups, key=lambda group: (group.first, -group.last))


def add_line(state, context):
    """Adds the LineSource of a context, if it is a line or a staff.

    Returns it, or None.  A voice is a line too, because it can have figures.
    """
    kind = context_kind(context)
    kind = "figures" if kind == "voice" else kind

    if kind not in ("staff", "dynamics", "lyrics", "chords", "figures",
                    "frets"):
        return None

    line = LineSource(context, kind, context.around())
    state.lines.append(line)
    return line
