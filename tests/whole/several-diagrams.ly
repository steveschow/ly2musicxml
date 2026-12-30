\version "2.24.0"
\include "musicxml.ily"

% Two lines of chord names and two of diagrams: only the highest of each belong
% together.  Then diagrams in which no string sounds, in a line and in a text.
silent = #"6-x;5-x;4-x;3-x;2-x;1-x;"
silentTable = #(make-fretboard-table)
\storePredefinedDiagram #silentTable \chordmode { f } #guitar-tuning
  #"x;x;x;x;x;x;"
\score {
  <<
    \new ChordNames \chordmode { c1 }
    \new ChordNames \chordmode { d1 }
    \new FretBoards {
      \set predefinedDiagramTable = ##f <c e g c' e'>1
    }
    \new FretBoards {
      \set predefinedDiagramTable = ##f <g, b, d g b g'>1
    }
    \new Staff { c''1 | d''1^\markup \fret-diagram \silent }
  >>
}
\score {
  <<
    \new FretBoards {
      \set predefinedDiagramTable = #silentTable
      \chordmode { f1 }
    }
    \new Staff { c''1 }
  >>
}
