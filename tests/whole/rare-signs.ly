\version "2.26.0"
\include "musicxml.ily"

% Clusters, an accidental above a note, a slur beside a chord, and a sign on a
% caesura; then commands that print nothing themselves; then a repeat of two
% measures.
\score {
  {
    \makeClusters { <c' e'>4 <d' g'> }
    \set suggestAccidentals = ##t cis''4 \unset suggestAccidentals d'' |
    <c' e'>2\chordSlur c'' \caesura \fermata |
    \label #'here \newSpacingSection
    \applyOutput Voice.NoteHead #(lambda (object origin context) #f)
    c''8\noBeam c'' c''4\< c''\breakDynamicSpan c''\! |
    \pageTurn
    \repeat percent 2 { c''1 | d''1 } |
  }
}

% A jump back to a sign.  The bar numbers are in the middle, and the bar lines
% go through a line of lyrics.
\score {
  \new StaffGroup \with { \consists Span_bar_stub_engraver } <<
    \new Staff {
      \set Score.centerBarNumbers = ##t
      \time 2/4
      c''2 | \repeat segno 2 { d''2 } | e''2 |
    }
    \addlyrics { la la la }
    \new Staff { c''2 | c''2 | c''2 | }
  >>
}
