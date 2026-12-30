\version "2.24.0"
% A score of BARS bars, for the speed test.

bars = #(string->number (getenv "BARS"))

\new PianoStaff <<
  \new Staff \repeat unfold \bars {
    c''8-.( d'') e''[ f''] <e'' g''>4\p\< a''16 g'' f'' e''\! |
  }
  \new Staff \repeat unfold \bars { \clef bass c4->~ c8 e g2-1 | }
>>
