"""Makes XML elements, and writes them as text."""

from fractions import Fraction

DECLARATION = """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE score-partwise PUBLIC "-//Recordare//DTD MusicXML 4.0 Partwise//EN" \
"http://www.musicxml.org/dtds/partwise.dtd">
"""

ESCAPES = {"&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;"}


class Element:
    """An XML element.  Its content is either other elements or one value: a
    string or a number."""

    def __init__(self, name, attributes, content):
        """name: with hyphens, as in the file
        attributes: a dictionary without empty values
        content: a list
        """
        self.name = name
        self.attributes = attributes
        self.content = content


def flat(content):
    """Returns the things in some content as one list.

    Lists in it stand for what is in them.  None, False and empty texts are
    left out, so that a call of element can have parts that are not always
    there.
    """
    result = []

    for part in content:
        if isinstance(part, (list, tuple)):
            result += flat(part)
        elif part is not None and part is not False and part != "":
            result.append(part)

    return result


def element(name, /, *content, **attributes):
    """Returns an Element.

    name: that of the element
    content: elements, lists of elements, or a value
    attributes: a name in which _ stands for a hyphen, and its value.  None
        and False leave it out, and True is written as yes.
    """
    present = {}

    for attribute, value in attributes.items():
        if value is not None and value is not False:
            present[attribute.replace("_", "-")] = ("yes" if value is True
                                                    else value)

    return Element(name, present, flat(content))


def is_allowed(character):
    """Returns whether XML allows a character."""
    code = ord(character)
    return code in (9, 10, 13) or (
        code >= 32 and not 0xD800 <= code <= 0xDFFF
        and code not in (0xFFFE, 0xFFFF))


def value_text(value):
    """Returns a value as it stands in a file.  Numbers that are not whole
    get a decimal point."""
    if isinstance(value, Fraction):
        value = int(value) if value.denominator == 1 else float(value)

    return "".join(ESCAPES.get(character, character)
                   for character in str(value) if is_allowed(character))


def add_lines(item, indent, lines):
    """Adds the lines for an element.

    item: the Element
    indent: the spaces before it
    lines: a list, which gets them
    """
    start = indent + "<" + item.name

    for name, value in item.attributes.items():
        start += ' %s="%s"' % (name, value_text(value))

    if not item.content:
        lines.append(start + "/>")
    elif isinstance(item.content[0], Element):
        lines.append(start + ">")

        for child in item.content:
            add_lines(child, indent + "  ", lines)

        lines.append(indent + "</" + item.name + ">")
    else:
        text = "".join(map(value_text, item.content))
        lines.append("%s>%s</%s>" % (start, text, item.name))


def document_text(root):
    """Returns the text of a file with an element."""
    lines = []
    add_lines(root, "", lines)
    return DECLARATION + "\n".join(lines) + "\n"
