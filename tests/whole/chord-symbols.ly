\version "2.24.0"
\include "musicxml.ily"
\include "predefined-guitar-fretboards.ly"

% Chord names above a staff: with a seventh, an inversion, an added bass, no
% chord, and one that is not printed because it is the same as the last.
\score {
  <<
    \new ChordNames \with { chordChanges = ##t } \chordmode {
      c2:7 f:m/aes | g:sus4/+a r | bes:maj7 bes:maj7
    }
    \new Staff { c''1 c'' c'' }
  >>
}

% Chord diagrams, with a name and alone.
\score {
  <<
    \new ChordNames \chordmode { c1 }
    \new FretBoards \chordmode { c1 f }
    \new Staff { c''1 c'' }
  >>
}
