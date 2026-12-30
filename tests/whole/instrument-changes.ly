\version "2.24.0"
\include "musicxml.ily"

% Timpani, a cymbal, a snare, then the cymbal; the timpani again.  Once a
% pitched instrument has played, each change of the instrument is marked, also
% from drum to drum.
\score {
  \new Staff \with { instrumentName = "Percussion" \accepts "DrumVoice" } <<
    \clef bass
    \new Voice {
      \set Staff.midiInstrument = "timpani" c4 c r2 | s1 | c1 |
    }
    \new DrumVoice \with {
      drumStyleTable = #drums-style
      drumPitchTable = #(alist->hash-table midiDrumPitches)
    } \drummode { s1 | cymc4 sne cymc2 | s1 | }
  >>
}

% Flute, piccolo with a name and a sound for the export, flute.
\score {
  \new Staff \with { instrumentName = "Flute" } {
    \set Staff.midiInstrument = "flute" c''2
    \set Staff.midiInstrument = "piccolo"
    \set Staff.musicxmlInstrument = "Piccolo"
    \set Staff.musicxmlSound = "wind.flutes.flute.piccolo" c''2 |
    \set Staff.midiInstrument = "flute"
    \unset Staff.musicxmlInstrument
    \unset Staff.musicxmlSound c''1 |
  }
}
