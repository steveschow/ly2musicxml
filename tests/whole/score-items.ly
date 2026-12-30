\version "2.24.0"
\include "musicxml.ily"

% Repeats with endings, bar lines, tempo, marks and labels.  Both staves say the
% same; it must be in the model once.
music = {
  \tempo "Allegro" 4. = 88 c''4 c'' c''2 |
  \repeat volta 3 { c''1 }
  \alternative { \volta 1,2 { d''1 } \volta 3 { e''1 } }
  \mark \default \tempo 4 = 100-110 c''2 \bar "!" c'' |
  \section \sectionLabel "Trio" c''1 |
  \mark \markup \box "X" \textMark \markup \italic "tm"
  \once \omit Score.MetronomeMark \tempo 2 = 60 c''1 \bar "|."
}
\score { << \new Staff \music \new Staff \music >> }

% Jumps.
\score {
  {
    \segnoMark 1 c''1 \codaMark 1 d''1 \fine e''1
    \jump "D.S. al Fine" \section \sectionLabel "Coda" f''1
  }
}
