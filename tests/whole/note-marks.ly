\version "2.24.0"
\include "musicxml.ily"

% Marks that LilyPond leaves inside the event of a single note.  They must stay
% in the PDF, and must be in the file.
{
  c''4\harmonic c''\rightHandFinger #1 c''\2 c''-1 |
  <c''-1 e''\2>4-. c''->-3 c''\glide-1 d''-1 |
}
