"""Finds out what the jumps of a score mean for playing.

A jump is a text or a sign: "D.S. al Coda", a segno, "Fine".  MusicXML has
what it means in the attributes of <sound>, in which each segno and coda has a
name that the jumps to it repeat.
"""

import re
from collections import namedtuple
from dataclasses import dataclass
from typing import Any, Optional

from ..model import Item, Piece, items_of
from .bars import bar_lines

# What an item means for playing: the attributes of its <sound>, and where
# that is.  Place is here, before (at the end of the measure before) or the
# time at which a <sound> of its own takes effect.
Sound = namedtuple("Sound", "attributes place")


@dataclass(eq=False)
class Sign:
    """A segno, coda, jump, "Fine" or "To Coda".

    meaning is a key of MEANINGS, or coda-sign for a coda sign without words.
    effect is the time at which it holds.  leaving is that at which one typed
    on a note holds when it leads somewhere, or None for any other.
    """
    item: Item
    meaning: str
    text: str
    effect: Any
    leaving: Optional[Any]


# =========================================================================
# Words
# =========================================================================

# What comes after a word: anything but a letter, of any alphabet.
NO_LETTER = r"(?:[\W\d_]|$)"

# What can follow a word that stands alone: signs, and words in parentheses.
NO_WORDS = r"(?:(?!\()[\W\d_]|\([^()]*\))"

# How the text for each meaning starts.
MEANINGS = {name: re.compile(r"[ (]*" + pattern, re.IGNORECASE)
            for name, pattern in (
    ("dacapo", r"(d *\. *c *\.|(d *\.? *c|da *capo)" + NO_LETTER + ")"),
    ("dalsegno", r"(d *\. *s *\.|(d *\.? *s+|dal *segno)" + NO_LETTER + ")"),
    ("fine", "fine" + NO_WORDS + "*$"),
    ("tocoda", r"(last *time *)?to *coda" + NO_LETTER),
    ("coda", "coda(" + NO_WORDS + "|segno|coda)*$"),
    ("segno", "segno(" + NO_WORDS + "|segno|coda)*$"))}

# Those that lead somewhere.
LEADING = ("dacapo", "dalsegno", "fine", "tocoda")

# A character that is in no pattern, for what is neither a word nor a sign.
OTHER = "\x01"


def item_text(item):
    """Returns the text of an item, with the names of its signs."""
    result = ""

    for piece in item["text"]:
        if piece.kind == "words":
            # LilyPond writes thin spaces around the number of a sign.
            result += re.sub(r"\s", " ", piece.value)
        elif piece.kind == "symbol" and piece.value == "segno":
            result += " segno "
        elif piece.kind == "symbol" and piece.value in ("coda", "codaSquare"):
            result += " coda "
        else:
            result += OTHER

    return result


def text_number(text):
    """Returns the first number in a text as a string, or None."""
    found = re.search("[0-9]+", text)
    return found.group() if found else None


def sign_count(text):
    """Returns how many signs a text names.

    "D.S.S." names two, and a sign with a number as many as that.
    """
    letters = re.match(r"[ (]*[Dd] *\.?(( *[Ss] *\.)+)", text)
    number = re.search("segno +([0-9]+)", text)
    count = letters.group(1).upper().count("S") if letters else 1
    named = int(number.group(1)) if number else text.lower().count("segno")
    return max(1, count, named)


def plain_jump(item):
    """Returns an item with the words that LilyPond makes for a jump in their
    usual form.

    "e poi la" and the place after it are left out, unless nothing else names
    a place.
    """
    pieces = item["text"]
    words = ""

    for piece in pieces:
        if piece.kind == "words":
            words += piece.value
        else:
            words += " " if piece.value == "segno" else " Coda "

    before, then, _ = re.sub("[ \n]+", " ", words).partition(" e poi la ")

    if then and " al " not in before:
        before += " al Coda"

    return item.but(text=[Piece("words", before.strip(), pieces[0].styles)])


# =========================================================================
# Signs
# =========================================================================

class SignFinder:
    """Finds the signs of a score, with the times at which they hold."""

    def __init__(self, score):
        """score: the Score"""
        self.score = score
        self.staves = [staff for part in score.parts for staff in part.staves]
        self.bars = bar_lines(self.staves)

    def leaving_time(self, item, meaning, voice):
        """Returns when something typed on a note takes effect: at the end of
        the note or of the measure, or at a bar line in it that ends or starts
        a section.

        voice: that of the note, or None
        """
        time = item.time

        if voice is not None and meaning == "fine":
            for chord in reversed(voice.chords):
                if chord.time == time:
                    return chord.end

        measures = self.score.measures
        end = next((measure.end for measure in measures if time < measure.end),
                   measures[-1].end)
        ordinary = ("", "|", "!", ";", "'", ",")
        return next((bar.time for bar in self.bars
                     if time < bar.time < end
                     and bar["glyph"] not in ordinary), end)

    def read_item(self, item, voice, is_typed):
        """Returns the Sign for a text, or None.

        voice: that of the note on which it is typed, or None
        is_typed: whether it is typed on a note, and does not belong to the
            score
        """
        text = item_text(item)
        meaning = next((name for name, pattern in MEANINGS.items()
                        if pattern.match(text)), None)

        if meaning is None:
            return None

        leaving = (self.leaving_time(item, meaning, voice) if is_typed
                   else None)
        effect = item.time

        if leaving is not None and meaning in LEADING:
            effect = leaving

        if meaning == "coda" and all(piece.kind == "symbol"
                                     for piece in item["text"]):
            meaning = "coda-sign"

        return Sign(item, meaning, text, effect, leaving)

    def find(self):
        """Returns the signs in the order in which they hold."""
        groups = [(self.score.items, None, False)]
        groups += [(staff.items, None, True) for staff in self.staves]
        groups += [(voice.items, voice, True) for staff in self.staves
                   for voice in staff.voices]
        signs = [self.read_item(item, voice, is_typed)
                 for items, voice, is_typed in groups
                 for item in items_of(items, "words", "rehearsal")]
        signs = [sign for sign in signs if sign is not None]
        signs += [Sign(bar, "segno", "segno", bar.time, None)
                  for bar in self.bars if "S" in bar["glyph"]]
        return sorted(signs, key=lambda sign: sign.effect)


