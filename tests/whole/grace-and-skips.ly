\version "2.24.0"
\include "musicxml.ily"

% A clef that changes at a grace note stands before the grace notes, because
% settings are not written among notes.
\score { { c''1 | \grace { d''16 \clef bass e16 } f1 } }

% The extender ends on the second quarter, not on the grace note.
\score {
  <<
    \new Voice = "v" { c''4( d'' \grace e''8) f''4 g'' }
    \new Lyrics \lyricsto "v" { oh __ ah me }
  >>
}

% A breath before a grace note belongs to the note before both.
\score { { c''2 \breathe \grace d''8 e''2 } }

% Slurs from a skip and to a skip.
\score { { s4( c''4) d''4( s4) } }

% Notes over a bar line: the pieces have no stem when the staff hides stems, and
% nothing is said about them when it does not.
\score {
  <<
    \new Staff \with { \omit Stem } { r2 c''1 r2 }
    \new Staff { r2 c''1 r2 }
  >>
}
