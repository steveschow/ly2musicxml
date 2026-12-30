"""Makes the <score-partwise> element of a score."""

from ..model import PageSize
from .notes import instrument_id
from .parts import PartWriter, find_divisions
from .spans import arpeggio_numbers
from .xml import element

# =========================================================================
# Titles and layout
# =========================================================================

# Fields of \header that MusicXML has no element for.
OTHER_TITLES = ("dedication", "subtitle", "subsubtitle", "instrument",
                "meter")

# The titles that a <credit> shows, a line for each, and the standard type of
# each, or None.  Those in a row of several fields share one <credit>, so that
# they cannot be printed on top of each other.
TITLE = (("title", "title"),)
SUBTITLES = (("subtitle", "subtitle"), ("subsubtitle", None),
             ("instrument", None))
LEFT_TITLES = (("poet", "lyricist"), ("lyricist", "lyricist"),
               ("meter", None), ("piece", None))
RIGHT_TITLES = (("composer", "composer"), ("arranger", "arranger"),
                ("opus", None))
COPYRIGHT = (("copyright", "rights"),)

# The page and the staff height, in millimeters, of a file that does not state
# them: A4.
USUAL_PAGE = PageSize(210, 297, 10, 10, 10, 10)
USUAL_HEIGHT = 7

# The distance between two lines of titles, in tenths.
TITLE_LINE = 50


def title_elements(titles):
    """Returns what comes before <identification>.

    titles: the text of each field
    """
    def field(name, title):
        """Returns the element for a field, or None when it is not set."""
        return title in titles and element(name, titles[title])

    work = [field("work-number", "opus"), field("work-title", "title")]
    return [any(work) and element("work", work),
            field("movement-title", "piece")]


def supports_element(option, name, attribute=None, value=None):
    """Returns the element that says whether the file has all of something.

    option: the value of the option for it
    name: the element of which it speaks
    attribute, value: those that this element then has
    """
    return element("supports", element=name,
                   type="yes" if option == "all" else "no",
                   attribute=attribute, value=value)


def identification_element(titles, software, options):
    """Returns the <identification>.

    software: the name and version of LilyPond
    """
    creators = [element("creator", titles[field], type=kind)
                for kind, field in (("composer", "composer"),
                                    ("arranger", "arranger"),
                                    ("lyricist", "poet"))
                if field in titles]

    if "lyricist" in titles and titles["lyricist"] != titles.get("poet"):
        creators.append(element("creator", titles["lyricist"],
                                type="lyricist"))

    encoding = element(
        "encoding", element("software", software),
        supports_element(options["musicxmlBeams"], "beam"),
        supports_element(options["musicxmlStems"], "stem"),
        supports_element(options["musicxmlLineBreaks"], "print",
                         "new-system", "yes"),
        supports_element(options["musicxmlPageBreaks"], "print", "new-page",
                         "yes"))
    others = [element("miscellaneous-field", titles[name], name=name)
              for name in OTHER_TITLES if name in titles]
    return element(
        "identification", creators,
        "copyright" in titles and element("rights", titles["copyright"]),
        encoding, others and element("miscellaneous", others))


def rounded(value, digits):
    """Returns a number as text, without zeros at its end."""
    return ("%.*f" % (digits, value)).rstrip("0").rstrip(".")


def stated_sizes(score, options):
    """Returns the staff height and the PageSize that the options want in the
    file.  Each is None when the file does not state it."""
    height = score.staff_height
    page = score.page_size if options["musicxmlPageSize"] else None

    if not height or not (page or options["musicxmlStaffSize"]):
        return None, None

    return height, page


def defaults_element(height, page):
    """Returns the <defaults>, or None.

    The staff height is 40 tenths, the unit of all other lengths.
    height, page: the result of stated_sizes
    """
    if not height:
        return None

    def tenths(value):
        """Returns a length in millimeters as text in tenths."""
        return rounded(40 * value / height, 2)

    layout = None

    if page:
        layout = element(
            "page-layout",
            element("page-height", tenths(page.height)),
            element("page-width", tenths(page.width)),
            element("page-margins",
                    element("left-margin", tenths(page.left)),
                    element("right-margin", tenths(page.right)),
                    element("top-margin", tenths(page.top)),
                    element("bottom-margin", tenths(page.bottom)),
                    type="both"))

    return element("defaults",
                   element("scaling",
                           element("millimeters", rounded(height, 4)),
                           element("tenths", 40)),
                   layout)


def title_lines(titles, row):
    """Returns the texts of the titles in a row, and the types that they have,
    each once.

    row: one of the tuples at the top, such as LEFT_TITLES
    """
    lines = []
    types = []

    for field, kind in row:
        text = titles.get(field)

        if not text or (field == "lyricist" and text == titles.get("poet")):
            continue

        lines.append(text)

        if kind and kind not in types:
            types.append(kind)

    return lines, types


