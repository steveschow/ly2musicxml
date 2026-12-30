\version "2.24.0"
% A string quartet: slurs, bowings, pizzicato, tremolo, hairpins, syncopations
% over the bar line, a meter change, long rests, rehearsal marks.

first = \relative c'' {
  \key d \minor \time 4/4 \tempo Allegro
  a4\downbow\mf( d8) e-. f4-- cis8( d) | a'2~ a8 g f e | d1~ | d2 r8 d4 cis8~ |
  cis4 d2 e4 | \mark \default \time 6/8 f8( g a) bes4. | a4.:16 g8 f e |
  d2.\> | \time 4/4 a'1\pp\fermata \bar "|."
}
second = \relative c' {
  \key d \minor \time 4/4
  f8 a f a f a e a | d,4\< e f g\! | <f a>2 <e g> | f4. e8 d4 a' |
  g2 f4 a | \time 6/8 d8 d d d4. | cis4. cis8 d e | d2. | \time 4/4 <d f>1
}
viola = \relative c' {
  \key d \minor \time 4/4 \clef alto
  R1*3 | a2^"pizz." a | bes a4 g | \time 6/8 bes4. g | e a | f2. |
  \time 4/4 a1^"arco"
}
cello = \relative c {
  \key d \minor \time 4/4 \clef bass
  d2 a | f'4 e d cis | bes2. c8 bes | a2 g'4 a | e2 d4 cis |
  \time 6/8 g4. g'8 f e | a4. a, | \clef tenor d'4 e8 f4. |
  \time 4/4 \clef bass <d, a'>1
}

\score {
  \new StaffGroup <<
    \new Staff \with { instrumentName = "Violin I" } \first
    \new Staff \with { instrumentName = "Violin II" } \second
    \new Staff \with { instrumentName = "Viola" } \viola
    \new Staff \with { instrumentName = "Cello" } \cello
  >>
  \layout { }
}
