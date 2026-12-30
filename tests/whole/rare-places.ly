\version "2.24.0"
% Figures where no note sounds, and figures in the voice itself.
\include "musicxml.ily"

\score {
  <<
    \new Staff { s2 c'2 }
    \new FiguredBass \figuremode { <6>2 <5>2 }
  >>
  \layout { }
}
\score {
  \new Staff { c'1 \figuremode { <6>1 } }
  \layout { }
}

% A voice that goes to the staff of another part.
\score {
  <<
    \new Staff = "one" { c''2 \change Staff = "two" e' }
    \new Staff = "two" { c'1 }
  >>
  \layout { }
}

% A syllable where its voice has a skip, but another voice of the staff a note.
\score {
  <<
    \new Staff <<
      \new Voice = "tune" { \voiceOne c''2 s2 }
      \new Voice { \voiceTwo e'2 f'2 }
    >>
    \new Lyrics \with { associatedVoice = "tune" } \lyricmode { one2 two2 }
  >>
  \layout { }
}

% An octave line in tablature, which LilyPond does not print.
\score {
  \new TabStaff { \ottava 1 e'2 \ottava 0 e'2 }
  \layout { }
}

% Two clefs at one time: the first stands before the grace notes, and the second
% where it changes.
\score {
  { c''1 \clef bass \grace { d16 \clef treble e''16 } f''1 }
  \layout { }
}
