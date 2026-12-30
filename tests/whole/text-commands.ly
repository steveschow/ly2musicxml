\version "2.26.0"
\include "musicxml.ily"

% Commands of the score itself: with strings, with a text of its own, and one
% that only draws.
#(define-markup-command (players layout props name top bottom)
   (string? string? string?)
   (interpret-markup layout props
     (markup #:concat (name " " #:column (top bottom)))))

#(define-markup-command (solo layout props text) (markup?)
   (interpret-markup layout props (markup #:bold text #:italic "solo")))

#(define-markup-command (black-box layout props size) (number?)
   (make-filled-box-stencil (cons 0 size) (cons 0 size)))

% Text commands that add signs of their own, print symbols, or print only a
% part of what they are given.
\score {
  {
    c''4^\markup \parenthesize "a"
    c''^\markup \fraction 3 4
    c''^\markup { \markletter #3 \markalphabet #3 }
    c''^\markup \tied-lyric #"a~b" |
    c''4^\markup { \accidental #1/2 \text-accidental #-1/2 \text-natural }
    c''^\markup { "x" \rest { 4. } }
    c''^\markup { \fermata \semiflat \semisharp }
    c''^\markup \parenthesize \flat |
    c''4^\markup { "a" \transparent "b" "c" }
    c''^\markup \footnote "a" "b"
    c''^\markup \with-outline "a" "b"
    c''^\markup \align-on-other #X #LEFT "a" #LEFT "b" |
    c''4^\markup \with-dimensions-from "a" "b"
    c''^\markup \italic \parenthesize "a"
    c''^\markup { \musicglyph "pedal.Ped" "x" \musicglyph "pedal.*" } r4 |
    c''4^\markup \players "Flute" "1" "2"
    c''^\markup \solo "a"
    c''^\markup { "a" \black-box #1 "b" } r4 |
  }
}
