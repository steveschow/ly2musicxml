\version "2.24.0"
\include "musicxml.ily"

% A breve is a tied note in each of two bars.  A whole note on the fourth eighth
% is a half and an eighth, tied to a dotted quarter in the next bar.  A half
% note scaled by 2/3 that crosses the bar line has a last piece without a
% written value.  A rest is divided without ties.
{
  c'\breve | r4. d'1 r2 r8 | r2 r4 e'2*2/3 r1*2/3 r4 | r2. r2 r2. |
}
