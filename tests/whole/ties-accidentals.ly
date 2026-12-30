\version "2.24.0"
\include "musicxml.ily"

% Ties in a voice and to another voice; accidentals that are printed, forced,
% cautionary, and printed only because of a tie; noteheads; hidden objects; the
% sides of ties.  Ties to nothing: E5 and G5 of the first chord have no second
% note, and the last chord has nothing after it.
\score {
  {
    cis''4~ cis'' <c''~ e''!>8 <c'' es''?> <a' \parenthesize c''>4 |
    fis''1~ | fis''2 \override NoteHead.style = #'cross g''4
    \once \hide NoteHead g'' |
  }
}
\score {
  \new Staff \with { \omit TimeSignature \consists Tie_engraver } {
    << { c''4~ s } \\ { r4 c''8 \hide Rest r } >>
    \key d \major \hide Staff.Clef
    \clef bass a2
  }
  \layout { \context { \Voice \remove Tie_engraver } }
}
\score {
  { c''4_~ c''^\laissezVibrer \voiceTwo c''~ c'' }
}
\score {
  { <c'' e'' g''>2~ <c'' f''>2~ }
}
