\version "2.24.0"
% A piano piece: two voices in a staff, chords, ties, a clef change, triplets,
% pedal, dynamics, grace notes, fingerings, a repeat with two endings.

upper = \relative c'' {
  \key g \major \time 3/4 \tempo "Andante" 4 = 88
  \partial 4 d8\p( e)
  \repeat volta 2 {
    b'4-. g2-> | << { d'4( c b) } \\ { g2.~ | } >> |
    << { a8 b c a fis d } \\ { g4 fis2 } >> |
    <g b d>2.~\fermata | <g b d>4 r r |
  }
  \alternative { { \tuplet 3/2 { d8-1 e-2 fis-3 } g4\< a | }
                 { \grace { fis16 g } a2\!\trill g4 | } }
  \key es \major \time 4/4
  es,4. f8 g16 as bes c d8. es16 | R1 | bes1\f \bar "|."
}

lower = \relative c {
  \key g \major \time 3/4 \clef bass
  \partial 4 r4
  g4\sustainOn <d' g b> q\sustainOff | e, <e' g b> q | d <c' fis> q |
  g,8 d' g b \clef treble d g | b4 \clef bass g,, r |
  c2 d4 | <d a' c>2 g4 |
  es'2 bes' | R1 | es,,1
}

\score {
  \new PianoStaff \with {
    instrumentName = "Piano" shortInstrumentName = "Pno."
  }
  << \new Staff \upper \new Staff \lower >>
  \layout { }
}
