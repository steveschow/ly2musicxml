\version "2.24.0"
\include "musicxml.ily"

% The first "To Coda 2" leads to the second coda.  "Coda alla fine" and
% "Finest" mean nothing.  The jumps take effect at the end of the measure, and
% "Fine" at the end of the note.
\score {
  \new Staff {
    \mark \markup \musicglyph "scripts.segno"
    c''1^"To Coda 2" |
    c''2^"(Fine)" c''2^"Finest" |
    c''2^"D.S.al Coda" c''^"Coda alla fine" |
    \mark "Coda 1" c''1 |
    \mark "Coda 2" c''1 |
    c''1_"Dal segno, poi Coda" |
  }
}

% A segno in the bar line is the place of the jump.  What follows a hyphen in
% the name of a bar line is not shown.
\score {
  \new Staff {
    c''1 \bar "S-|" c''1 \bar ".|:-||" c''1 \bar ":|." c''1^"D.S."
  }
}

% Three times: the coda sign that stands at a jump is a place to go to, and the
% second coda has two signs.
\score {
  \new Staff {
    c''1 \codaMark 1 c''1 \jump "D.C. al Coda" \codaMark 2 c''1
  }
}
