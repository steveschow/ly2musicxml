\version "2.24.0"
% Parentheses around a mark, a rest and a note in tablature.
\include "musicxml.ily"

\score {
  { c''4-\parenthesize -> \parenthesize r4 c''2 }
  \layout { }
}
\score {
  \new TabStaff { \parenthesize e'1 }
  \layout { }
}

% A trill with a third, for which MusicXML has no form.
\score {
  { \pitchedTrill d''2\startTrillSpan fis'' c''2\stopTrillSpan }
  \layout { }
}
