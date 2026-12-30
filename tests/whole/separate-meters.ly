\version "2.26.0"
\include "musicxml.ily"

% Each staff has bars of its own; they meet after three whole notes.
\score {
  <<
    \new Staff { \time 4/4 c'1 c'1 c'1 | c'1 \bar "|." }
    \new Staff { \time 3/4 c'2. c'2. c'2. c'2. | c'2. }
  >>
  \layout { \enablePerStaffTiming }
}

% The bars are the same, but the second staff counts them in another way.
\score {
  <<
    \new Staff { \time 3/4 c'2. }
    \new Staff { \context Staff \polymetric \time 6/8 c'2. }
  >>
}
