\version "2.24.0"
\include "musicxml.ily"
musicxmlLineBreaks = #'written

% A repeat that starts with the score has no sign there.  It ends inside a
% measure.
\score { { \repeat volta 2 { c''1 | d''2 } e''2 | f''1 } }

% An empty bar line where a line break divides the measure.
\score { { c''2 \bar "" \break d''2 | e''1 } }

% An ending that stops at a repeat sign that the score writes.
\score {
  {
    \repeat volta 2 { c''1 }
    \alternative { { d''1 \bar ":|]" } { e''1 } }
  }
}
