\version "2.24.0"
\include "musicxml.ily"

% Characters that XML does not allow: codes 1 and 27.
#(define bad (string #\a (integer->char 1) #\b (integer->char 27) #\c))
\header { title = #bad }
\score {
  { c'1^#bad }
}
