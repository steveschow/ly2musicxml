"""Turns the report of a LilyPond score into a MusicXML file.

The stages, each in a module or package of its own:

    facts      loads the report that report.scm has written
    reading    builds the model of the score from it
    arranging  puts everything in the model at its place in the measures
    writing    makes the elements and the text of the file

model has the classes of the score model, which the last three share.
"""
