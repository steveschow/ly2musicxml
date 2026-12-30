"""Loads the report of a book that report.scm has written.

Each line of the report is a JSON object.  Values that JSON does not have are
objects with one key that starts with "$"; they become the classes below.  A
reference to a context, an event or an object becomes that Context, Event or
Object itself, also when its own line comes later.

One thing is lost: LilyPond has no difference between the pair (a . (b c)) and
the list (a b c), so both come as the list [a, b, c].  Whoever expects a pair
whose second part can be a list must allow for that, as entries does.
"""

import json
from collections import namedtuple
from dataclasses import dataclass, field
from fractions import Fraction

from .model import Now, Pitch

# =========================================================================
# Values of LilyPond
# =========================================================================

# A pair that is not a list, such as an entry (name . value).
Pair = namedtuple("Pair", "first second")

# A written value: a base-2 logarithm, a number of dots, and a factor.
Duration = namedtuple("Duration", "log dots scale")

# A function of LilyPond, of which only the name is known.
Procedure = namedtuple("Procedure", "name")

# A value that has no form in the report, as LilyPond prints it.
Other = namedtuple("Other", "text")


@dataclass(eq=False)
class Markup:
    """A command for a text, with its arguments.

    types says for each argument whether it is a markup, a markup-list or
    other.  prints has the markups that a command of the score prints, and is
    None for LilyPond's own; while the report is loaded it is a number.
    placements and details are those of a chord diagram
    that LilyPond had to read.
    """
    command: str
    types: list
    arguments: list
    prints: list = None
    placements: list = None
    details: list = None


@dataclass(eq=False)
class Music:
    """A piece of music inside a text."""
    values: dict

    def __getitem__(self, name):
        """Returns a property by its name, or None when it is not set."""
        return self.values.get(name)


# =========================================================================
# What happens in a score
# =========================================================================

class Values:
    """What a Context, an Event and an Object have in common: properties.

    A score can set most of them to anything.  The methods for one type return
    the default for a value of any other type.
    """

    def get(self, name, default=None):
        """Returns a property, or a default when it is not set."""
        value = self.values.get(name)
        return default if value is None or value == [] else value

    def text(self, name):
        """Returns a property that is a text, or None."""
        value = self.get(name)
        return value if isinstance(value, str) else None

    def number(self, name, default=0):
        """Returns a property that is a number, or a default."""
        value = self.get(name)
        return value if is_number(value) else default

    def items(self, name):
        """Returns a property that is a list, or an empty list."""
        value = self.get(name)
        return value if isinstance(value, list) else []


def is_number(value):
    """Returns whether a value is a number.  In Python True is one too."""
    return (isinstance(value, (int, float, Fraction))
            and not isinstance(value, bool))


@dataclass(eq=False)
class Context(Values):
    """A context, such as a staff or a voice.

    types has the name of the context and those from which it is derived.
    values are those of the present moment while the history of the score is
    replayed, and after that those at its end.  A property such as
    Object.property is one that the context sets for its objects.
    """
    type: str = ""
    types: list = field(default_factory=list)
    id: str = ""
    parent: "Context" = None
    values: dict = field(default_factory=dict)

    def is_a(self, name):
        """Returns whether the context is of a type or derived from it."""
        return name in self.types

    def around(self):
        """Returns the contexts around this one, first the nearest, without
        the score."""
        result = []
        context = self.parent

        while context is not None and context.types:
            if context.is_a("Score"):
                break

            result.append(context)
            context = context.parent

        return result


@dataclass(eq=False)
class Event(Values):
    """An event that a context has received, or that was found inside one.

    context is None for one that no context has received.  The first of its
    classes is its own; the others are more general.
    """
    context: Context = None
    now: Now = None
    classes: list = field(default_factory=lambda: [""])
    values: dict = field(default_factory=dict)

    @property
    def length(self):
        """The length of the event in whole notes, without grace time."""
        return self.get("length", Now(0, 0)).time


