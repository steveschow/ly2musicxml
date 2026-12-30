"""Reads the titles of a score."""

from ..facts import Markup
from .text import plain_text


def read_titles(state, headers):
    """Returns the text of each field of \\header that is set.

    headers: the values of each \\header block that holds for the score, first
        its own, then those of the books around it.  The first block that has
        a field at all decides.
    """
    result = {}

    for header in reversed(headers):
        result.update(header)

    texts = {field: state.attempt("a title is not exported",
                                           plain_text, state, value)
             for field, value in result.items()
             if isinstance(value, (str, Markup))}
    return {field: text for field, text in texts.items() if text}
