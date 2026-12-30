\version "2.24.0"
\include "musicxml.ily"

% The first voice has no stem direction for all of its notes: it stays first,
% also after a grace note, and the upper of the two others comes next.
\score {
  \new Staff { \grace d'8 c'1 << { c''1 } \\ { e'1 } >> }
}

% A passage with stems down leaves the first voice first.  The voice that is
% down all the time comes after the later one that is up all the time.
\score {
  <<
    \new Staff <<
      \new Voice { c''1 \voiceTwo d'1 \oneVoice e''1 }
      \new Voice { s1 \voiceOne g''1 s1 }
    >>
    \new Staff <<
      \new Voice { \voiceTwo \grace d'8 e'1 f'1 g'1 }
      \new Voice { s1 \voiceOne g''1 s1 }
    >>
  >>
}

% The line stands above the first staff and has none above it.  A staff that
% does not exist yet has no meaning for the order.  The piano keeps its place
% when it gets a staff later.
\score {
  <<
    \new Staff = "first" { c'1 }
    \new Dynamics \with { alignAboveContext = "first" } { s1\p }
    \new Staff \with { alignAboveContext = "later" } { d'1 }
    \new PianoStaff \with { shortInstrumentName = "Pf." } <<
      \new Staff { e'2 << f'2 \new Staff = "third" g'2 >> }
      \new Staff = "later" { a1 }
    >>
    \new Staff { b1 }
  >>
}

% A harp and a celesta in one GrandStaff are two instruments.  What the left
% hand has while it is on the upper staff belongs there.
\score {
  \new GrandStaff <<
    \new PianoStaff \with { instrumentName = "Harp" } <<
      \new Staff = "up" { e''1 e'' }
      \new Staff = "down" {
        c'2\p \change Staff = "up" c'2\f\> | \change Staff = "down" c'1\!
      }
    >>
    \new Staff \with { instrumentName = "Celesta" } { g''1 g'' }
  >>
}