@dataclass(eq=False)
class Object(Values):
    """A graphical object, such as a notehead.

    now is when LilyPond has made it, and end when it ended, or None.  settings
    are properties as the score or LilyPond has set them, which can be a
    Procedure; values are those that LilyPond has calculated.  live is false
    for one that LilyPond has removed: it is only known from other objects.
    """
    name: str = ""
    context: Context = None
    now: Now = None
    end: Now = None
    event: Event = None
    live: bool = False
    settings: dict = field(default_factory=dict)
    values: dict = field(default_factory=dict)

    def related(self, name):
        """Returns the objects to which a property leads, as a list."""
        value = self.get(name, [])
        value = value if isinstance(value, list) else [value]
        return [item for item in value if isinstance(item, Object)]

    @property
    def printed(self):
        """Whether LilyPond prints the object."""
        return (self.live and self.settings.get("transparent") is not True
                and self.settings.get("stencil") not in (None, False))


@dataclass(eq=False)
class ScoreReport:
    """Everything that is known of one score.

    history has the lines of kind "set", "event", "context" and "step" in the
    order in which they happened, as pairs of the kind and the data.  errors
    are about what is not in the report: what is left out, what has gone wrong,
    the time and the Context, which can be None.  systems
    and pages are the times at which they start.  heights has for each system a
    dictionary from Objects beside a staff, and the symbols of the staves, to
    their heights above the origin of the system, in thousandths of the space
    between two staff lines.  headers has the values of each \\header block that
    holds for the score, first its own.
    """
    head: dict
    headers: list = field(default_factory=list)
    history: list = field(default_factory=list)
    objects: list = field(default_factory=list)
    errors: list = field(default_factory=list)
    end: dict = field(default_factory=dict)
    systems: list = field(default_factory=list)
    pages: list = field(default_factory=list)
    heights: list = field(default_factory=list)

    def bar_at(self, now):
        """Returns the number that LilyPond gives the bar at a Now, or None.
        Only the warning for an error needs it."""
        for kind, data in self.history:
            if kind == "step" and data["time"] == now:
                return data["timings"][0]["currentBarNumber"]

        return None


# =========================================================================
# Lists of LilyPond
# =========================================================================

def entries(alist):
    """Returns the entries of a list of pairs as tuples of a key and a value.

    alist: a list with entries (key . value).  In the report an entry whose
        value is a list has become one list, of the key and those things.
    """
    result = []

    if not isinstance(alist, list):
        return []

    for entry in alist:
        if isinstance(entry, Pair):
            result.append((entry.first, entry.second))
        elif isinstance(entry, list) and entry:
            result.append((entry[0], entry[1:]))

    return result


def lookup(alist, key, default=None):
    """Returns the value of a key in a list of pairs, or a default.

    alist: as for entries
    key: compared with ==
    """
    for name, value in entries(alist):
        if name == key:
            return value

    return default


# =========================================================================
# Loading
# =========================================================================

def read_real(text):
    """Returns a real number as LilyPond writes it: infinity is "+inf.0"."""
    return float(text.replace("inf.0", "inf").replace("nan.0", "nan"))


