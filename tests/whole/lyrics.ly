\version "2.24.0"
\include "musicxml.ily"

% Two verses with hyphens, extenders, an elision, a style and a blank; the
% second extender has no other note, and the last one ends before a rest.
\score {
  <<
    \new Staff \new Voice = "tune" {
      c''4 d''( e'') f'' | g''( a'') r b''
    }
    \new Lyrics \lyricsto "tune" {
      \set stanza = "1." Sing -- ing __ ri~e __ \markup \italic "la" __ "a b"
    }
    \new Lyrics \lyricsto "tune" { \set stanza = "2." _ no -- vem -- ber }
  >>
}

% Lines above and below a staff, two lines one after the other, a line that
% belongs to a staff, and one with its own rhythm and a syllable without note; a
% syllable of which only a part is bold.
\score {
  <<
    \new Lyrics = "above"
    \new Staff <<
      \new Voice = "high" { \voiceOne c''2 d'' | e''1 }
      \new Voice = "low" { \voiceTwo c'2 d' | e'1 }
    >>
    \context Lyrics = "above" \lyricsto "high" { \markup \concat { hi \bold gh } up there }
    \new Lyrics \lyricsto "low" { low down }
    \new Lyrics \with { associatedVoice = "low" } \lyricmode { \skip 1 last1 }
    \new Staff { a'2 b' | c''1 } \addlyrics { one two three }
    \new Lyrics \lyricmode { own2. time4 now1 }
  >>
}
