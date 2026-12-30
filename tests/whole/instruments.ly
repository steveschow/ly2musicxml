\version "2.24.0"
% The settings change within a staff: MIDI instrument, name and sound for the
% export, and the short name of the staff.  Two voices with their own MIDI
% instruments.  A setting after the first bar.
\include "musicxml.ily"

\score {
  <<
    \new Staff \with { instrumentName = "Fl." midiInstrument = "flute" } {
      c''2
      \set Staff.musicxmlInstrument = "Picc."
      \set Staff.musicxmlSound = "wind.flutes.flute.piccolo"
      \set Staff.shortInstrumentName = "Picc."
      d''2
      \set Staff.midiInstrument = "piccolo"
      e''1
    }
    \new Staff <<
      \new Voice { \set Voice.midiInstrument = "oboe" \voiceOne e''1 r }
      \new Voice { \set Voice.midiInstrument = "clarinet" \voiceTwo c''1 r }
    >>
    \new Staff { r1 \set Staff.midiInstrument = "violin" g'1 }
  >>
}
