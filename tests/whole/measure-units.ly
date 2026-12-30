\version "2.24.0"
\include "musicxml.ily"

% A pickup; a name and a text with characters that XML must escape; a rest of a
% whole bar.  The eighth sets the divisions, two to a quarter.
\score {
  \new Staff \with {
    instrumentName = "Horns & <Co>" shortInstrumentName = "Hn."
  } {
    \clef bass \key d \major \time 3/4
    \partial 4 a4 | <cis beseh,>4. r8 fis'4 | R2. |
    c'4_"a < b & c" r2 |
  }
}

% Only the triplet sets the divisions.
\score { { \tuplet 3/2 { c'4 d' e' } f'2 } }