class _Loader:
    """Turns the lines of one score into a ScoreReport."""

    def __init__(self, head, waiting):
        """head: the line "score", still as text
        waiting: gets the Markups for which a line "prints" will come
        """
        self.waiting = waiting
        self.contexts = {}
        self.events = {}
        self.objects = {}
        self.makers = {
            "$fraction": lambda value: Fraction(value[0], value[1]),
            "$real": read_real,
            "$moment": lambda value: Now(value[0], value[1]),
            # The middle C of LilyPond has octave 0, and here octave 4.
            "$pitch": lambda value: Pitch(value[0], value[1], value[2] + 4),
            "$duration": lambda value: Duration(*value),
            "$pair": lambda value: Pair(*value),
            "$procedure": Procedure,
            "$other": Other,
            "$music": Music,
            "$markup": self.make_markup,
            "$table": lambda value: dict(entries(value)),
            "$context": lambda value: self.known(self.contexts, value,
                                                 Context),
            "$event": lambda value: self.known(self.events, value, Event),
            "$object": lambda value: self.known(self.objects, value, Object),
        }
        self.decoder = json.JSONDecoder(object_hook=self.make)
        self.report = ScoreReport(self.decoder.decode(head))

    @staticmethod
    def known(things, number, kind):
        """Returns the thing with a number, and makes an empty one if it is
        new.

        things: the known ones by number
        kind: the class of a new one
        """
        if number not in things:
            things[number] = kind()

        return things[number]

    def make(self, content):
        """Returns the value for a JSON object.

        content: its keys and values, which have been made already
        """
        if len(content) == 1:
            (key, value), = content.items()

            if key in self.makers:
                return self.makers[key](value)

        return content

    def make_markup(self, value):
        """Returns the Markup with some fields."""
        markup = Markup(**value)

        if markup.prints is not None:
            self.waiting.append(markup)

        return markup

    def try_to_add(self, text):
        """Adds a line of the report, or an error when that fails."""
        try:
            self.add(text)
        except (ValueError, LookupError, TypeError) as error:
            self.report.errors.append((
                "something is not exported",
                "the report of LilyPond cannot be read: %s" % error, None,
                None))

    def add(self, text):
        """Adds a line of the report.

        text: the line
        """
        data = self.decoder.decode(text)
        kind = data["line"]

        if kind == "context":
            context = data["number"]
            context.type = data["type"]
            context.types = data["types"]
            context.id = data["id"]
            context.parent = data["parent"] or None
            self.report.history.append((kind, context))
        elif kind == "event":
            event = data["number"]
            event.context = data["context"] or None
            event.now = data["time"] or None
            event.classes = data["classes"] or [""]
            event.values = data["values"]

            if event.context is not None:
                self.report.history.append((kind, event))
        elif kind == "object":
            item = data["number"]
            item.name = data["name"]
            item.context = data["context"] or None
            item.now = data["time"] or None
            item.end = data["end"] or None
            item.event = data["event"] or None
            item.live = True
            item.settings = data["set"]
            item.values = data["values"]
            self.report.objects.append(item)
        elif kind == "end":
            self.report.end = data
        elif kind == "error":
            article = "an" if data["kind"] in ("event", "object") else "a"
            self.report.errors.append((
                "%s %s (%s) is not exported"
                % (article, data["kind"], data["name"]), data["text"],
                data["time"] or None, data["context"] or None))
        else:
            self.report.history.append((kind, data))


def headers_of(book, outer=()):
    """Returns the \\header blocks that hold for each score of a book, in the
    order in which LilyPond processes the scores.

    A score comes once for each of its layouts, or once when it has no output
    block at all, but never when its music has no length.
    book: the values of the book, or of a part of it
    outer: the blocks around it, first the nearest
    """
    outer = [book["header"], *outer]
    result = []

    for part in book["parts"]:
        result += headers_of(part, outer)

    for score in book["scores"]:
        count = score["kinds"].count("layout") if score["kinds"] else 1

        if score["length"] != Now(0, 0):
            result += [[score["header"], *outer]] * count

    return result


def load(path):
    """Returns the ScoreReport of each score in a report.

    A line that cannot be read is left out, with a text in errors.
    path: the file that report.scm has written
    """
    waiting = []
    prints = {}
    loaders = []

    with open(path, encoding="utf-8") as lines:
        # The first line is that of the book.
        general = _Loader(next(lines), waiting)

        for text in lines:
            kind = text[:text.index(",")]

            if kind == '{"line":"score"':
                loaders.append(_Loader(text, waiting))
            elif kind == '{"line":"prints"':
                data = general.decoder.decode(text)
                prints[data["number"]] = data["markups"]
            elif kind == '{"line":"pages"':
                loader = loaders[json.loads(text)["score"]]
                data = loader.decoder.decode(text)
                report = loader.report
                report.heights = [dict(entries(system))
                                  for system in data["heights"]]
                report.systems = [now.time for now in data["systems"]]
                report.pages = [now.time for now in data["pages"]]
            else:
                loaders[-1].try_to_add(text)

    for markup in waiting:
        markup.prints = prints.get(markup.prints, [])

    reports = [loader.report for loader in loaders]
    headers = headers_of(general.report.head["content"])

    # Scores inside texts are not among those of the book.
    for report in reports:
        if not report.head["text"] and headers:
            report.headers = headers.pop(0)

    return reports
