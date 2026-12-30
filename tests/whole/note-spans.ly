\version "2.24.0"
\include "musicxml.ily"

% Slurs inside each other, glissandos of a chord, trills with and without a
% second pitch, and two-note tremolos.
\score {
  {
    c''4\( d''( e''\) f'') |
    \slurDashed c''4( d'') <c'' e''>\glissando <d'' f''> |
    c''2\startTrillSpan d''4 e''\stopTrillSpan |
    \pitchedTrill c''2\startTrillSpan des'' c''\stopTrillSpan |
    \repeat tremolo 4 { c''16 e'' }
    \repeat tremolo 2 { c''32 e'' }
    \once \override Glissando.style = #'zigzag c''8\glissando d'' r |
  }
}
