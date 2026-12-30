\version "2.24.0"
\include "musicxml.ily"
\include "lilypond-book-preamble.ly"
musicxmlLineBreaks = #'all
musicxmlPageBreaks = #'all

% LilyPond makes single systems here and arranges no pages, as for a book, so
% only the break that the score writes is in the file.
\paper { system-count = 3 }
{ c''1 \break d''1 e''1 f''1 g''1 a''1 }
