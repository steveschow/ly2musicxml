\version "2.24.0"
\include "musicxml.ily"

% The heights of directions.  The score sets each of them, so that they do not
% depend on the layout: a Y-offset is the distance from the middle of the staff
% in spaces between staff lines, and the top line of five is at 2.
\score {
  <<
    \new Staff {
      % Written from the staff outward, not in the order of the code: 30, 60
      % and 100.  The speed that stands only in the text is also for playing.
      \once \override Score.MetronomeMark.outside-staff-priority = ##f
      \once \override Score.MetronomeMark.Y-offset = 12
      \tempo \markup { Free \smaller \note {4} #UP = 129.45 }
      c''1-\tweak outside-staff-priority ##f -\tweak Y-offset 8 ^"far"
         -\tweak outside-staff-priority ##f -\tweak Y-offset 5 ^"near" |

      % Below the staff: -65 and -95.  An extra-offset does not count.
      c''1-\tweak outside-staff-priority ##f -\tweak Y-offset -7.5 _"far"
         -\tweak outside-staff-priority ##f -\tweak Y-offset -4.5
         -\tweak extra-offset #'(0 . 9) _"near" |

      % A line has a height only at its start: -80.
      \once \override DynamicLineSpanner.outside-staff-priority = ##f
      \once \override DynamicLineSpanner.Y-offset = -6
      \once \override Hairpin.Y-offset = 0
      c''2\< c''\! |
    }
    \new Staff \with { \override StaffSymbol.line-count = 1 } {
      % The only line of this staff is in its middle: 45.25 becomes 45.3.
      \clef percussion
      c'1-\tweak outside-staff-priority ##f -\tweak Y-offset 4.525 ^"one line" |
      c'1 | c'1 |
    }
  >>
}

% The other marks and lines on one staff.  A dynamic, a pedal and a text with a
% line stand on a line of their own, whose distance counts too.
\score {
  \new Staff \with {
    \override DynamicLineSpanner.outside-staff-priority = ##f
    \override TextSpanner.outside-staff-priority = ##f
    \override OttavaBracket.outside-staff-priority = ##f
    \override SustainPedalLineSpanner.outside-staff-priority = ##f
    \override SostenutoPedalLineSpanner.outside-staff-priority = ##f
    \override UnaCordaPedalLineSpanner.outside-staff-priority = ##f
    pedalSostenutoStyle = #'bracket
  } {
    % -75, because -5 and -0.5 are added.
    \once \override DynamicLineSpanner.Y-offset = -5
    \once \override DynamicText.Y-offset = -0.5
    c''1\f |

    % A rehearsal mark at 70, a segno at 60 and a coda sign at 80.
    \once \override Score.RehearsalMark.outside-staff-priority = ##f
    \once \override Score.RehearsalMark.Y-offset = 9
    \mark \default c''1 |
    \once \override Score.SegnoMark.outside-staff-priority = ##f
    \once \override Score.SegnoMark.Y-offset = 8
    \segnoMark 1 c''1 |
    \once \override Score.CodaMark.outside-staff-priority = ##f
    \once \override Score.CodaMark.Y-offset = 10
    \codaMark 1 c''1 |

    % Texts with a line: the text and the line both at -80, then both at 30.
    \once \override DynamicLineSpanner.Y-offset = -6
    \once \override DynamicTextSpanner.Y-offset = 0
    c''2\cresc c''\! |
    \once \override TextSpanner.Y-offset = 5
    \once \override TextSpanner.bound-details.left.text = "rit."
    c''2\startTextSpan c''\stopTextSpan |

    % Pedals: a sign at -90, a line at -100 and words at -110.
    \once \override Staff.SustainPedalLineSpanner.Y-offset = -7
    \once \override Staff.SustainPedal.Y-offset = 0
    c''2\sustainOn c''\sustainOff |
    \once \override Staff.SostenutoPedalLineSpanner.Y-offset = -8
    \once \override Staff.PianoPedalBracket.Y-offset = 0
    c''2\sostenutoOn c''\sostenutoOff |
    \once \override Staff.UnaCordaPedalLineSpanner.Y-offset = -9
    \once \override Staff.UnaCordaPedal.Y-offset = 0
    c''1\unaCorda |

    % An octave line in two systems: 40, not the 70 of its second piece.
    \once \alterBroken Y-offset #'(6 9) Staff.OttavaBracket
    \ottava #1 c'''1 | \break
    c'''1 | \ottava #0
    c''1 |
  }
}

% The first staff is not there in the second system.  There the mark has its
% height above the second staff, whose only line is in its middle: 90, not 70.
\score {
  <<
    \new Staff {
      \override Score.RehearsalMark.outside-staff-priority = ##f
      \override Score.RehearsalMark.Y-offset = 9
      \mark \default c''1 | \break
      \mark \default R1 |
    }
    \new Staff \with { \override StaffSymbol.line-count = 1 } {
      \clef percussion c'1 | c'1 |
    }
  >>
  \layout { \context { \Staff \RemoveEmptyStaves } }
}
