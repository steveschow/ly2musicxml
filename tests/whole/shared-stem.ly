\version "2.24.0"
\include "musicxml.ily"

% Notes on two staves that share a stem: both have it, and neither has "none".
\score {
  \new PianoStaff \with { \consists Span_stem_engraver } <<
    \new Staff { \stemUp <b' d''>4 b'2. }
    \new Staff { \clef bass \stemUp \crossStaff { <e a>4 } g2. }
  >>
}
