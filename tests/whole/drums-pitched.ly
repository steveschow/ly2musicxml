\version "2.24.0"
% A player changes from a drum to the timpani and to a glockenspiel in one
% staff.  The last note has no instrument.
\include "musicxml.ily"

\score {
  \new Staff \with { \accepts "DrumVoice" } {
    \clef bass
    \new DrumVoice \drummode { crashcymbal2 }
    \new Voice {
      \set Staff.midiInstrument = "timpani"
      c4
      \set Staff.midiInstrument = "glockenspiel"
      d4
      \unset Staff.midiInstrument
      e1
    }
  }
}
