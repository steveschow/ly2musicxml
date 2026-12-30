\version "2.26.0"
\include "musicxml.ily"

% What LilyPond can print and MusicXML has no form for.  Each kind gives one
% warning, and the notes are still in the model.
\score {
  <<
    \new Staff \with {
      \consists Ambitus_engraver
      \consists Balloon_engraver
      \consists Custos_engraver
      \consists Horizontal_bracket_engraver
      \consists Measure_counter_engraver
      \consists Measure_spanner_engraver
    } \new Voice \with {
      \consists Duration_line_engraver
      \consists Ligature_bracket_engraver
    } {
      \startMeasureCount \startMeasureSpanner
      cis'4\startGroup d''\stopGroup \[ e' f' \] |
      \stopMeasureCount \stopMeasureSpanner
      \balloonGrobText #'NoteHead #'(1 . 1) \markup "x" c'1 |
      \footnote #'(1 . 1) "foot" c'4 c'\glide-1 c'-1 c'\- |
      \startOptionalMaterial c'1 \stopOptionalMaterial |
      \staffHighlight "lightsteelblue" c'1 \stopStaffHighlight |
      \set countPercentRepeats = ##t
      \repeat percent 3 { c'1 } |
    }
    \addlyrics { a4 \vowelTransition b }
    \new FiguredBass \figuremode { \repeat percent 2 { <6>1 } }
  >>
}

% Note names, and a line that follows a voice.
\score {
  <<
    \new NoteNames { c'1 }
    \new PianoStaff <<
      \new Staff = "up" { \showStaffSwitch c'2 \change Staff = "down" c' }
      \new Staff = "down" { s1 }
    >>
  >>
}
