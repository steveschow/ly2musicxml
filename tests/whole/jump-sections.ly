\version "2.24.0"
\include "musicxml.ily"

% The jump takes effect at the double bar, before the upbeat to the coda, and
% not at the dashed bar line.
\score {
  \new Staff {
    \mark \markup { Segno \musicglyph "scripts.segno" }
    c''1^"Last time to Coda" |
    c''4_"D.S. al Coda" \bar "!" c''4 c''4 \bar "||" c''4^"Coda" |
    c''1_\markup { \concat { D \flat } \concat { C \sharp } } |
  }
}

% "D.S.S." leads to the double sign, and "D.S." to the single one.
\score {
  \new Staff {
    \segnoMark 1 c''1 \segnoMark 2 c''1 c''1^"D.S.S." c''1^"D.S. senza rep."
    c''1^"Fine (last time)"
  }
}

% The inner jump leads to the double sign.
\score {
  \new Staff {
    c''1 \repeat segno 2 { c''1 \repeat segno 2 { c''1 } c''1 }
  }
}

% No jump names the coda, but one stands between its signs.
\score {
  \new Staff { c''1 \codaMark 1 c''1^"D.C." \codaMark 1 c''1 }
}
