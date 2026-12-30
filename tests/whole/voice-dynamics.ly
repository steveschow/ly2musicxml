\version "2.24.0"
\include "musicxml.ily"

% Dynamics of several voices.  Bar 1: different ones at the same time.  Bar 2:
% the same ones.  Bar 3: a third voice has a different one.  Bar 4: different
% ones at different times.  The lower staff has the same dynamic as a voice of
% the upper one.
\score {
  \new PianoStaff <<
    \new Staff <<
      \new Voice { e''1\p | e''\p | e''\p | e''\p }
      \new Voice { f'1\ff | f'\p | f'\p | f'2 f'\ff }
      \new Voice { s1*2 | c''1\ff | s1 }
    >>
    \new Staff { f'1\p | f' | f' | f' }
  >>
}

% The same bars 1 to 3 for drums.
\score {
  \new DrumStaff <<
    \new DrumVoice \drummode { hh1\p | hh\p | hh\p }
    \new DrumVoice \drummode { bd1\ff | bd\p | bd\p }
    \new DrumVoice \drummode { s1*2 | sn1\ff }
  >>
}

% A dynamic that MusicXML has no element for, and one with words.
sfffz = #(make-dynamic-script "sfffz")
subito = \markup { \italic "sub." \dynamic p }
\score {
  { c''4\sfffz c''\ppppp c''-\subito c''\f }
}
