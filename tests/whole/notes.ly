\version "2.24.0"
\include "musicxml.ily"

% Notes without a pitch, chords, dots, a scaled note, two voices, and an event
% that has no rule in the exporter yet: the warning is given once.
\score {
  {
    4 r4 4 c'
    <cis' eeseh'' b,>4. r8 c'4*2/3 c'4*1/3 d'4
    << { e''2\startGroup f''\stopGroup }
       \\ { r4 c'2. } >>
  }
}
