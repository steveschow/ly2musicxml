\version "2.24.0"
\include "musicxml.ily"

% Repeated measures: one three times, then one with two voices.
\score {
  \new Staff {
    \repeat percent 3 { c''4-> d''2. }
    \repeat percent 2 { << { c''1 } \\ { a'1 } >> }
    c''1
  }
}

% Repeated beats.  The second voice has skips, which are not filled.
\score {
  \new Staff <<
    { \repeat percent 2 { c''4 d''8 d'' } \repeat percent 4 { c''4 } c''1 }
    \new Voice { e'2 s2 s1*2 }
  >>
}

% Compressed rests.
\score { \new Staff \compressMMRests { R1*3 c''1 R1*2 } }

% The part combiner, and a change of instrument.
\addInstrumentDefinition "clarinet"
  #`((instrumentCueName . ,(make-bold-markup "to Clar.")))
\score {
  \new Staff {
    \partCombine { c''1 } { c''1 }
    \instrumentSwitch "clarinet" d''1
  }
}

% An ending with a repeat that has endings of its own.
\score {
  \new Staff {
    \repeat volta 2 { c'1 }
    \alternative {
      { d'1 \repeat volta 2 { e'1 } \alternative { { f'1 } { g'1 } } }
      { a'1 }
    }
  }
}
