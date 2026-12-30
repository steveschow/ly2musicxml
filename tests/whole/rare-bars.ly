\version "2.24.0"
% A passage that is played three times, without endings; a bar line that is not
% printed.
\include "musicxml.ily"

\score {
  {
    \repeat volta 3 { c''1 }
    d''1
    \once \hide Staff.BarLine
    e''1
    f''1
  }
  \layout { }
}

% A bracket for an ending without a repeat.
\score {
  {
    \set Score.repeatCommands = #'((volta "1x"))
    c''1
    \set Score.repeatCommands = #'((volta #f))
    d''1
  }
  \layout { }
}
