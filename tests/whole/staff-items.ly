\version "2.24.0"
\include "musicxml.ily"

% Octave lines, all pedals in their three styles, and a line of dynamics
% between two staves that belongs to the lower one.
\score {
  \new PianoStaff <<
    \new Staff {
      \ottava #1 c'''1 \ottava #0 c''2 \ottava #-2 c'' | c''1 |
    }
    \new Dynamics \with {
      \override VerticalAxisGroup.staff-affinity = #DOWN
    } {
      s1\p s1^"dolce" s1
    }
    \new Staff {
      c'2\sustainOn c'4\sustainOff\sustainOn c'\sustainOff |
      \set Staff.pedalSustainStyle = #'bracket
      c'2\sustainOn c'4\sustainOff\sustainOn c'\sustainOff |
      c'2\unaCorda\sostenutoOn c'\treCorde\sostenutoOff |
    }
  >>
}
