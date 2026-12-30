\version "2.24.0"
\include "musicxml.ily"

% Chord diagrams in a text: in each of the three forms, with other text, with a
% chord symbol at the same time, and in a mark, where they cannot be written.
\score {
  <<
    \new ChordNames \chordmode { s1 s s c }
    \new Staff {
      c''1^\markup \fret-diagram "6-x;5-3;4-2;3-o;2-1;1-o;"
      c''1^\markup { "Capo" \fret-diagram-terse "x;x;o;2;3;2;" }
      c''1^\markup \fret-diagram-verbose
        #'((mute 6) (barre 5 1 3) (place-fret 5 3 1) (place-fret 4 5 3))
      c''1^\markup \fret-diagram "w:4;h:3;4-o;3-o;2-o;1-3-3;"
      \mark \markup \fret-diagram "1-o;"
      c''1
    }
  >>
}
