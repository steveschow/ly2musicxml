\version "2.24.0"
\include "musicxml.ily"

% Two parts.  A repeat that starts in the middle of measure 1 divides it.  Bar
% lines, repeat signs and endings are in both parts.
\score {
  <<
    \new Staff {
      c''2 \repeat volta 3 { c''2 | c''1 }
      \alternative { { c''2 \bar "!" c''2 | } { c''1 } }
      \bar "||" c''1 \bar "|."
    }
    \new Staff { c'2 c' | c'1 | c' | c' | c' }
  >>
}
