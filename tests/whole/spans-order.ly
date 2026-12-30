\version "2.24.0"
\include "musicxml.ily"

% Lines that end and start at the same note: the end comes first, and the second
% line gets the same number.
{ c''4( d''\<) d''(\! e''\>) | e''4\! \ottava 1 c'''( d''') \ottava 0 c'' | }

% A line that starts at a grace note and ends at the main note.
\score { { \grace d''8( c''1) | } }
