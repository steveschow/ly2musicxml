"""Makes the <attributes> of a measure from the settings of staves."""

from fractions import Fraction

from ..model import written_clef
from .pitches import pitch_elements, step_name
from .xml import element

# The steps in the order in which sharps are added to a key.
SHARP_STEPS = (3, 0, 4, 1, 5, 2, 6)


# =========================================================================
# Keys
# =========================================================================

def fifths_alterations(fifths):
    """Returns the alterations of an ordinary key, by step.

    fifths: the number of sharps, or minus the number of flats
    """
    if fifths < 0:
        return dict.fromkeys(SHARP_STEPS[::-1][:-fifths], Fraction(-1, 2))

    return dict.fromkeys(SHARP_STEPS[:fifths], Fraction(1, 2))


def ordinary_key(key):
    """Returns the elements for a key with only sharps or only flats in their
    usual order, or None."""
    alterations = {item.step: item.alteration for item in key.alterations}
    is_ordinary = (len(alterations) == len(key.alterations)
                   and all(item.octave is None for item in key.alterations))
    fifths = next((fifths for fifths in range(-7, 8)
                   if is_ordinary
                   and alterations == fifths_alterations(fifths)), None)

    if fifths is None:
        return None

    # The place of the tonic in the circle of fifths, from C.
    step, alteration = key.tonic
    place = (0, 2, 4, -1, 1, 3, 5)[step] + 14 * alteration
    mode = {fifths: "major", fifths + 3: "minor"}.get(place)
    return [element("fifths", fifths), mode and element("mode", mode)]


def other_key(key):
    """Returns the elements for any other key: each step with its alteration,
    and the octave for those that hold in one octave only."""
    steps = []
    octaves = []

    for number, item in enumerate(key.alterations, 1):
        steps += [element("key-step", step_name(item.step)),
                  element("key-alter", 2 * item.alteration)]

        if item.octave is not None:
            octaves.append(element("key-octave", item.octave, number=number))

    return steps + octaves


# =========================================================================
# The settings
# =========================================================================

def key_element(setting, shared):
    """Returns the element for a key."""
    return element("key", ordinary_key(setting.value)
                   or other_key(setting.value),
                   number=shared["number"], color=setting.color,
                   print_object=shared["print_object"])


# The meters that LilyPond prints as a sign in its style C.
COMMON_METERS = {"common": [((4,), 4)], "cut": [((2,), 2)]}


def meter_element(setting, shared):
    """Returns the element for a time signature.  One without a fraction is
    that of music without meter."""
    fractions, style = setting.value
    symbol = None
    parts = []

    if style == "single-number":
        symbol = style
    elif style == "C":
        symbol = next((name for name, usual in COMMON_METERS.items()
                       if fractions == usual), None)

    for beats, unit in fractions:
        parts += [element("beats", "+".join(map(str, beats))),
                  element("beat-type", unit)]

    return element("time", parts or element("senza-misura"),
                   number=shared["number"], color=setting.color,
                   symbol=symbol,
                   print_object=shared["print_object"])


def clef_element(setting, shared):
    """Returns the element for a clef."""
    clef = written_clef(setting.value)
    return element("clef", element("sign", clef.sign),
                   clef.line is not None and element("line", clef.line),
                   clef.octaves != 0 and element("clef-octave-change",
                                                 clef.octaves),
                   number=shared["number"], size=clef.cue and "cue",
                   color=setting.color, print_object=shared["print_object"])


def form_element(setting, shared):
    """Returns the element for the lines and strings of a staff.  LilyPond
    counts strings from above, and MusicXML lines from below."""
    lines, tuning = setting.value
    tunings = [element("staff-tuning", pitch_elements(pitch, "tuning-"),
                       line=line)
               for line, pitch in enumerate(reversed(tuning), 1)]
    return element("staff-details", element("staff-lines", lines), tunings,
                   **shared)


def transposition_element(setting, shared):
    """Returns the element for a transposition: whole octaves, and the
    rest."""
    steps, semitones = setting.value
    octaves = abs(steps) // 7 * (-1 if steps < 0 else 1)
    return element("transpose", element("diatonic", steps - 7 * octaves),
                   element("chromatic", semitones - 12 * octaves),
                   octaves != 0 and element("octave-change", octaves),
                   number=shared["number"])


# The function for each kind, in the order of the schema.  <staves> stands
# after the second.
MAKERS = {"key": key_element, "meter": meter_element, "clef": clef_element,
          "form": form_element, "transposition": transposition_element}


def attributes_element(entries, divisions=None, staves=1):
    """Returns the <attributes> for the settings at one time.

    entries: those with the settings
    divisions, staves: for the start of a part: the divisions of a quarter
        note, and the number of its staves
    """
    parts = {}

    for kind, make in MAKERS.items():
        parts[kind] = []

        for entry in entries:
            setting = entry.content

            if setting.kind == kind:
                shared = {"number": entry.staff,
                          "print_object": "no" if setting.hidden else None}
                parts[kind].append(make(setting, shared))

    return element("attributes",
                   divisions and element("divisions", divisions),
                   parts["key"], parts["meter"],
                   divisions and staves > 1 and element("staves", staves),
                   parts["clef"], parts["form"], parts["transposition"])
