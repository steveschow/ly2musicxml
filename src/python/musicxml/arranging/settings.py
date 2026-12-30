"""Puts the settings of the staves of a part in place: clefs, keys, meters,
transpositions and lines."""

from dataclasses import replace

from ..model import BEFORE_GRACE
from .places import SETTING_RANK, START, staff_layer

# Settings that are written once when all staves agree.
SHARED_KINDS = ("key", "meter", "transposition")
OWN_KINDS = ("clef", "form")


def is_assumed(setting):
    """Returns whether a program that reads the file assumes a setting when
    the file has none."""
    if setting.kind == "transposition":
        return setting.value == (0, 0)

    return (setting.kind == "form" and setting.value.lines == 5
            and not setting.value.tuning and not setting.hidden)


def content_of(setting):
    """Returns what must be the same for two staves to share a setting."""
    return setting and (setting.value, setting.hidden, setting.color)


def part_settings(staves, kind):
    """Returns the settings of a kind, as pairs of a Setting and the number of
    its staff.  It is None for one that holds for all staves.

    When one staff of several changes a setting, and all agree after that, it
    is written for all.
    """
    changes = [{setting.now: setting for setting in staff.settings
                if setting.kind == kind} for staff in staves]
    current = [None] * len(staves)
    result = []

    for now in sorted(set().union(*changes)):
        before = current
        current = [change.get(now, last)
                   for change, last in zip(changes, before)]
        first = current[0]

        if kind in SHARED_KINDS and all(
                content_of(setting) == content_of(first)
                for setting in current):
            result.append((replace(first, now=now), None))
            continue

        for number, (setting, last) in enumerate(zip(current, before), 1):
            if setting is not None and setting is not last:
                result.append((setting, number))

    return result


def place_settings(places, staves):
    """Puts the settings of all staves in place.

    They stand at the start of a measure, or before everything of their staff
    at their time but the ends of lines.  A clef can also stand among grace
    notes, which must be in place already.  At the end of the score a setting
    counts only for grace notes there.
    """
    for kind in SHARED_KINDS + OWN_KINDS:
        for setting, number in part_settings(staves, kind):
            now = setting.now
            is_useless = (now.time >= places.measures.end
                          and not places.has_grace_notes(number or 1,
                                                         now.time))

            if is_useless or (now.time == 0 and is_assumed(setting)):
                continue

            if now.grace > BEFORE_GRACE:
                layer = places.grace_layer(number or 1, now.time)
            elif places.measures.starts_at(now.time):
                layer = START
            else:
                layer = staff_layer(number or 1)

            places.put(layer, now.time, setting, staff=number,
                       grace=now.grace, rank=SETTING_RANK)
