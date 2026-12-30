\version "2.24.0"
\include "musicxml.ily"

% Nested tuplets, one with its bracket forced and one without a number; grace
% notes with and without a stroke; a voice that goes to the other staff.
\score {
  \new PianoStaff <<
    \new Staff = "up" {
      \tuplet 3/2 { c''8 d'' \once \omit TupletNumber
                    \tuplet 5/4 { e''32 f'' g'' f'' e'' } }
      \once \override TupletBracket.bracket-visibility = ##t
      \tuplet 6/4 { c''8 r r r r c'' }
      \slashedGrace d''8 c''4 |
      \grace { d''16 e'' } c''2 \change Staff = "down" c'2
    }
    \new Staff = "down" { s1 s1 }
  >>
}
