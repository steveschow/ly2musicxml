\version "2.24.0"
\include "musicxml.ily"

#(set-global-staff-size 16)
\paper {
  #(set-paper-size "a5")
  left-margin = 12\mm
  right-margin = 10\mm
  top-margin = 8\mm
  bottom-margin = 9\mm
}

% Hooks, a third level, a rest under a beam, beams that LilyPond has chosen, a
% feathered beam, a tremolo; stems that the score sets; breaks.
\score {
  \new Staff {
    c'8.[ d'16] c'16[ d'8.] c'16[ d'32 e'] c'8 r4 | \break
    c'8[ r d'] r c' d' e' f' | \pageBreak
    \override Beam.grow-direction = #RIGHT c'16[ d' e' f']
    \stemUp \once \override Stem.color = #red c''4 \stemNeutral c''4
    \repeat tremolo 4 { c'32 e' } |
    c'1 |
  }
}

% A score with a staff size of its own.
\score {
  \new Staff { c'1 }
  \layout { #(layout-set-staff-size 14) }
}

% Repeated notes keep their beams.
\score { \new Staff { \time 2/4 \repeat percent 2 { c'8 d' c'4 } } }

% Notes whose stem is not printed; a whole note has none anyway.
\score {
  \new Staff {
    \omit Stem c'4 d'8 \undo \omit Stem \hide Stem e'8 \undo \hide Stem f'2
    \omit Stem c'1
  }
}

% A beam between staves: only the last stem has a direction that the score sets.
\score {
  \new PianoStaff <<
    \new Staff = "right" { c''2 }
    \new Staff {
      \clef bass g,8[ d \change Staff = "right" g' \stemDown bes']
    }
  >>
}
