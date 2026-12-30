\version "2.24.0"
% The command ly2musicxml exports this score, which does not include the
% exporter.  The variable comes from a file that only the option -I finds.

\include "ly2musicxml-part.ily"

\score { \new Staff \part }
