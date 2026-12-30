"""The elements and names for pitches, alterations and written values."""

from fractions import Fraction

from .xml import element

# From a maxima, whose base-2 logarithm is -3.
TYPE_NAMES = ("maxima", "long", "breve", "whole", "half", "quarter", "eighth",
              "16th", "32nd", "64th", "128th", "256th", "512th", "1024th")

ACCIDENTAL_NAMES = {
    Fraction(-3, 2): "triple-flat",
    Fraction(-1): "flat-flat",
    Fraction(-3, 4): "three-quarters-flat",
    Fraction(-1, 2): "flat",
    Fraction(-1, 4): "quarter-flat",
    Fraction(0): "natural",
    Fraction(1, 4): "quarter-sharp",
    Fraction(1, 2): "sharp",
    Fraction(3, 4): "three-quarters-sharp",
    Fraction(1): "double-sharp",
    Fraction(3, 2): "triple-sharp",
}


def type_name(written):
    """Returns the name of a Written value, without its dots, or None for one
    that has no name in MusicXML."""
    index = written.log + 3
    return TYPE_NAMES[index] if 0 <= index < len(TYPE_NAMES) else None


def step_name(step):
    """Returns the letter of a step, which counts from C."""
    return "CDEFGAB"[step % 7]


def accidental_name(alteration):
    """Returns the name for an alteration in whole tones."""
    return ACCIDENTAL_NAMES.get(alteration, "other")


def pitch_elements(pitch, prefix=""):
    """Returns the elements for a pitch.

    pitch: a Pitch, or only its step and alteration
    prefix: that of the names, as in <root-step>
    """
    step, alteration, *octave = pitch
    return [element(prefix + "step", step_name(step)),
            alteration != 0 and element(prefix + "alter", 2 * alteration),
            [element(prefix + "octave", value) for value in octave]]
