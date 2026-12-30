\version "2.24.0"
% The setting at a staff, at a group, and at one staff of a part.  A plural
% name alone does not make an ensemble.
\include "musicxml.ily"

\score {
  <<
    \new Staff \with { instrumentName = "Flutes" } { s1 }
    \new Staff \with {
      instrumentName = "Violin I"
      \override InstrumentName.details.ensemble = ##t
    } { s1 }
    \new StaffGroup \with {
      \override InstrumentName.details.ensemble = ##t
    } <<
      \new Staff \with { instrumentName = "Viola" } { s1 }
      \new Staff \with {
        instrumentName = "Cello"
        \override InstrumentName.details.ensemble = ##f
      } { s1 }
    >>
    \new GrandStaff \with { instrumentName = "Bass" } <<
      \new Staff { s1 }
      \new Staff \with {
        \override InstrumentName.details.ensemble = ##t
      } { s1 }
    >>
  >>
}
