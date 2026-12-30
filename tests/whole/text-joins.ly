\version "2.24.0"
\include "musicxml.ily"

% The space or line break after a dynamic, a symbol and a tempo belongs to the
% text that follows.  Commands that join words, and one that prints its last
% argument.  A command that ends bold, which has another name in LilyPond 2.24.
% A symbol has only the box of its text.  A frame can be oval.  The number of a
% tempo is rounded.
normalWeight =
#(define-scheme-function (text) (markup?)
   (if (defined? 'make-normal-weight-markup)
       (make-normal-weight-markup text)
       (make-medium-markup text)))

\score {
  {
    \label #'here
    \tempo 256 = 77
    c''4^\markup \column { \dynamic "f" "two" }
    c''^\markup { "x" \dynamic "p" }
    c''^\markup \column { \flat "low" }
    c''^\markup \column { \note { 4 } #UP "beat" } |
    c''4^\markup \justify-line { "a" "b" }
    c''^\markup \override #'(line-width . 60) \wordwrap-string "one   two three"
    c''^\markup \override #'(line-width . 60) \justify-string "four   five"
    c''^\markup \page-ref #'here "00" "?" |
    c''2^\markup \bold { "a" \normalWeight "b" "c" }
    c''^\markup \bold \italic \box \flat |
    c''2^\markup \oval "in"
    c''^\markup \column { \line { \note { 4 } #UP "= 96" } "slow" } |
  }
}
