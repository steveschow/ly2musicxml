\version "2.24.0"
\include "musicxml.ily"

% Signs of every kind, an empty figure, brackets around all and around some of
% the figures, and a figure that is a text.
\score {
  <<
    \new Staff { \clef bass c1 c1 }
    \new FiguredBass \figuremode {
      \set figuredBassAlterationDirection = #RIGHT
      <6+ 4->4 <_ 3>2 <_+>4 |
      <[6 4]>4 <[7] 5\\>4 <6/ 5\+>4 r8 <6!\+ \markup \italic "x">8 |
    }
  >>
}

% Extender lines, and figures in the staff itself.
\score {
  \new Staff <<
    \new Voice { \clef bass c1 }
    \figures {
      \bassFigureExtendersOn <6 4>4 <6 3>4 <6 3>4 <5>4
    }
  >>
}

% Figures that are all empty are left out.
\score {
  \new Staff << { \clef bass c1 } \figures { <_ _>2 <6>4 <_>4 } >>
}
