\version "2.24.0"
% An instrument that MIDI does not have.
\include "musicxml.ily"

\score {
  \new Staff \with { midiInstrument = "nose flute" } c''1
  \layout { }
}

% A time signature that shows only the number of beats, on a staff with three
% lines at places of their own.
\score {
  \new Staff \with {
    \override StaffSymbol.line-positions = #'(-2 0 2)
    \override TimeSignature.style = #'single-number
  } { \time 3/4 c''2. }
  \layout { }
}

% A clef that is moved by a third, for which MusicXML has no form.
\score {
  { \clef "treble^3" c''1 }
  \layout { }
}
