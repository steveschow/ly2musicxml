\version "2.26.0"
% Music without a time signature, after a bar in 4/4.
\include "musicxml.ily"

\score {
  { c''1 \set Timing.timeSignature = ##f d''1 }
  \layout { }
}

% A pedal mark for the organ that has no element of its own.
\score {
  { c''1\heelcircle }
  \layout { }
}
