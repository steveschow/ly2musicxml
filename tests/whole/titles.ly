\version "2.24.0"
\include "musicxml.ily"
\include "musicxml.ily"

% The first score has a piece and a composer of its own.  The second is in a
% \bookpart with a title of its own, and its lyricist is also the poet; its
% dedication has no words.  The sign in the piece of the first is left out.
% Text between scores is not written.  A score with only \midi has a header
% too, but no file.  Including the exporter twice must change nothing.
\header {
  title = \markup \column { \bold "Book" "title" }
  subtitle = \markup \concat { "in B" \flat }
  composer = "Composer"
  poet = "Poet"
  opus = "Op. 1"
  instrument = "Flute"
}

\markup { "Text between the scores" \score { { c'4 } \layout { } } }

\score {
  { \time 1/4 c'4 }
  \header {
    piece = \markup { "First" \musicglyph "scripts.coda" }
    composer = "Another" lyricist = "Lyricist"
  }
}

\score { { c'4 } \header { piece = "No file" } \midi { } }

\bookpart {
  \header {
    title = "Part title"
    lyricist = "Poet"
    dedication = \markup \draw-line #'(1 . 0)
  }
  \score { { \time 1/4 c'4 } \header { piece = "Second" } }
}
