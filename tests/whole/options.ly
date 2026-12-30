\version "2.24.0"
\include "musicxml.ily"

% A value that an option cannot have; the beam is exported as by default.
% Breaks are not exported by default, and so do not divide a measure.
musicxmlBeams = #'some
\include "musicxml.ily"

{ \time 1/4 c'8 d' \break c'8 \bar "" \break d' }
