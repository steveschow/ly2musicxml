\version "2.24.0"
\include "musicxml.ily"

% A pickup, bars inside long notes and rests, and an incomplete last bar.
\score { { \partial 4 g'4 R1*2 c'\breve \time 3/4 c'2 } }

% A free passage with one written bar line inside.
\score {
  { c'1 \cadenzaOn c'4 c' \bar "|" c'2. \cadenzaOff \bar "|" c'1 }
}
