"""The reading stage: builds the model of a score from its report.

build.py replays the history of the score and calls the others:

    state      what is known, and where things belong
    structure  parts, groups and the order of the lines
    measures   measures
    settings   clefs, keys and other settings of the staves
    events     the table from events to notes and rests
    tuplets    tuplets and tremolos between two notes
    objects    the table from graphical objects to items; its functions are in
               note_objects, mark_objects, line_objects and score_objects, and
               what these share is in helpers
    text       texts of LilyPond
    frets      chord diagrams
    repeats    percent repeats
    lines      lyrics, chord names, chord diagrams and figured bass
    titles     titles
    finish     the finished score
"""

from .build import read_score

__all__ = ["read_score"]