def credit_elements(titles, height, page):
    """Returns the <credit> elements: the titles with their places on the page.

    height, page: the result of stated_sizes
    """
    height = height or USUAL_HEIGHT
    page = page or USUAL_PAGE
    middle = (page.left + page.width - page.right) / 2
    line_height = TITLE_LINE * height / 40

    def credit(row, x, y, justify, valign="top"):
        """Returns the <credit> for a row of titles, or None without any.

        x, y: its place in millimeters, from the bottom left of the page
        """
        lines, types = title_lines(titles, row)
        return lines and element(
            "credit", [element("credit-type", kind) for kind in types],
            element("credit-words", "\n".join(lines),
                    default_x=rounded(40 * x / height, 2),
                    default_y=rounded(40 * y / height, 2),
                    justify=justify, valign=valign), page=1)

    title_y = page.height - page.top
    subtitle_y = title_y - line_height * len(title_lines(titles, TITLE)[0])
    side_y = (subtitle_y
              - line_height * len(title_lines(titles, SUBTITLES)[0]))
    return [credit(TITLE, middle, title_y, "center"),
            credit(SUBTITLES, middle, subtitle_y, "center"),
            credit(LEFT_TITLES, page.left, side_y, "left"),
            credit(RIGHT_TITLES, page.width - page.right, side_y, "right"),
            credit(COPYRIGHT, middle, page.bottom, "center", "bottom")]


# =========================================================================
# The list of parts
# =========================================================================

def are_listed(arranged):
    """Returns whether the instruments of a part are listed: a single one that
    has no name or sound of its own is the part itself.

    arranged: the ArrangedPart
    """
    return (arranged.instruments.are_several or arranged.part.ensemble
            or any(instrument.name or instrument.export_name
                   or instrument.sound
                   for instrument in arranged.instruments.written))


def score_instrument(part, instruments, instrument, own_id):
    """Returns the <score-instrument> for an Instrument.

    part: the Part
    instruments: the PartInstruments
    own_id: the ID of the instrument
    """
    name = instrument.export_name

    if name is None and (instruments.are_several or instrument.drum):
        name = instrument.name

    return element(
        "score-instrument",
        element("instrument-name", part.name if name is None else name),
        instrument.sound and element("instrument-sound", instrument.sound),
        part.ensemble and element("ensemble"), id=own_id)


def midi_instrument(instrument, own_id):
    """Returns the <midi-instrument> for an Instrument, or None.

    The program is that of General MIDI, and drums are on channel 10.
    MusicXML counts these numbers from 1.
    own_id: the ID of the instrument
    """
    key = instrument.key
    program = instrument.program

    if key is None and program is None and not instrument.drum:
        return None

    return element(
        "midi-instrument",
        instrument.drum and element("midi-channel", 10),
        program is not None and element("midi-program", program + 1),
        key is not None and element("midi-unpitched", key + 1), id=own_id)


def score_part(arranged, part_id):
    """Returns the <score-part> for an ArrangedPart.

    part_id: its ID
    """
    part = arranged.part
    instruments = []

    if are_listed(arranged):
        with_ids = [(instrument, instrument_id(part_id, number))
                    for number, instrument
                    in enumerate(arranged.instruments.written, 1)]
        instruments = [score_instrument(part, arranged.instruments,
                                        instrument, own_id)
                       for instrument, own_id in with_ids]
        instruments += [midi_instrument(instrument, own_id)
                        for instrument, own_id in with_ids]

    return element("score-part", element("part-name", part.name),
                   part.short_name and element("part-abbreviation",
                                               part.short_name),
                   instruments, id=part_id)


def group_start(group, number):
    """Returns the element for the start of a group of parts."""
    return element(
        "part-group", group.name and element("group-name", group.name),
        group.short_name and element("group-abbreviation", group.short_name),
        element("group-symbol", group.sign),
        element("group-barline", "yes" if group.bar_lines else "no"),
        type="start", number=number)


def part_list(arranged_parts, groups):
    """Returns the <part-list>.  A group that starts inside another ends
    before it."""
    result = []
    numbered = list(enumerate(groups, 1))

    for index, arranged in enumerate(arranged_parts):
        result += [group_start(group, number) for number, group in numbered
                   if group.first == index]
        result.append(score_part(arranged, part_id(index)))
        result += [element("part-group", type="stop", number=number)
                   for number, group in reversed(numbered)
                   if group.last == index]

    return element("part-list", result)


def part_id(index):
    """Returns the ID of a part.

    index: its place, from 0
    """
    return "P%d" % (index + 1)


# =========================================================================
# The score
# =========================================================================

def score_element(arranged, software, options, warn):
    """Returns the <score-partwise> for an ArrangedScore.

    software: the name and version of LilyPond
    options: the value of each option
    warn: called with the text of a warning
    """
    score = arranged.score
    divisions = find_divisions(arranged.parts)
    arpeggios = arpeggio_numbers(arranged.parts, warn)
    height, page = stated_sizes(score, options)
    parts = [PartWriter(part, part_id(index), are_listed(part), divisions,
                        arpeggios, options, warn).part_element()
             for index, part in enumerate(arranged.parts)]
    return element("score-partwise", title_elements(score.titles),
                   identification_element(score.titles, software, options),
                   defaults_element(height, page),
                   credit_elements(score.titles, height, page),
                   part_list(arranged.parts, score.groups), parts,
                   version="4.0")
