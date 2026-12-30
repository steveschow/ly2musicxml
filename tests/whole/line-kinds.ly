\version "2.24.0"
\include "musicxml.ily"

% Lines with a text in two voices that start together, one dashed and one from a
% crescendo: they are of one kind and differ, so each has its voice.  Bar 3: a
% pedal in color.
\score {
  \new Staff <<
    \new Voice {
      \override TextSpanner.bound-details.left.text = "rit."
      g''1\startTextSpan | g''2 g''\stopTextSpan | g''1
    }
    \new Voice {
      \crescTextCresc f'1\< | f'2 f'\! |
      \override Staff.SustainPedal.color = #red
      f'2\sustainOn f'\sustainOff |
    }
  >>
}
