\version "2.26.0"
\include "musicxml.ily"

% More of what MusicXML has no form for: early music, chord grids, and lines
% between staves.  Each kind gives one warning in each score.
\score {
  \new VaticanaScore <<
    \new VaticanaStaff \new VaticanaVoice {
      \[ c'4 \~ d' \] \[ e'\episemInitium f'\episemFinis \] \divisioMinima
      \repeat volta 2 { g'4 }
    }
  >>
}

\score {
  \new KievanStaff \new KievanVoice { \cadenzaOn \[ c'4 d' \] }
}

\score {
  \new MensuralStaff \new MensuralVoice {
    \repeat volta 2 { \[ c'\breve d' \] }
  }
}

\score { \new ChordGridScore \new ChordGrid \chordmode { c1 } }

\score {
  \new StaffGroup \with { \consists Grid_line_span_engraver } <<
    \new Staff \with {
      \consists Measure_grouping_engraver
      \consists Grid_point_engraver
      gridInterval = #1/4
    } {
      \time 3,2 5/8 \approximatePitch c'8 c'2 |
      \set countPercentRepeats = ##t
      \repeat percent 3 { c'8 c'2 | c'8 c'2 }
    }
    \new Staff \with {
      \consists Grid_point_engraver
      gridInterval = #1/4
    } { c'8 c'2 }
  >>
}

% A passage that LilyPond leaves out: its notes and settings remain.
\score {
  {
    c'1 \set Score.skipTypesetting = ##t \key g \major d'2-. d'2
    \set Score.skipTypesetting = ##f e'1
  }
}

% The number of repeats after a line of lyrics.
\score {
  <<
    \new Staff { \repeat volta 2 { c'1 } }
    \new GregorianTranscriptionLyrics \lyricmode { \repeat volta 2 { la1 } }
  >>
}
