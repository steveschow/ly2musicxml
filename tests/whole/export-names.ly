\version "2.24.0"
\include "musicxml.ily"

% A name; a sound; both for a part with one drum; and a name for a part with two
% drums, which gives a warning.
\score {
  <<
    \new Staff \with {
      instrumentName = "Fl. 1"
      musicxmlInstrument = "Alto Flute"
    } { c''1 }
    \new Staff \with {
      instrumentName = "Bsn."
      musicxmlSound = "wind.reed.bassoon"
    } { c'1 }
    \new DrumStaff \with {
      instrumentName = "Shaker"
      musicxmlInstrument = "Egg Shaker"
      musicxmlSound = "rattle.shaker"
    } \drummode { mar1 }
    \new DrumStaff \with {
      instrumentName = "Drums"
      musicxmlInstrument = "Kit"
    } \drummode { sn2 hh }
  >>
}
