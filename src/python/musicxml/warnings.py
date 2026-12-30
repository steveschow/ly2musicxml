"""Collects the warnings of the exporter."""

import os
import sys
import traceback


def error_text(error):
    """Returns the text for an error that has been caught.

    To find the place of an error in this code, set the environment variable
    MUSICXML_DEBUG: then Python prints where it has happened.
    """
    if os.environ.get("MUSICXML_DEBUG"):
        traceback.print_exception(type(error), error, error.__traceback__,
                                  file=sys.stderr)

    return "%s: %s" % (type(error).__name__, error)


def place_text(bar, part):
    """Returns a place in the score for a warning, such as ' at bar 2 of
    "Violin I"'.

    bar: its number, or None
    part: the name of the part as it must stand there, or None
    """
    text = "" if bar is None else " at bar %s" % bar
    return text if part is None else "%s of %s" % (text, part)


class Warnings:
    """Gives each warning once.

    A Warnings object is made for each score.  The stages get it and call warn;
    LilyPond prints what it writes.
    """

    def __init__(self, write):
        """write: a function that gets the text of each warning."""
        self._write = write
        self._given = set()

    def warn(self, text):
        """Gives a warning, unless the score had the same one before.

        text: what is wrong, without "warning" before it
        """
        if text not in self._given:
            self._given.add(text)
            self._write(" ".join(text.split("\n")))

    def warn_of_error(self, failure, text, place=""):
        """Gives the warning for an error in the exporter.

        failure: what is left out, as the start of the warning
        text: what has gone wrong
        place: where in the score, as place_text returns it
        """
        self.warn("%s, because of an error in the exporter%s: %s"
                  % (failure, place, text))

    def attempt(self, failure, process, *arguments):
        """Calls a function, so that an error in it leaves out only its result.

        An error can have an attribute place, for warn_of_error.
        failure: the start of the warning for an error
        process, arguments: the function and what it gets
        Returns the result of the function, or None after an error.
        """
        try:
            return process(*arguments)
        except Exception as error:
            self.warn_of_error(failure, error_text(error),
                               getattr(error, "place", ""))
            return None
