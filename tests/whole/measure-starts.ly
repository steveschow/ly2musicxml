\version "2.24.0"
\include "musicxml.ily"

% A \partial inside the piece.
\score { { c'1 \partial 4 d'4 e'1 } }

% A free passage with an invisible bar line.
\score {
  { \cadenzaOn c'4 d' \bar "" e' \cadenzaOff \bar "|" f'1 }
}

% A free passage longer than a bar, which starts and ends inside a bar.
\score {
  { c'2 \cadenzaOn c'4 c' c' \bar "|" c' \cadenzaOff \bar "|" d'2 }
}

% A bar that starts with a grace note.
\score { { c'1 \grace d'8 e'1 } }

% A passage that is played four times, with endings.
\score {
  { \repeat volta 4 { c'1 } \alternative {
    \volta 1,2,3 { d'1 } \volta 4 { e'1 }
  } }
}
