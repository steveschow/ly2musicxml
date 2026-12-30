\version "2.24.0"
\include "musicxml.ily"

% Changes under spacers and rests, where the staff has no note.
\score {
  <<
    \new Staff { \key d \major s2 \clef bass s2 \key c \minor R1 }
    \new Staff { \clef alto \time 2/2 c'1 c'1 }
  >>
}
