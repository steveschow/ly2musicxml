\version "2.24.0"
% A song with common notation of every kind: titles, groups, lyrics with two
% verses, chord symbols, repeats with endings, tablature, drums, piano with
% pedal, dynamics, slurs, articulations, grace notes, tuplets and tempo changes.

\header {
  title = "Harbor Lights"
  composer = "Test Composer"
  poet = "Test Poet"
}

chordNames = \chordmode {
  g2 e:m7 | c2:maj7 d:7 | g1 | a2:m7 d:7/fis |
  g1 | c2 cis:dim7 | d1:7sus4 | g1:6 |
}

melody = \relative c'' {
  \key g \major \time 4/4 \tempo "Gently" 4 = 84
  \repeat volta 2 {
    g4\mp( a) b8 a g4 | e4. fis8 g2 | \tuplet 3/2 { b8 c d } b4 a2~ |
    a4 r8 d,8 \acciaccatura fis8 g4-- fis-> |
  }
  \alternative {
    { g1\< | c4\f b8.( a16) g4 bes-. | }
    { a2.\> d,4 | g1\fermata\p | }
  }
  \bar "|."
}

verseOne = \lyricmode {
  Har -- bor lights are shin -- ing low, all a -- long the
  bay, "in the" qui -- et of night here I
}

verseTwo = \lyricmode {
  Eve -- ning winds are blow -- ing slow, night has come to
  stay. __
}

guitar = \relative c' {
  \key g \major
  <g b d>8 d' b d <e, g b> b' g b | c e g e d, fis a c | g4 b d g |
  a,8 c e g fis, a d c |
  g4 b d b | c8 e g e cis e g bes | d,,4 a' d g | <g, b e g>1 |
}

right = \relative c' {
  \key g \major
  <b d g>2-. <b d e g>\arpeggio | <c e g b>4( <b e g>) <c fis a>2 |
  <b d g>1 | <c e g>2 <c d a'>\trill |
  \ottava #1 g'''4 fis8 e d2 | \ottava #0 <c, e g>2 <bes e g> |
  \mark \default <g d' g>1 | <b d e g>1 |
}

left = \relative c {
  \clef bass \key g \major
  g2\sustainOn e | c'\sustainOff d, | << { d'4 c b2 } \\ { g1 } >> | a2 fis |
  g8 d' g4 \clef treble b d | \clef bass c,2 cis | d1 | g,1 |
}

drumsUp = \drummode {
  \repeat unfold 7 { hh8 hh <hh sn> hh hh hh <hh sn> hho } cymc1
}
drumsDown = \drummode { \repeat unfold 7 { bd4 r bd8 bd r4 } bd1 }

\score {
  <<
    \new ChordNames \chordNames
    \new Staff \with { instrumentName = "Voice" shortInstrumentName = "V." }
      \new Voice = "melody" \melody
    \new Lyrics \lyricsto "melody" \verseOne
    \new Lyrics \lyricsto "melody" \verseTwo
    \new StaffGroup <<
      \new Staff \with { instrumentName = "Guitar" }
        { \clef "treble_8" \guitar }
      \new TabStaff \guitar
    >>
    \new PianoStaff \with { instrumentName = "Piano" } <<
      \new Staff \right
      \new Staff \left
    >>
    \new DrumStaff \with { instrumentName = "Drums" } <<
      \new DrumVoice { \voiceOne \drumsUp }
      \new DrumVoice { \voiceTwo \drumsDown }
    >>
  >>
  \layout { }
}
