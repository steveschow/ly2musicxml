\version "2.24.0"
\include "musicxml.ily"

% Accidentals in parentheses and in quarter tones.  One that belongs to a
% divided note is on the first piece.
\score {
  { cis''!4 cis''? <eeseh'' ceh''>2 | r2. fis''2~ fis''2. | }
}

% What is not printed: a time signature, notes and rests.
\score {
  \new Staff {
    \once \omit Staff.TimeSignature
    c''4 \hide NoteHead \hide Stem c'' \undo \hide NoteHead \undo \hide Stem
    \once \hide Rest r4 s4 |
  }
}

% A note on the other staff keeps the number of its voice.
\score {
  \new PianoStaff <<
    \new Staff = "up" { c''1 | c''1 }
    \new Staff = "down" { \clef bass c1 | \change Staff = "up" c'1 }
  >>
}
