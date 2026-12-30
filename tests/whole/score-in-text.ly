\version "2.24.0"
\include "musicxml.ily"

% A score inside a text has no file and gives a warning.  The next score has the
% first name.
\markup \column { "Before" \score { { c'4 } \layout { } } }
\score { { d'1 } }

% The kind of score that LilyPond makes for a rhythm in a text, on its own.
\score {
  \new StandaloneRhythmScore \new StandaloneRhythmStaff
  \new StandaloneRhythmVoice { c'4 c'8 }
}
