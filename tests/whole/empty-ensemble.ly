\version "2.24.0"
\include "musicxml.ily"

% An ensemble without notes has the values for its instrument too.
\score {
  \new Staff \with {
    instrumentName = "Violins"
    \override InstrumentName.details.ensemble = ##t
    musicxmlInstrument = "Violins (section)"
    musicxmlSound = "strings.violin"
  } { s1 }
}
