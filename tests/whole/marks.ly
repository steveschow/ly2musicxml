\version "2.26.0"
\include "musicxml.ily"

% Articulations, fingerings, breaths, ties to nothing, tremolos and rests at a
% height.  The hidden accent must not be in the model.
\score {
  {
    \breathe c''4-.^\accent <c''-1 e''-3\2>\fermata
    \once \hide Script d''-> a'\rest |
    c''4-1^\thumb \breathe <c'' e''>\laissezVibrer
    <c'' e''>\repeatTie \caesura c''\bendAfter #-3 |
    c''4:32 c''8:32 r \set breathMarkType = #'tickmark c''2_\prall \breathe |
    R1\fermata | <c''\harmonic e''\rightHandFinger #2 >1 |
  }
}

% Arpeggios: with an arrow, as a bracket, and through two staves.
\score {
  \new PianoStaff \with { connectArpeggios = ##t } <<
    \new Staff { <c'' e''>2\arpeggio r | }
    \new Staff {
      <c' e'>2\arpeggio \arpeggioArrowUp <c' e'>4\arpeggio
      <c' e' g'>-\nonArpeggiato |
    }
  >>
}
