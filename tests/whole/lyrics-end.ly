\version "2.24.0"
\include "musicxml.ily"

% The lyrics end before the melody, which has endings.
words = \lyricmode { a b }
\score {
  <<
    \new Staff \new Voice = "melody" {
      \repeat volta 2 { c''2 d'' }
      \alternative { { e''1 } { f''1 } }
    }
    \new Lyrics \lyricsto "melody" \words
  >>
}

% An extender goes on over blank syllables, up to the next syllable.
\score {
  <<
    \new Staff \new Voice = "melody" { c''4 d'' e'' f'' }
    \new Lyrics \lyricsto "melody" { a __ _ _ b }
  >>
}
