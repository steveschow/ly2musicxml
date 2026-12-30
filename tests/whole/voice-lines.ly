\version "2.24.0"
\include "musicxml.ily"

% Hairpins and texts of two voices.  Bar 1: the same in both.  Bar 2: hairpins
% that start together and end at different times, and different texts.  Bar 3:
% one voice has two texts, one of them also in the other voice.  Bar 4: a
% hairpin in one voice.
\score {
  \new Staff <<
    \new Voice {
      g''2\<^"pizz." g''\! | g''2\<^"pizz." g''\! |
      g''1^"arco"^"dolce" | g''2\< g''\!
    }
    \new Voice {
      f'2\<_"pizz." f'\! | f'2\<_"arco" f'4 f'\! | f'1_"arco" | f'1
    }
  >>
}

% Cue notes with the same dynamic as the player.
\score {
  \new Staff << \new Voice { c''1\p } \new CueVoice { c'1\p } >>
}
