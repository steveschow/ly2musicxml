\version "2.24.0"
\include "musicxml.ily"
\include "breaks-options.ily"

% LilyPond has to choose the breaks: two systems, each on a page of its own.
% The function of the score must still run.
\paper {
  indent = 0
  system-count = 2
  max-systems-per-page = 1
  page-post-process =
  #(lambda (layout pages)
     (ly:warning "musicxml: the function of the score sees ~a pages"
                 (length pages)))
}

{ c''1 c''1 c''1 c''1 }
