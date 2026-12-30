"""The arranging stage: puts the model into the order of a MusicXML file.

arrange.py goes through the parts and calls the others:

    pieces       divides notes at bar lines and into printable values
    voices       the voices of each staff and their numbers
    items        what several voices share, and what belongs together
    bars         bar lines, endings and breaks
    jumps        segnos, codas and what a jump does in playback
    instruments  the instruments of a part and the changes between them
    settings     clefs, keys and other settings
    staves       the notes and items of a staff
    places       the order of everything in a measure
"""

from .arrange import arrange

__all__ = ["arrange"]
