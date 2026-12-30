\version "2.24.0"
\include "musicxml.ily"

\score {
  <<
    \new DrumStaff \drummode { bd4 <sn hh> r2 }
    \new DrumStaff \with {
      drumStyleTable = #percussion-style
      \override StaffSymbol.line-count = 1
    } \drummode { tamb2 cowbell }
    \new Staff \with { midiInstrument = "clarinet" } { c'1 }
  >>
}

% A drum that is not in the drum style.
\score {
  \new DrumStaff \with {
    drumStyleTable = #(alist->hash-table '((snare default #f 1)))
  } \drummode { sn2 tt }
}
