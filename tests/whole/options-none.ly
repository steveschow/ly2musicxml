\version "2.24.0"
% No beams and no stem directions, also not those that the score sets.  A stem
% that is not printed is stated all the same.
\include "musicxml.ily"

musicxmlBeams = #'none
musicxmlStems = #'none

\score {
  { \stemUp c''8[ d''] \stemNeutral e'' f'' \once \omit Stem g''4 a'' }
  \layout { }
}
