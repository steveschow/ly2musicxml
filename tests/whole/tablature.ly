\version "2.24.0"
\include "musicxml.ily"

\score {
  \new TabStaff {
    c'4\3\^ d'\3 d'\3\^ c'\3 | f'\2\preBend\^ g'\2 g'\2\bendHold\^ g'\2 |
  }
}

\score {
  \new TabStaff \with { stringTunings = #bass-tuning } { e,2 a, }
}

% A tie, which LilyPond does not print here.
\score { \new TabStaff { e2~ e } }

% Crosses, which are functions here, not names.
\score {
  <<
    \new Staff { \xNotesOn g'2 \xNotesOff \deadNote g' }
    \new TabStaff { \deadNote g'2\1 g'\1 }
  >>
}
