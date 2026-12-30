\version "2.24.0"
% LilyPond divides the notes itself.  Each is still one note: what belongs to
% its end is on the last piece, and the lines go to the next note.
\include "musicxml.ily"

\score {
  {
    r2. c''2\glissando g''4 r2 |
    r2. c''2\startTrillSpan r4\stopTrillSpan r2 |
    r2. e''2\bendAfter #-4 r2. |
  }
  \layout {
    \context {
      \Voice
      \remove Note_heads_engraver
      \consists Completion_heads_engraver
    }
  }
}
