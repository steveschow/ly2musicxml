\version "2.24.0"
\include "musicxml.ily"

% Without an option: only the stem directions that the score sets, by the two
% voices in measure 1, by \stemUp in measure 2 and by \stemDown on the last
% grace note.  LilyPond chooses the others, also that of the first grace note.
{
  \time 2/4
  << { c''8 d'' e''4 } \\ { c'4 d' } >>
  f'4 \stemUp d''
  \stemNeutral \grace e''8 d''4 \grace { \stemDown e''8 \stemNeutral } f'4
}
