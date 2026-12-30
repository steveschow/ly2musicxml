\version "2.24.0"
\include "musicxml.ily"

% A score with \layout, one with only \midi, and one with no output block:
% the files are first.musicxml and first-2.musicxml.
\score {
  \new Staff \with { instrumentName = "Flute" } {
    \time 3/4 \partial 4 c''4 c''2.
  }
  \layout { }
}

\score { { d''1 } \midi { } }

\score { { e''1 } }
