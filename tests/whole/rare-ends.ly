\version "2.24.0"
% Grace notes at the end of a score, after which no note comes.
\include "musicxml.ily"

\score {
  { c''1 \grace { d''16 e'' } }
  \layout { }
}

% A breath where the voice has a skip: it belongs to the last note before it on
% the staff, which is in the other voice, and not to one on another staff.
\score {
  <<
    \new Staff g''1
    \new Staff <<
      \new Voice { \voiceOne c''4 s4 \breathe c''2 }
      \new Voice { \voiceTwo e'4 f' g'2 }
    >>
  >>
  \layout { }
}

% A note in a text without a number beside it is no tempo.
\score {
  { c''1^\markup { \note { 4 } #UP "as before" } }
  \layout { }
}

% A coda sign on both sides of a jump that leads to the end: the jump does not
% lead to the coda.
\score {
  {
    c''1 | \codaMark \default d''1 | e''1^"D.C. al Fine" |
    \codaMark \default f''1 | g''1^"Fine" |
  }
  \layout { }
}

% A bar of 5/8, and then one of 3/8.
\score {
  { \time 5/8 c''8 8 8 8 8 \time 3/8 c''8 8 8 }
  \layout { }
}
