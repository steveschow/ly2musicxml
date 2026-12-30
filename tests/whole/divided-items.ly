\version "2.24.0"
\include "musicxml.ily"

% What is written on which piece of a divided note.  The half note of measures 1
% and 2 starts on the last quarter.  A slur from a grace note ends on its first
% piece, and another starts there.  Accent, arpeggio and syllable are on the
% first piece; staccato, tenuto, fermata and the start of the tie are on the
% last; notehead and tremolo on both.
\score {
  <<
    \new Staff \new Voice = "one" {
      r2. \grace d''8(
      <<
        { \once \override NoteHead.style = #'cross
          <c'' e''>2:16)(->-.--\fermata\arpeggio~ }
      >> |
      <c'' e''>4) r4 |
      r2 r4 r8 c''2\glissando d''8 r2 |
    }
    \new Lyrics \lyricsto "one" { oh __ }
  >>
}

% A rest of two measures has its fermata in the first measure, and a divided
% rest on its last piece.  A chord has its items on the first note only.
\score {
  { R1*2 | r2. r2\fermata r4 r2 | <c' e' g'>2-> r2 | }
}

% A grace note after a divided note.
\score {
  { r2. \afterGrace c''2 { d''16 } r2. | }
}
