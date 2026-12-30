\version "2.24.0"
% A song: chord names, a voice with two verses, a transposing clarinet, an
% octave clef, and drums.

harmonies = \chordmode { f2 c:7 | d:m g:7 | c1:maj7 | f2/a bes4 c:sus4 }
tune = \relative c' {
  \key f \major \time 2/2 \tempo 2 = 60
  f4 g8 a~ a4 g | a2 b4( d) | c2. r4 | a8( bes) c a bes4 c
}
verseOne = \lyricmode {
  Sing a song of sum -- mer __ days, all through the night.
}
verseTwo = \lyricmode {
  Now the leaves are fal -- ling __ down, soft on the ground.
}

\score {
  <<
    \new ChordNames \harmonies
    \new Staff \with { instrumentName = "Voice" } { \new Voice = "tune" \tune }
    \new Lyrics \lyricsto "tune" \verseOne
    \new Lyrics \lyricsto "tune" \verseTwo
    \new Staff \with { instrumentName = "Clarinet" } {
      \transposition bes \key g \major
      \relative c'' { b8 d g4~ g8 fis e d | c4 r e2 | d1~ | d4 e8 fis g2 }
    }
    \new Staff \with { instrumentName = "Guitar" } {
      \clef "treble_8" \key f \major
      \repeat unfold 2 { <f a c'>4. q8 r q <e g c'>4 } <e g b>1 | <a, f>2 bes4 c
    }
    \new DrumStaff \with { instrumentName = "Drums" } \drummode {
      <<
        { \repeat unfold 32 hh8 } \\
        { \repeat unfold 4 { bd4 sn8 bd r bd sn4 } }
      >>
    }
  >>
  \layout { }
}
