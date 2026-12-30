"""Follows the tuplets, and the tremolos between two notes, from their events
to their items.
"""

from ..facts import Procedure
from ..model import Now, Ratio, make_item
from .state import START, TupletSource, object_color, object_side

# =========================================================================
# Tuplets of a note
# =========================================================================

def open_tuplets(voice, now):
    """Returns the tuplets of a voice that have not ended at a Now."""
    return [tuplet for tuplet in voice.tuplets if now < tuplet.end]


def tuplet_ratio(tuplets):
    """Returns the product of some tuplets, not reduced."""
    actual = normal = 1

    for tuplet in tuplets:
        actual *= tuplet.ratio.actual
        normal *= tuplet.ratio.normal

    return Ratio(actual, normal)


def tuplets_around(state, voice, now, scale):
    """Returns the tuplets to which a note belongs.

    When those of its voice do not make up its scale, they can be in another
    voice of the staff.  A grace note need not be in the tuplet around it.
    scale: the factor by which LilyPond has multiplied its duration
    """
    def fits(tuplets):
        """Returns whether some tuplets make up the scale."""
        ratio = tuplet_ratio(tuplets)
        return scale * ratio.actual == ratio.normal

    own = open_tuplets(voice, now)

    if fits(own):
        return own

    if own:
        return [] if now.grace != 0 and scale == 1 else own

    staff = state.staff_at(voice, now)

    for other in state.voices:
        tuplets = open_tuplets(other, now)

        if tuplets and fits(tuplets) and state.staff_at(other, now) is staff:
            return tuplets

    return own


def note_tuplet_ends(voice, chord):
    """Makes a chord the last one of the open tuplets, and the first one of
    those that have none.

    Grace notes count only when a tuplet has no others.
    """
    for tuplet in voice.tuplets:
        first = tuplet.first

        if first is None or (first.is_grace and not chord.is_grace):
            tuplet.first = chord

        if first is None or first.is_grace or not chord.is_grace:
            tuplet.last = chord


# =========================================================================
# Events
# =========================================================================

def add_tuplet(state, voice, tuplet):
    """Opens a tuplet in a voice, inside the open ones."""
    state.tuplets.append(tuplet)
    voice.tuplets.append(tuplet)


def read_tuplet(state, voice, event):
    """Opens or ends a tuplet.

    Its length says where it ends.  One that ends at a grace note, or that has
    only grace notes, ends before that time.
    """
    if event.get("span-direction") == START:
        tuplet = TupletSource(
            state.new_span(),
            Ratio(event.number("denominator", 1),
                  event.number("numerator", 1)),
            Now(event.now.time + event.length, 0))
        state.tuplet_of[event] = tuplet
        add_tuplet(state, voice, tuplet)
        return

    tuplets = open_tuplets(voice, event.now)

    if tuplets and (event.now.grace != 0
                    or (tuplets[-1].last and tuplets[-1].last.is_grace)):
        tuplets[-1].end = event.now


def read_tremolo(state, voice, event):
    """Opens or ends a tremolo between two notes.

    It counts as a tuplet of 2 notes in the time of 1, which is open until the
    event for its end.
    """
    if event.get("span-direction") == START:
        add_tuplet(state, voice, TupletSource(
            state.new_span(), Ratio(2, 1), Now(float("inf"), 0),
            tremolo=event.get("tremolo-type")))
        return

    for tuplet in reversed(voice.tuplets):
        if tuplet.tremolo is not None:
            tuplet.end = event.now
            break


# =========================================================================
# Objects and items
# =========================================================================

def read_tuplet_part(state, item):
    """Keeps what the score says about the bracket or number of a tuplet."""
    tuplet = state.tuplet_of.get(item.event)

    if tuplet is None:
        return

    if item.name == "TupletNumber":
        text = item.settings.get("text")

        if not item.printed:
            tuplet.properties["number"] = "none"
        elif text == Procedure("tuplet-number::calc-fraction-text"):
            tuplet.properties["number"] = "both"

        return

    visible = item.settings.get("bracket-visibility")
    tuplet.properties["color"] = object_color(item)
    tuplet.properties["side"] = object_side(item)

    if not item.printed:
        tuplet.properties["bracket"] = "no"
    elif isinstance(visible, bool):
        tuplet.properties["bracket"] = "yes" if visible else "no"


def add_tuplets(state):
    """Adds both ends of each tuplet to its first and last chord."""
    for tuplet in state.tuplets:
        # One without notes, or with an impossible ratio.
        if tuplet.first is None:
            continue

        kind = "tuplet" if tuplet.tremolo is None else "note-tremolo"
        shared = {"span": tuplet.span, "tremolo": tuplet.tremolo}
        tuplet.first.items.append(make_item(
            kind, type="start", actual=tuplet.ratio.actual,
            normal=tuplet.ratio.normal, **shared, **tuplet.properties))
        tuplet.last.items.append(make_item(kind, type="stop", **shared))
