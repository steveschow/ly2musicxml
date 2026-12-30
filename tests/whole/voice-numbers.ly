\version "2.24.0"
\include "musicxml.ily"

% Staff 1: voice A plays bar 1; B and C play together in bar 2.  B can have the
% number of A; C cannot.  Staff 2 has one voice, which starts on beat 3 and ends
% before the end of bar 2.  Its clef changes on beat 3 of bar 1, and the key of
% both staves changes in bar 2.
\score {
  \new PianoStaff <<
    \new Staff {
      \key c \major
      << \new Voice = "A" { c''1 } >>
      \key g \major
      << \new Voice = "B" { g''1 } \new Voice = "C" { e''1 } >>
    }
    \new Staff {
      \key c \major \clef treble s2 \clef bass c2 \key g \major d2 s2
    }
  >>
}

% Notes of one voice that overlap: a long note, one that starts with it, and one
% that starts during it.
\score {
  \new Staff \new Voice << { c'2. d'4 } { g'4 s e' } >>
}
