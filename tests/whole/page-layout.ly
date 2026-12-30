\version "2.24.0"
% The options for the page size, the staff size and all stem directions.  The
% page is 200 by 280 mm, and the staff 7.0292 mm high, which is 40 tenths.
\include "musicxml.ily"

musicxmlPageSize = ##t
musicxmlStaffSize = ##t
musicxmlStems = #'all

\paper {
  paper-width = 200\mm
  paper-height = 280\mm
  left-margin = 20\mm
  right-margin = 15\mm
  top-margin = 10\mm
  bottom-margin = 12\mm
}

\score {
  { c''4 d' <e' g''> b'' | g'1 }
  \layout { }
}
