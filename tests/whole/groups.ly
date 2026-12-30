\version "2.24.0"
\include "musicxml.ily"

% A group with bar lines through it, which has a PianoStaff inside; a group
% without them; a staff alone.
\score {
  <<
    \new StaffGroup \with {
      instrumentName = "Strings"
      shortInstrumentName = "Str."
    } <<
      \new Staff { c'1 }
      \new Staff { c'1 }
      \new PianoStaff << \new Staff { c'1 } \new Staff { c'1 } >>
    >>
    \new ChoirStaff << \new Staff { c'1 } \new Staff { c'1 } >>
    \new Staff { c'1 }
  >>
}

% Several signs in one group, and a line.
\score {
  <<
    \new StaffGroup \with {
      instrumentName = "Winds"
      systemStartDelimiterHierarchy =
      #'(SystemStartSquare (SystemStartBracket a b) c)
    } << \new Staff { c'1 } \new Staff { c'1 } \new Staff { c'1 } >>
    \new StaffGroup \with {
      systemStartDelimiter = #'SystemStartBar
    } << \new Staff { c'1 } \new Staff { c'1 } >>
  >>
}
