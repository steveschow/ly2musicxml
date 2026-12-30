\version "2.24.0"
\include "musicxml.ily"

% A tuplet around a note of another voice, which has only the factor.
\score {
  \new Staff {
    \tuplet 3/2 {
      c''4 << d''4 \new Voice { \voiceTwo f'4 } >> e''4
    }
    g''2 |
  }
}
