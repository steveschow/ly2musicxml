\version "2.24.0"
\include "musicxml.ily"

% Shape notes, and mensural styles, which are a diamond except for a breve.
styled =
#(define-music-function (style music) (symbol? ly:music?)
   #{ \once \override NoteHead.style = #style #music #})
{
  \styled sol g''8 \styled solFunk g'' \styled doWalker c'' \styled reFunk d''
  \styled miMirror e'' \styled faThin f'' \styled la a'' \styled baroque b'' |
  \styled mensural c''1 | \time 4/2 \styled petrucci c''\breve |
  c''2\harmonic \xNotesOn c''4 \xNotesOff \parenthesize c''4 c''1 |
}
