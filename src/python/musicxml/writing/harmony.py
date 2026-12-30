"""Makes the elements of chord symbols, chord diagrams and figured bass."""

from collections import namedtuple
from fractions import Fraction

from .pitches import accidental_name, pitch_elements
from .xml import element

# =========================================================================
# Kinds of chords
# =========================================================================

# The notes of each kind above the root: numbers with b or # for an
# alteration, bb for two.  One in parentheses may be missing from the chord.
KINDS = """
    major               3 5
    minor               b3 5
    augmented           3 #5
    diminished          b3 b5
    suspended-second    2 5
    suspended-fourth    4 5
    power               5
    major-sixth         3 5 6
    minor-sixth         b3 5 6
    dominant            3 5 b7
    major-seventh       3 5 7
    minor-seventh       b3 5 b7
    major-minor         b3 5 7
    augmented-seventh   3 #5 b7
    half-diminished     b3 b5 b7
    diminished-seventh  b3 b5 bb7
    dominant-ninth      3 5 b7 9
    major-ninth         3 5 7 9
    minor-ninth         b3 5 b7 9
    dominant-11th       (3) 5 b7 9 11
    major-11th          (3) 5 7 9 11
    minor-11th          b3 5 b7 9 11
    dominant-13th       3 5 b7 9 (11) 13
    major-13th          3 5 7 9 (11) 13
    minor-13th          b3 5 b7 9 (11) 13
"""

# A note of a kind: its number, its alteration in whole tones, and whether it
# may be missing.
KindStep = namedtuple("KindStep", "number alteration optional")

# A change of a kind: the type is add, alter or subtract.
Degree = namedtuple("Degree", "number alteration type")


def read_kind_step(text):
    """Returns the KindStep for a note in the table."""
    inside = text.strip("()")
    return KindStep(int(inside.lstrip("b#")),
                    Fraction(inside.count("#") - inside.count("b"), 2),
                    inside != text)


KIND_STEPS = {name: [read_kind_step(step) for step in steps]
              for name, *steps in map(str.split, KINDS.split("\n")[1:-1])}


def kind_degrees(kind_steps, steps):
    """Returns what has to be changed in a kind to give some notes, as
    Degrees.

    kind_steps: the KindSteps of the kind
    steps: pairs of the number and the alteration of each note
    """
    left = list(steps)
    result = []

    for number, alteration, optional in kind_steps:
        same = [step for step in left if step[0] == number]

        if (number, alteration) in same:
            left.remove((number, alteration))
        elif same:
            left.remove(same[0])
            result.append(Degree(number, same[0][1] - alteration, "alter"))
        elif not optional:
            result.append(Degree(number, 0, "subtract"))

    for number, alteration in left:
        # An added seventh counts from the minor one.
        if number == 7:
            alteration += Fraction(1, 2)

        result.append(Degree(number, alteration, "add"))

    return sorted(result, key=lambda degree: degree.number)


def find_kind(steps):
    """Returns the name of the kind that needs the fewest changes, and its
    Degrees.

    steps: as for kind_degrees
    """
    degrees = {name: kind_degrees(kind_steps, steps)
               for name, kind_steps in KIND_STEPS.items()}
    best = min(degrees, key=lambda name: len(degrees[name]))
    return best, degrees[best]


# =========================================================================
# Chord symbols and diagrams
# =========================================================================

def frame_element(frame):
    """Returns the element for a chord diagram."""
    notes = [element("frame-note", element("string", dot.string),
                     element("fret", dot.fret),
                     dot.finger is not None and element("fingering",
                                                        dot.finger),
                     dot.barre and element("barre", type=dot.barre))
             for dot in frame.dots]
    return element("frame", element("frame-strings", frame.strings),
                   element("frame-frets", frame.frets),
                   frame.first is not None and element("first-fret",
                                                       frame.first),
                   notes, unplayed="x" if frame.muted else None)


def harmony_element(item, staff):
    """Returns the element for a chord symbol.

    A diagram without a chord symbol has a symbol that is not printed.
    staff: the number that is written, or None
    """
    is_hidden = item.kind == "chord-diagram"
    kind = "none"
    degrees = []

    if item["root"] is not None:
        kind, degrees = find_kind(item["steps"])

    return element(
        "harmony",
        element("root", pitch_elements(item["root"] or (0, 0), "root-")),
        element("kind", kind),
        item["bass"] and element("bass", pitch_elements(item["bass"],
                                                        "bass-")),
        [element("degree", element("degree-value", degree.number),
                 element("degree-alter", 2 * degree.alteration),
                 element("degree-type", degree.type)) for degree in degrees],
        item["frame"] and frame_element(item["frame"]),
        staff is not None and element("staff", staff),
        print_object="no" if is_hidden else None, print_frame=is_hidden,
        placement=item["side"], color=item["color"])


# =========================================================================
# Figured bass
# =========================================================================

def figure_element(figure):
    """Returns the element for a figure."""
    if figure.line in ("continue", "stop"):
        return element("figure", element("extend", type=figure.line))

    prefix = None
    suffix = figure.mark

    if figure.alteration is not None:
        name = accidental_name(figure.alteration)

        if figure.number is None or figure.mark or figure.side == "left":
            prefix = name
        else:
            suffix = name

    return element(
        "figure", prefix and element("prefix", prefix, color=figure.color),
        figure.number is not None and element("figure-number", figure.number,
                                              color=figure.color),
        suffix and element("suffix", suffix, color=figure.color),
        figure.line and element("extend", type=figure.line))


def figures_element(item, duration):
    """Returns the element for the figures at a time.  An item without figures
    is one empty figure.

    duration: in divisions
    """
    figures = [figure_element(figure) for figure in item["figures"] or []]
    return element("figured-bass", figures or element("figure"),
                   element("duration", duration),
                   parentheses=item["parentheses"], placement=item["side"])
