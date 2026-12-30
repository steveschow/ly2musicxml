\version "2.26.0"
\include "musicxml.ily"

% The first ending starts inside measure 2.  The second goes on with that bar,
% so it starts no new measure, and the next bar starts after its half note.
\score {
  {
    \repeat volta 2 { c''1 | d''2 }
    \alternative { { e''2 | f''1 } { g''2 | a''1 } }
  }
}
