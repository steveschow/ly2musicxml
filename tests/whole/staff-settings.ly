\version "2.26.0"
\include "musicxml.ily"

% Transposition, clefs with octaves, compound time signatures, and lines that
% change, stop and start.
\score {
  \new Staff {
    \transposition bes, \clef "treble_8" \time #'((3 2) . 8)
    c'4. c'4 |
    \clef "bass^15" \time #'((3 . 8) (2 . 4)) c'4. c'2 |
    \time 1/4 \stopStaff c'4 |
    \once \override Staff.StaffSymbol.line-count = 1 \startStaff c'4 |
  }
}

% Cue notes with a clef of their own.
\score {
  \new Staff {
    c'2 \new CueVoice { \cueClef bass c4 c } | \cueClefUnset c'1
  }
}

% Other drawings of the usual clefs, and a dotted note as the beat.
\score {
  \new Staff {
    \time #'(2 . 8/3)
    \clef varC c'2. | \clef GG c'2. | \clef varpercussion c'2. |
    \clef tenorG c'2. |
  }
}
\score { \new TabStaff { \clef moderntab e1 } }
