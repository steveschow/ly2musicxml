\version "2.24.0"
\include "musicxml.ily"

% A bracket through the chords of two voices has its ends on the highest and
% the lowest note of both; on a single note it has both ends.  The caesura has a
% fermata that LilyPond puts there itself.
\score {
  \new Staff \with {
    \consists Span_arpeggio_engraver
    connectArpeggios = ##t
    \arpeggioBracket
  } {
    << { <g'' c'''>2\arpeggio } \\ { <c' e'>2\arpeggio } >>
    d''2\arpeggio |
    \set Score.caesuraType =
      #'((breath . curvedcaesura) (scripts . (fermata)))
    c''2 \caesura d''2 |
  }
}

% One bracket through two staves has both ends on each staff, and one number.
\score {
  \new PianoStaff \with { connectArpeggios = ##t \arpeggioBracket } <<
    \new Staff { <c'' e''>2\arpeggio r }
    \new Staff << { <c' e'>2\arpeggio r } \\ { <f a>2\arpeggio r } >>
  >>
}
