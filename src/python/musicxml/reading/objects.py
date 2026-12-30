"""The table from the objects that LilyPond prints to items.

ROWS has a row for each kind of object: to what its items belong, what an
object that is not printed means, and the function that reads it.  These
functions are in the modules whose names end in _objects.  Some objects need
more than one line of the table; their function adds the items itself.
"""

from collections import namedtuple

from ..model import Chord, Now, make_item
from .events import UNREAD_EVENTS, warn_of_event
from .helpers import Line
from .line_objects import (add_arpeggio, add_bend, add_glissando, add_slur,
                           add_tie, add_trill, half_tie_reader,
                           read_dynamic_line, read_hairpin, read_text_line)
from .mark_objects import (add_breath, add_caesura_script, read_bend_after,
                           read_dynamic, read_fingering, read_script,
                           read_stem_tremolo, read_string_number, read_text,
                           text_reader)
from .note_objects import (add_beam, add_flag, add_missing_stems,
                           add_parentheses, add_stem, read_accidental,
                           read_accidental_mark, read_bar_rest, read_notehead,
                           read_rest, read_tab_notehead)
from .score_objects import (add_connection, add_sign, mark_reader,
                            read_bar_line, read_ending_text, read_jump,
                            read_tempo_mark, read_words)
from .state import object_color
from .tuplets import read_tuplet_part

# =========================================================================
# The table
# =========================================================================

# Owner says to what the items belong.  With note, chord, voice, staff and
# score the reader returns a list of items, which with the last three get the
# time of the object; own-staff is staff, but only for an object that is not in
# a voice or a line without a staff.  With line the reader returns a Line in a
# voice.  With self it adds everything itself.
#
# Unprinted says what happens when LilyPond does not print the object: it is
# left out (drop), makes its owner hidden (mark), or is read all the same
# (keep).
Row = namedtuple("Row", "owner unprinted read")

ROWS = {
    "NoteHead": Row("note", "mark", read_notehead),
    "TabNoteHead": Row("note", "mark", read_tab_notehead),
    "Rest": Row("chord", "mark", read_rest),
    "MultiMeasureRest": Row("chord", "mark", read_bar_rest),
    "Accidental": Row("note", "drop", read_accidental),
    "AccidentalCautionary": Row("note", "drop", read_accidental),
    "AccidentalSuggestion": Row("note", "drop", read_accidental_mark),
    "Parentheses": Row("self", "drop", add_parentheses),
    "Flag": Row("self", "drop", add_flag),
    "Stem": Row("self", "keep", add_stem),
    "Beam": Row("self", "drop", add_beam),
    "Script": Row("chord", "drop", read_script),
    "MultiMeasureRestScript": Row("chord", "drop", read_script),
    "Fingering": Row("note", "drop", read_fingering),
    "StrokeFinger": Row("note", "drop", text_reader("pluck")),
    "StringNumber": Row("note", "drop", read_string_number),
    "BreathingSign": Row("self", "drop", add_breath),
    "CaesuraScript": Row("self", "drop", add_caesura_script),
    "StemTremolo": Row("chord", "drop", read_stem_tremolo),
    "BendAfter": Row("chord", "drop", read_bend_after),
    "Tie": Row("self", "keep", add_tie),
    "LaissezVibrerTie": Row("self", "drop", half_tie_reader("let-ring")),
    "RepeatTie": Row("self", "drop", half_tie_reader("repeat-tie")),
    "Slur": Row("self", "drop", add_slur),
    "PhrasingSlur": Row("self", "drop", add_slur),
    "Glissando": Row("self", "drop", add_glissando),
    "BendSpanner": Row("self", "drop", add_bend),
    "Arpeggio": Row("self", "keep", add_arpeggio),
    "ChordBracket": Row("self", "drop", add_arpeggio),
    "ChordSlur": Row("self", "drop", add_arpeggio),
    "DynamicText": Row("voice", "drop", read_dynamic),
    "Hairpin": Row("line", "drop", read_hairpin),
    "DynamicTextSpanner": Row("line", "drop", read_dynamic_line),
    "TextSpanner": Row("line", "drop", read_text_line),
    "TextScript": Row("voice", "drop", read_text),
    "MultiMeasureRestText": Row("voice", "drop", read_text),
    "CombineTextScript": Row("voice", "drop", read_text),
    "InstrumentSwitch": Row("staff", "drop", read_text),
    "UnaCordaPedal": Row("staff", "drop", read_text),
    "TrillSpanner": Row("self", "drop", add_trill),
    "TupletBracket": Row("self", "keep", read_tuplet_part),
    "TupletNumber": Row("self", "keep", read_tuplet_part),
    "BarLine": Row("own-staff", "keep", read_bar_line),
    "VoltaBracket": Row("score", "drop", read_ending_text),
    "MetronomeMark": Row("score", "drop", read_tempo_mark),
    "RehearsalMark": Row("score", "drop", mark_reader("rehearsal")),
    "TextMark": Row("score", "drop", read_words),
    "SectionLabel": Row("score", "drop", read_words),
    "SegnoMark": Row("score", "drop", read_words),
    "CodaMark": Row("score", "drop", read_words),
    "JumpScript": Row("score", "drop", read_jump),
    "SystemStartBar": Row("self", "keep", add_sign),
    "SystemStartBrace": Row("self", "keep", add_sign),
    "SystemStartBracket": Row("self", "keep", add_sign),
    "SystemStartSquare": Row("self", "keep", add_sign),
    "SpanBar": Row("self", "drop", add_connection),
}