# =========================================================================
# Jumps
# =========================================================================

def name_places(signs, name):
    """Returns a name for each of some signs: segno, segno2 and so on.  Those
    at one time have the same.

    name: segno or coda
    """
    times = list(dict.fromkeys(sign.effect for sign in signs))
    names = {time: name if index == 0 else "%s%d" % (name, index + 1)
             for index, time in enumerate(times)}
    return {sign: names[sign.effect] for sign in signs}


class Jumps:
    """What the signs of a score mean for playing.

    sounds has the Sound of each item, and segnos the name of the segno at a
    bar line by its time.
    """

    def __init__(self, score):
        """score: the Score"""
        self.signs = SignFinder(score).find()
        self.jumps = self._having("dacapo", "dalsegno")
        self.coda_times = [sign.effect
                           for sign in self._having("coda", "coda-sign")]
        self.to_coda = self._jumps_to_coda()
        self.segno_names = name_places(self._having("segno"), "segno")
        self.coda_names = name_places(
            [sign for sign in self._having("coda", "coda-sign")
             if not self._leaves(sign)], "coda")
        self.sounds = {}
        self.segnos = {}

        for sign in self.signs:
            self._add_sound(sign)

    def _having(self, *meanings):
        """Returns the signs with some meanings."""
        return [sign for sign in self.signs if sign.meaning in meanings]

    def _jumps_to_coda(self):
        """Returns the times of the jumps that lead to a coda.

        They are those that name one.  When none does, they are the jumps with
        a coda sign before and after them that do not name "Fine".
        """
        naming = [jump.effect for jump in self.jumps
                  if "coda" in jump.text.lower()]
        times = [sign.effect for sign in self._having("coda-sign")]
        between = [jump.effect for jump in self.jumps
                   if "fine" not in jump.text.lower()
                   and any(time < jump.effect for time in times)
                   and any(time >= jump.effect for time in times)]
        return naming or between

    def _leaves(self, sign):
        """Returns whether at a coda sign one goes to the coda, and does not
        arrive: there is a jump to a coda after it, before the next one."""
        time = sign.effect

        if sign.meaning != "coda-sign" or time in self.to_coda:
            return False

        following = next((other for other in self.coda_times if other > time),
                         None)
        return any(jump > time and (following is None or jump <= following)
                   for jump in self.to_coda)

    def _segno_for(self, jump):
        """Returns the name of the segno to which a jump leads: the last one
        before it that has the same number of signs, or else the last one."""
        before = [sign for sign in self.segno_names
                  if sign.effect < jump.effect][::-1]
        count = sign_count(jump.text)
        same = [sign for sign in before if sign_count(sign.text) == count]
        found = (same or before)[:1]
        return self.segno_names[found[0]] if found else "segno"

    def _coda_for(self, sign):
        """Returns the name of the coda to which a sign leads: the one with
        the same number, or else the first one after the jump."""
        number = text_number(sign.text)
        jump = next((time for time in self.to_coda if time >= sign.effect),
                    sign.effect)

        for coda, name in self.coda_names.items():
            if number and text_number(coda.text) == number:
                return name

        return next((name for coda, name in self.coda_names.items()
                     if coda.effect >= jump), "coda")

    def _attributes(self, sign):
        """Returns the attributes of the <sound> of a sign, or None."""
        if sign.meaning in ("dacapo", "fine"):
            return {sign.meaning: "yes"}

        if sign.meaning == "dalsegno":
            return {"dalsegno": self._segno_for(sign)}

        if sign.meaning == "tocoda":
            return {"tocoda": self._coda_for(sign)}

        # A place counts only when there is a jump at all.
        if not self.jumps:
            return None

        if sign in self.segno_names:
            return {"segno": self.segno_names[sign]}

        if sign in self.coda_names:
            return {"coda": self.coda_names[sign]}

        return {"tocoda": self._coda_for(sign)}

    def _add_sound(self, sign):
        """Keeps what a sign means."""
        attributes = self._attributes(sign)

        if attributes is None:
            return

        if sign.item.kind == "bar-line":
            self.segnos[sign.item.time] = attributes["segno"]
            return

        place = "here"

        if sign.meaning in LEADING or self._leaves(sign):
            place = "before" if sign.leaving is None else sign.leaving

        self.sounds[sign.item] = Sound(attributes, place)
