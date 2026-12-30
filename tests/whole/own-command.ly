\version "2.24.0"
\include "musicxml.ily"

% A command that the score defines is run once for the PDF: the export must not
% run it before LilyPond has laid out the pages.
#(define runs 0)
#(define-markup-command (count-runs layout props) ()
   (set! runs (1+ runs))
   (interpret-markup layout props "counted"))
\paper {
  page-post-process =
  #(lambda (layout pages)
     (ly:warning "musicxml: the command has been run ~a times" runs))
}

{ c''1^\markup { "Is" \count-runs } }