# Objects that are read together with something else.
READ_ELSEWHERE = (
    "TrillPitchAccidental StaffSymbol LyricText StanzaNumber ChordName "
    "FretBoard BassFigure ClusterSpannerBeacon OttavaBracket").split()

# Objects that only arrange others, that are read with an event or a property
# of a context, or for which there is a warning about their context.
SILENT = (
    "AccidentalPlacement Ambitus AmbitusAccidental AmbitusLine BarNumber "
    "BassFigureAlignment BassFigureAlignmentPositioning BassFigureBracket "
    "BassFigureContinuation BassFigureLine BreakAlignGroup BreakAlignment "
    "CenteredBarNumber CenteredBarNumberLineSpanner ChordSquare Clef "
    "ClefModifier ClusterSpanner ControlPoint ControlPolygon CueClef "
    "CueEndClef DotColumn Dots DoublePercentRepeat DoubleRepeatSlash "
    "DynamicLineSpanner FingerGlideSpanner FingeringColumn GraceSpacing "
    "GridChordName GridPoint InstrumentName KeyCancellation KeySignature "
    "LaissezVibrerTieColumn LedgerLineSpanner LeftEdge LyricExtender "
    "LyricHyphen LyricSpace MelodyItem MultiMeasureRestNumber "
    "NonMusicalPaperColumn NoteCollision NoteColumn NoteName NoteSpacing "
    "PaperColumn PercentRepeat PianoPedalBracket RepeatSlash RepeatTieColumn "
    "RestCollision ScriptColumn ScriptRow SostenutoPedal "
    "SostenutoPedalLineSpanner SpacingSpanner SpanBarStub StaffGrouper "
    "StaffSpacing StemStub SustainPedal SustainPedalLineSpanner System "
    "TieColumn TimeSignature TrillPitchGroup TrillPitchHead "
    "TrillPitchParentheses UnaCordaPedalLineSpanner VerticalAlignment "
    "VerticalAxisGroup VoltaBracketSpanner").split()

KNOWN = {*ROWS, *READ_ELSEWHERE, *SILENT}


def warn_unread(state):
    """Warns of printed objects that are not exported, or of their event when
    that is not exported either."""
    for item in state.report.objects:
        if item.name in KNOWN or not item.printed:
            continue

        if item.event and item.event.classes[0] in UNREAD_EVENTS:
            warn_of_event(state, item.event)
        else:
            state.warn("%s is not exported" % item.name)


# =========================================================================
# Reading
# =========================================================================

def find_owner(state, kind, place):
    """Returns what the items of an object belong to, or None.

    kind: the owner in its row
    """
    if kind == "note":
        return place.note or state.chord_at(place)

    if kind == "chord":
        return state.chord_at(place)

    if kind in ("voice", "line"):
        return place.voice.voice if place.voice else None

    if kind == "own-staff" and place.voice is not None:
        return None

    source = state.staff_of_place(place)
    return source.staff if source else None


def read_score_object(state, item, row):
    """Adds the items of an object that belongs to the score."""
    for new in row.read(state, item):
        new = new.but(color=object_color(item), object=item)
        new.now = Now(state.places[item].now.time, 0)
        state.add_score_item(new)


def read_object(state, item, row):
    """Adds the items of an object to their owner.

    row: that of the object in ROWS
    """
    place = state.places[item]

    if not item.printed and row.unprinted == "drop":
        return

    if row.owner == "self":
        row.read(state, item)
        return

    if place is None:
        return

    if row.owner == "score":
        read_score_object(state, item, row)
        return

    owner = find_owner(state, row.owner, place)

    if owner is None:
        if item.printed and row.owner != "own-staff":
            state.warn("a mark where no note or rest starts is not exported")

        return

    if not item.printed and row.unprinted == "mark":
        owner.items.append(make_item("hidden"))

    # The side of a line without a staff holds for all its items.
    more = {"color": object_color(item)}

    if place.voice is not None and place.voice.side is not None:
        more["side"] = place.voice.side

    result = row.read(state, item)

    if isinstance(result, Line):
        if item.end is None:
            state.warn("a %s without both ends is not exported" % item.name)
        else:
            state.add_span(result.kind, owner, owner,
                           {"color": more["color"]},
                           {**result.start, **more, "object": item},
                           result.stop,
                           start_now=place.now, stop_now=item.end)

        return

    is_timed = row.owner not in ("note", "chord")

    # Beside a rest of several measures an item has a time of its own.
    if (isinstance(owner, Chord) and place.chord is None
            and place.now.time > owner.time):
        more["at"] = place.now.time

    if is_timed:
        more["object"] = item

    for new in result:
        new = new.but(**more)
        new.now = place.now if is_timed else None
        owner.items.append(new)


def read_objects(state):
    """Reads all objects.  An error in one leaves out only that one.

    Stems come first, because beams need their places.
    """
    def read_all(items):
        """Reads some objects."""
        for item in items:
            if item.name in ROWS and item.live:
                state.attempt(
                    "a %s is not exported" % item.name, read_object, state,
                    item, ROWS[item.name], now=item.now, context=item.context)

    read_all(state.named["Stem"])
    state.attempt("a missing stem is not exported", add_missing_stems, state)
    read_all(item for item in state.report.objects if item.name != "Stem")
