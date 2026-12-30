\version "2.24.0"
\include "musicxml.ily"

% A coda sign beside "Coda" counts as the word, so it is a place to go to, also
% before the jump.  A sign alone before the jump leads to it.
\score {
  {
    c''1 | \mark \markup { \musicglyph "scripts.coda" "Coda" } d''1 |
    e''1 \mark \markup \musicglyph "scripts.coda" f''1
    \mark "D.C. al Coda" g''1 |
  }
}
