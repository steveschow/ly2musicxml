\version "2.24.0"
\include "musicxml.ily"

% Colors as names, as numbers and as text; one is half transparent.  Other
% changes of appearance are not in the model and give no warning.
\score {
  <<
    \new Staff {
      \override Staff.Clef.color = #red
      \key d \major
      \once \override Voice.NoteHead.color = #(rgb-color 0 0.2 1)
      c''4-\tweak color "#0a141e" ->
      <c'' \tweak color #blue \tweak font-size 3 e''>
      \once \override Rest.color = #'(1 0 0 0.5) r
      \once \override Accidental.color = #green
      \once \override Slur.color = #red
      \once \override Slur.thickness = 3
      cis''8( d'') |
      \once \override DynamicText.color = #red
      \once \override Staff.OttavaBracket.color = #blue
      \once \override Staff.BarLine.color = #green
      \ottava 1 c''1\p \ottava 0 |
      \once \override Staff.KeySignature.color = #blue
      \key c \major c''1 |
    }
    \addlyrics { \once \override LyricText.color = #red one }
    \new FiguredBass \figuremode {
      \once \override BassFigure.color = #blue <6>1
    }
  >>
}

% The color of an ending.
\score {
  {
    \override Score.VoltaBracket.color = #red
    \repeat volta 2 { c''1 } \alternative { d''1 e''1 }
  }
}
