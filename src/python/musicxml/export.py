"""Takes the scores of a report through the stages, and writes their files.

report.scm reads what this prints: lines that start with "warning ", and with
"count " when a score has used the next number for its file.
"""

import os
from dataclasses import replace

from .arranging import arrange
from .facts import load
from .model import Now, items_of, items_without, make_item
from .options import read_options
from .reading import read_score
from .warnings import Warnings
from .writing import document_text, score_element


def print_warning(text):
    """Gives a warning to LilyPond."""
    print("warning " + text)


def chosen_breaks(items, kind, option, times, is_arranged):
    """Returns the breaks of a kind that an option wants.

    items: those of the score, which have the breaks that it sets
    option: the value of the option
    times: where LilyPond has breaks
    is_arranged: whether LilyPond has arranged the pages; otherwise it has
        chosen no breaks
    """
    if option == "none":
        return []

    if option == "written" or not is_arranged:
        return items_of(items, kind)

    return [make_item(kind, Now(time, 0)) for time in times]


def score_text(report, warnings):
    """Returns the text of the file for a score, or "" when it has no file.

    report: a ScoreReport
    """
    if report.head["text"]:
        # The command for a rhythm in a text also makes a score, but that is
        # only a sign.
        if report.head["type"] != "StandaloneRhythmScore":
            warnings.warn("a score inside a text is not exported")

        return ""

    options = read_options(report.head["options"], warnings.warn)
    score = read_score(report, options, warnings)

    if not score.parts:
        warnings.warn("a score without staves is not exported")
        return ""

    items = items_without(score.items, "line-break", "page-break")
    is_arranged = bool(report.systems)
    items += chosen_breaks(score.items, "line-break",
                           options["musicxmlLineBreaks"], report.systems,
                           is_arranged)
    items += chosen_breaks(score.items, "page-break",
                           options["musicxmlPageBreaks"], report.pages,
                           is_arranged)
    arranged = arrange(replace(score, items=items), warnings.warn)
    return document_text(score_element(
        arranged, "LilyPond " + report.head["version"], options,
        warnings.warn))


def write_file(name, text, warn):
    """Writes a file with a name and a text.

    The text is complete, so an error before leaves no part of a file.
    """
    try:
        with open(name, "w", encoding="utf-8", newline="\n") as file:
            file.write(text)
    except OSError as error:
        warn("%s was not written: %s"
             % (os.path.basename(name), error.strerror))


def main(arguments):
    """Exports all scores of a report.

    arguments: the file with the report; the name for the results, without
        an extension; and how many files with that name there are already
    Returns 0, for the system.
    """
    path, name, count = arguments
    count = int(count)

    for report in load(path):
        warnings = Warnings(print_warning)
        text = warnings.attempt("a score is not exported", score_text, report,
                                warnings)

        # A score without a file uses no number, but one that fails does.
        if text == "":
            continue

        count += 1
        print("count %d" % count)

        if text is not None:
            number = "" if count == 1 else "-%d" % count
            write_file("%s%s.musicxml" % (name, number), text, warnings.warn)

    return 0
