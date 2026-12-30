"""The writing stage: makes the MusicXML elements, and their text.

score.py makes the whole file and calls the others:

    parts       parts and their measures, and moves between times
    attributes  <attributes>: divisions, keys, clefs and so on
    notes       <note>
    notations   <notations>: marks, slurs and all else on a note
    spans       the numbers of lines that are open at the same time
    directions  <direction>: texts, dynamics, hairpins and pedals
    harmony     <harmony> and <figured-bass>
    bars        <barline>
    pitches     names of pitches, alterations and note values
    xml         elements, and their text
"""

from .score import score_element
from .xml import document_text

__all__ = ["document_text", "score_element"]
