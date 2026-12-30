\version "2.24.0"
% The settings at a staff, at a PianoStaff, at the second of two staves, and
% empty.
\include "musicxml.ily"

\score {
  <<
    \new Staff \with {
      instrumentName = "Fl."
      musicxmlInstrument = "Alto Flute"
      musicxmlSound = "wind.flutes.flute.alto"
    } { s1 }
    \new PianoStaff \with { musicxmlInstrument = "Harp" } <<
      \new Staff { s1 }
      \new Staff \with { musicxmlSound = "pluck.harp" } { s1 }
    >>
    \new Staff \with { musicxmlInstrument = "" } { s1 }
  >>
}
