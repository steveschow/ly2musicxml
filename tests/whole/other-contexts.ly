\version "2.24.0"
\include "musicxml.ily"

% Events outside a staff that the exporter does not support yet, and notes in
% Devnull, which prints nothing.  MyStaff is derived from Staff and has no row
% of its own, so it is a staff.
\layout {
  \context {
    \Staff
    \name MyStaff
    \alias Staff
  }
  \context {
    \Score
    \accepts MyStaff
  }
}

\score {
  <<
    \new ChordNames \chordmode { c1 }
    \new MyStaff { \new Voice = "tune" { c'1 } }
    \new Lyrics \lyricsto "tune" { la }
    \new Devnull { d'1 }
  >>
}
