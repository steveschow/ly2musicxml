\version "2.24.0"
\include "musicxml.ily"
musicxmlPageSize = ##t

% The places of the titles on a page whose size is in the file.  All fields that
% have a place, but no subtitle: the third title and the instrument take its
% place, without a standard type.  The dedication has no place.  The empty meter
% is left out.
#(set-global-staff-size 16)
\paper {
  #(set-paper-size "a5")
  left-margin = 12\mm
  right-margin = 10\mm
  top-margin = 8\mm
  bottom-margin = 9\mm
}
\header {
  dedication = "Dedication"
  title = "Title"
  subsubtitle = "Third title"
  instrument = "Flute"
  poet = "Poet"
  lyricist = "Lyricist"
  meter = ""
  composer = "Composer"
  arranger = "Arranger"
  copyright = "Copyright"
}
\score { { \time 1/4 c'4 } }

% Only a piece: a title without a standard type, at the top on the left.
\bookpart {
  \header {
    dedication = ##f title = ##f subsubtitle = ##f instrument = ##f poet = ##f
    lyricist = ##f meter = ##f composer = ##f arranger = ##f copyright = ##f
  }
  \score { { \time 1/4 c'4 } \header { piece = "Piece" } }
}
