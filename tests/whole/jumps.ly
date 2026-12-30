\version "2.24.0"
\include "musicxml.ily"

% Two jumps.  The first coda sign is the place to jump from, the second the
% place to go to, and so is the label.  A jump to "Fine" needs no coda.
\score {
  {
    \segnoMark 1 c''1 \codaMark 1 d''1 \jump "D.S. al Coda"
    \codaMark 1 e''1 \jump "D.S. al Fine" f''1
    \codaMark 1 c''1 \jump "D.C. al Coda" \sectionLabel "Coda" d''1
  }
}

% Jumps that LilyPond words itself, with signs and in two lines.
\score {
  {
    \repeat segno 2 {
      c''1 \alternative {
        \volta 1 { d''1 } \volta 2 \volta #'() { \section \sectionLabel "Coda" }
      }
    }
    e''1 \repeat segno 2 { c''1 \volta 2 \fine \volta 1 { d''1 } }
  }
}

% The same, typed as marks and as texts on notes.  The words stay as they are.
% The jump leads to the second segno.  "Finest hour" is no "Fine".
\score {
  {
    \mark \markup \musicglyph "scripts.segno" c''1
    d''1^\markup \musicglyph "scripts.segno"
    \mark "To Coda" e''1
    f''1^"Dal Segno al Coda e poi la Coda"
    \mark "CODA" c''1 d''1^"Finest hour" e''1^"Fine" f''1_"D. C.  al Fine"
  }
}
