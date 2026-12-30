\version "2.24.0"
\include "musicxml.ily"

% The number of slashes comes from the flags of the notes, rests and skips.
% Bar 1: dotted, so the values differ; a tuplet of equal notes.  Bar 2: a skip
% as long as the note, and one of another length.  Bar 3: sixteenths; a tuplet
% beside an eighth.
\score {
  {
    \repeat percent 2 { c''8. d''16 }
    \repeat percent 2 { \tuplet 3/2 { c''8 d'' e'' } } |
    \repeat percent 2 { c''8 s8 } \repeat percent 2 { c''8 s16 d'' } |
    \repeat percent 2 { c''16 d'' e'' f'' }
    \repeat percent 2 { c''8 \tuplet 3/2 { d''16 e'' f'' } } |
    c''1 |
  }
}
