\version "2.24.0"
\include "musicxml.ily"

% Marks on skips and in a line without a staff belong to the notes that start
% there.  At the last quarter none starts.
\score {
  <<
    \new Staff << \new Voice { s2 s2\fermata } \new Voice { c''2 d'' } >>
    \new Dynamics { s2\trill s4 s4-> }
  >>
}

% A tuplet that starts with a grace note, one of grace notes only, and one with
% grace notes after its last note.
\score {
  \new Staff {
    \tuplet 3/2 { \acciaccatura d'8 c'8 d' e' }
    \grace { \tuplet 3/2 { c'16 d' e' } } c'4
    \tuplet 3/2 { c'4 d' \afterGrace e' d'16 }
  }
}

% An octave line and a pedal from a grace note to its main note.
\score {
  \new Staff {
    \grace { \ottava 1 c'''8 } \ottava 0 c''2
    \grace c'8\sustainOn c'2\sustainOff
  }
}

% The same repetition in two voices is one sign.  Notes that start and end
% together are one chord, also when another note was read between them.
\score {
  \new DrumStaff <<
    \new DrumVoice \drummode { \repeat percent 2 { hh2 hh } hh1 }
    \new DrumVoice \drummode { \repeat percent 2 { bd1 } bd1 }
  >>
}
\score {
  \new Staff \new Voice << { c'1 } { e'2 e' } { g'1 } >>
}
