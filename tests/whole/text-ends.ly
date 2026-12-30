\version "2.24.0"
% A text with a line that is not printed: only the words at both ends.
\include "musicxml.ily"

\score {
  {
    \override TextSpanner.style = #'none
    \override TextSpanner.bound-details.left.text = "begin"
    \override TextSpanner.bound-details.right.text = "end"
    c''2\startTextSpan d'' | e''1\stopTextSpan |
  }
  \layout { }
}

% Lines of a string; a rest given by numbers.
\score {
  {
    c''1^\markup \string-lines "one
two"
    c''1^\markup { "wait" \rest-by-number #3 #1 }
  }
  \layout { }
}

% The words that LilyPond makes for a jump with several turns.
\score {
  {
    \repeat segno 3 {
      c''1
      \alternative {
        \volta 1,2 { d'' }
        \volta 3 { \section \sectionLabel "Coda" e'' }
      }
    }
  }
  \layout { }
}
