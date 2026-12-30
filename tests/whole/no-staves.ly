\version "2.24.0"
\include "musicxml.ily"

% Scores without staves give no file.  The rhythm in the text is no score.
\score { \new ChordNames { s1 } }
\score { \new ChordGridScore \new ChordGrid \chordmode { c1 } }
\markup \rhythm { c8 c16 c }
