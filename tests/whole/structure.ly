\version "2.24.0"
% The first GrandStaff has two instruments; the others are one part each.
\include "musicxml.ily"

\score {
  <<
    \new Staff \with { instrumentName = "Flute" } { s1 }
    \new StaffGroup <<
      \new Staff \with { instrumentName = "Horn" shortInstrumentName = "Hn." }
      { c'1 }
      \new PianoStaff \with { instrumentName = "Piano" } <<
        \new Staff \with { instrumentName = "" } { s1 }
        \new Staff { s1 }
      >>
    >>
    \new GrandStaff <<
      \new Staff \with { instrumentName = "Violin I" } { s1 }
      \new Staff \with { instrumentName = "Violin II" } { s1 }
    >>
    \new GrandStaff \with { instrumentName = "Marimba" } <<
      \new Staff \with { instrumentName = "Right" } { s1 }
      \new Staff { s1 }
    >>
    \new GrandStaff <<
      \new Staff \with {
        instrumentName = \markup \center-column {
          \bold "Clarinet" \concat { "in B" \flat \bold "!" }
        }
      } { s1 }
      \new Staff { s1 }
    >>
  >>
}
