"""Makes the <barline> elements."""

from .xml import element

# The style for each glyph of LilyPond, without dots, brackets and segno.
BAR_STYLES = {
    "|": "regular", "||": "light-light", "|.": "light-heavy",
    ".|": "heavy-light", "..": "heavy-heavy", ".": "heavy", "!": "dashed",
    ";": "dotted", "'": "tick", ",": "short", "": "none",
}


def find_style(bar, glyph, warn):
    """Returns the style of a bar line, or None when it needs none.

    glyph: what stands here of the bar line
    warn: called with the text of a warning
    """
    line = "".join(character for character in glyph
                   if character not in ":[]S")

    # Only dots or a segno.
    if line == "" and glyph != "":
        return None

    if line not in BAR_STYLES:
        warn('the bar line "%s" is exported as an ordinary one' % glyph)
        return "regular"

    # The ordinary bar line at the edge of a measure is not written.
    if (line == "|" and not bar["color"]
            and bar["location"] != "middle"):
        return None

    return BAR_STYLES[line]


def ending_element(ending, is_left):
    """Returns the element for an end of an ending."""
    return element("ending", is_left and ending["text"],
                   number=", ".join(map(str, ending["numbers"])),
                   type=ending["type"], color=ending["color"])


def repeat_element(bar, glyph, ending, is_left):
    """Returns the element for a repeat sign.

    glyph: what stands here of the bar line
    ending: the item for an ending here, or None
    """
    times = None

    if not is_left and not ending and (bar["times"] or 0) > 2:
        times = bar["times"]

    has_wings = "[" in glyph or "]" in glyph
    return element("repeat", direction="forward" if is_left else "backward",
                   times=times, winged="straight" if has_wings else None)


def bar_element(bar, warn):
    """Returns the <barline> for a bar line, or None for an ordinary one.

    bar: the item, whose location is left, right or middle
    warn: called with the text of a warning
    """
    location = bar["location"]
    is_left = location == "left"
    part, ending = {"left": ("start", bar["ending_start"]),
                    "right": ("end", bar["ending_stop"]),
                    "middle": ("glyph", None)}[location]
    glyph = bar[part]
    glyph = "|" if glyph is None else glyph.partition("-")[0]
    style = find_style(bar, glyph, warn)
    has_segno = "S" in glyph
    has_repeat = ":" in glyph

    if not (style or has_segno or has_repeat or ending):
        return None

    return element("barline",
                   style and element("bar-style", style, color=bar["color"]),
                   has_segno and element("segno"),
                   ending and ending_element(ending, is_left),
                   has_repeat and repeat_element(bar, glyph, ending, is_left),
                   location=location, segno=bar["segno"] if has_segno
                   else None)
