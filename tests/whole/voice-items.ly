\version "2.24.0"
\include "musicxml.ily"

% Dynamics, hairpins, text with and without a line, and a segno on a note.  The
% second voice has only skips.
subP = #(make-dynamic-script
         (markup #:normal-text #:italic "sub." #:dynamic "p"))
\score {
  \new Staff <<
    \new Voice {
      c''4\sfz\segno c''\subP
      \once \override Hairpin.circled-tip = ##t c''\< c''\f |
      c''4\dim c'' c''\! c''^"solo" |
      \override TextSpanner.bound-details.left.text = \markup \italic "rit."
      \override TextSpanner.bound-details.right.text = "a tempo"
      \override TextSpanner.style = #'line
      c''2\startTextSpan c''\stopTextSpan |
      \override DynamicTextSpanner.style = #'none
      c''2\cresc c''\! |
      R1_"tacet" |
    }
    \new Voice { s2.\p\> s4\! }
  >>
}
