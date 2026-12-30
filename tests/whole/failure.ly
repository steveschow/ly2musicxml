\version "2.24.0"
\include "musicxml.ily"

% The file of the first score cannot be written, because a folder has its name.
% There must be a warning, and the PDF must still be made.  The file of the
% second score keeps its number.
#(mkdir "failure.musicxml")

{ c''1 }
{ d''1 }
