\version "2.24.0"
% A beam over a bar line, with a note that the bar line divides into two
% sixteenths: they have the second level between them, and the last note has it
% alone.
\include "musicxml.ily"

\score {
  { \time 2/4 r4 r16 c''8[ d'' e''16] r8 r4 }
  \layout { }
}

% A tuplet that shows its fraction, and one without its bracket.
\score {
  {
    \tupletUp
    \once \override TupletNumber.text = #tuplet-number::calc-fraction-text
    \tuplet 3/2 { c''4 d'' e'' }
    \once \omit TupletBracket
    \tuplet 3/2 { f''4 e'' d'' }
  }
  \layout { }
}
