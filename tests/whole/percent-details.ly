\version "2.24.0"
\include "musicxml.ily"

% What belongs to the notes is repeated: marks, a tie, a tuplet, beams and a
% slur.  The dynamic belongs to the voice and is not repeated, and neither is a
% slur that ends after the repeat.
\score {
  \new Staff {
    \repeat percent 2 { \tuplet 3/2 { c''8->\p( d'' e'') } c''4~ c''2 }
    c''1
  }
}
\score { \new Staff { \time 2/4 \repeat percent 3 { c''4 d''( } e''2) } }

% Repeated chord names.
\score {
  <<
    \new ChordNames \chordmode { \repeat percent 2 { c2 g } c1 }
    \new Staff { c''1 c'' c'' }
  >>
}

% Repeated notes in tablature.
\score { \new TabStaff { \repeat percent 2 { e2 a } } }
