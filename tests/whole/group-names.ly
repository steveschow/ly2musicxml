\version "2.24.0"
% A group with a name whose sign LilyPond does not make.
\include "musicxml.ily"

\score {
  \new StaffGroup \with {
    instrumentName = "Winds"
    \remove System_start_delimiter_engraver
  } <<
    \new Staff c''1
    \new Staff c'1
  >>
  \layout { }
}

% Two staves of one part with the same name: nothing is lost, so there is no
% warning.
\score {
  \new PianoStaff <<
    \new Staff \with { instrumentName = "Piano" } c''1
    \new Staff \with { instrumentName = "Piano" } c'1
  >>
  \layout { }
}

% A staff that starts in the second bar, below the first staff.
\score {
  <<
    \new Staff = "top" {
      c''1
      <<
        d''1
        \new Staff \with { alignBelowContext = "top" } e'1
      >>
    }
    \new Staff { \clef bass c1 d }
  >>
  \layout { }
}
