\version "2.24.0"
\include "musicxml.ily"

% The same drum, one step above the middle line, under a bass clef (E3), a
% percussion clef (C5), an alto clef (D4), and a treble clef an octave
% down (C4).
\score {
  \new DrumStaff \drummode {
    \clef bass sne2 \clef percussion sne | \clef alto sne \clef "treble_8" sne |
  }
}
