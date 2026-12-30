\version "2.24.0"
\include "musicxml.ily"

% Errors in the exporter itself.  No music is known to cause one, so this
% damages a property of the event of one note, once LilyPond has got the event.
% The exporter gets the damaged value.
#(define ((damage time name value) context)
   (make-engraver
    (listeners
     ((note-event engraver event)
      (if (equal? (ly:context-current-moment context) time)
          (ly:event-set-property! event name value))))))

music = { c''1 | c''4 d'' e'' f'' | c''1 }

% Without a length, the note in the second measure cannot be read.  Only that
% note is left out.
\new Staff \with { instrumentName = "Violin I" } {
  \new Voice \with {
    \consists #(damage (ly:make-moment 5/4) 'length "none")
  } \music
}

% Without a pitch, the note can be read, but its measure cannot be written.
% There is no file.
\new Staff \with { instrumentName = "Violin I" } {
  \new Voice \with {
    \consists #(damage (ly:make-moment 5/4) 'pitch "none")
  } \music
}

% The same in a part without a name.
<<
  \new Staff \music
  \new Staff {
    \new Voice \with {
      \consists #(damage (ly:make-moment 0) 'pitch "none")
    } \music
  }
>>
