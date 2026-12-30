"""The options of the exporter, with the values that they can have.  Their
defaults are in report.scm, because a score sets them in LilyPond."""

KINDS = ("none", "written", "all")
FLAGS = (True, False)

ALLOWED = {
    "musicxmlBeams": KINDS,
    "musicxmlStems": KINDS,
    "musicxmlLineBreaks": KINDS,
    "musicxmlPageBreaks": KINDS,
    "musicxmlPageSize": FLAGS,
    "musicxmlStaffSize": FLAGS,
}


def read_options(values, warn):
    """Returns the value of each option that holds for a score.

    values: for each option the value that the score has set, and the default
    warn: called with a text for a value that an option cannot have
    """
    result = {}

    for name, (value, default) in values.items():
        # 1 and 0 are equal to True and False in Python, but no flags here.
        if not any(value == allowed and type(value) is type(allowed)
                   for allowed in ALLOWED[name]):
            # As LilyPond writes it.
            written = {True: "#t", False: "#f"}.get(value, value)
            warn("%s has no value %s; its default is used" % (name, written))
            value = default

        result[name] = value

    return result
