\version "2.24.0"
\include "musicxml.ily"

% Text in all its forms.  The drawn line cannot be exported.
\score {
  {
    c''4^\markup { plain \italic "a b" \bold { c \italic d } }
    c''^\markup \column { "one" "two" }
    c''^\markup \concat { \box "A" \circle "1" \with-color #red \large "x" }
    c''^\markup { "8 Free" \note { 4. } #UP "= 129.45 ca." } |
    c''4^\markup { B \flat \musicglyph "scripts.segno" \note { 2. } #UP "." }
    c''^\markup { "see" \draw-line #'(3 . 0) "here" }
    c''^\markup \italic { "x" \upright "y" \dynamic "mf" "z" }
    c''^\markup \rounded-box "R" |
  }
}
