\version "2.24.0"
\include "musicxml.ily"

% What stands in a line between the staves is below the upper one, whatever
% side the score gives, and above the staff in a line over it.  A voice goes to
% the other staff, so this is one instrument.
\score {
  <<
    \new Dynamics { s1\p }
    \new GrandStaff <<
      \new Staff = "up" \with { instrumentName = "R.H." } { c''1 }
      \new Dynamics { s1^"dolce" }
      \new Staff \with { instrumentName = "L.H." } {
        c'2 \change Staff = "up" c'
      }
    >>
  >>
}

% A fermata over the third of three measures of rest; breaths after the note
% that ends there and, on a skip, after the last note of the staff; a trill
% line on skips.
\score {
  \new Staff <<
    \new Voice { s1*2 s1\fermata s2 \breathe s2 s1\startTrillSpan s1\stopTrillSpan }
    \new Voice { R1*3 c''2 d'' e''1 f''1 }
  >>
}

% Tuplets that hold two voices, and one that starts and ends with a skip.
\score {
  \new Staff {
    \tuplet 3/2 { << { c''8 d'' e'' } \\ { a'4. } >> }
    \tuplet 3/2 { s8 c'' s }
    c''2
  }
}

% The beam goes from before the pattern to its end, so the copy has none.
\score {
  \new Staff { c''8 d'' \repeat percent 2 { e'' f'' } g''4 }
}
