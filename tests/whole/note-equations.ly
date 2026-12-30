\version "2.26.0"
\include "musicxml.ily"

% Equations of notes, harp pedals, and what has no form in MusicXML: a rest and
% a nested tuplet in an equation, a diagram with six pedals, a note in a lyric.
\score {
  <<
    \new Voice = "v" {
      \tempo \markup { \note { 4 } #UP = \note { 4. } #UP }
      c''4^\markup { ( \rhythm { 8 } = \rhythm { 16. } ) }
      c''4^\markup {
        Swing \rhythm { 8[ 8] } = \rhythm { \tuplet 3/2 { 4 8 } }
      }
      c''4^\markup { \rhythm { 8.[ 16] } = \rhythm { 4~ 8 } }
      c''4^\markup { \rhythm { 16[ 8 16] } } |
      c''4^\markup { \rhythm { 8 r } = \rhythm { 4 } }
      c''4^\markup {
        \rhythm { \tuplet 3/2 { 8 \tuplet 3/2 { 8 8 8 } } } = \rhythm { 2 }
      }
      c''4^\markup \harp-pedal "^-v|--ov^"
      c''4^\markup { a \harp-pedal "^-v|--v" } |
      \tempo \markup { \rhythm { 4. } = 96 }
      c''1 |
    }
    \new Lyrics \lyricsto "v" { one \markup { two \flat } }
  >>
}
