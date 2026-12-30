\version "2.24.0"
\include "musicxml.ily"

% Notes at another place than their pitch: on one line, where a chord is one
% note; under a percussion clef, with C in the middle; a sharp that LilyPond
% prints as a slash at its own pitch keeps it.
\score {
  <<
    \new RhythmicStaff { \time 2/4 cis'4 <c' g'>4 }
    \new Staff { \clef percussion c'4 e' }
    \new Staff { \improvisationOn cis''4 \improvisationOff d'' }
  >>
}

% The staff above another one is first, the voice with stems up is the first
% voice, and a GrandStaff with two instruments and a name is a group.  A group
% with a name can have one part.  The bar line "k" is not in the table.
\score {
  <<
    \new GrandStaff \with { instrumentName = "Violins" } <<
      \new Staff \with { instrumentName = "I" } {
        \time 1/4 c''4 \bar "k" c''
      }
      \new Staff \with { instrumentName = "II" } { c'4 c' }
    >>
    \new StaffGroup \with { instrumentName = "Brass" } <<
      \new Staff \with {
        instrumentName = "Horn"
        midiInstrument = "french horn"
      } { c'4\open c'^\markup \note { 128 } #1 }
    >>
    \new Staff = "low" << { \voiceTwo e'4 e' } \new Voice { \voiceOne g'4 g' } >>
    \new Staff \with { alignAboveContext = "low" } { b'4 b' }
  >>
}

% A repeat in one voice only is written out without a sign.
\score {
  \new Staff <<
    \new Voice { \time 1/4 \voiceOne \repeat percent 2 c''4 }
    \new Voice { \voiceTwo e'4 f' }
  >>
}

% On four lines the bass clef stands between two lines: the third is the lower
% one.  A note of length zero has no form in MusicXML.
\score {
  \new Staff \with { \override StaffSymbol.line-count = 4 } {
    \time 1/4 \clef bass c4 e4*0 f4
  }
}
