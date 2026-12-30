\version "2.24.0"
\include "musicxml.ily"

% Seven sharps are a usual key, eight are not.
\score { { \key cis \major cis''1 | \key gis \major gis'1 } }

% A flat in one octave only, the one of middle C, with that octave.
\score {
  {
    \set Staff.keyAlterations = #`(((0 . 6) . ,FLAT))
    bes'1
  }
}

% Two notes at one place under a percussion clef are one note, with the first of
% the two accidentals.
\score { \new Staff { \clef percussion <ces'' cis''>1 } }
