\version "2.26.0"
\include "musicxml.ily"

% Every mark that has an element in MusicXML, and those without an element of their own.
{
  c''4\fermata c''\shortfermata c''\veryshortfermata c''\longfermata |
  c''4\verylongfermata c''\henzeshortfermata c''\henzelongfermata c''\trill |
  c''4\turn c''\reverseturn c''\haydnturn c''\prall |
  c''4\mordent c''\prallprall c''\slashturn c''\prallmordent |
  c''4\upprall c''\upbow c''\downbow c''\flageolet |
  c''4\open c''\stopped c''\snappizzicato c''\thumb |
  c''4\lheel c''\rheel c''\ltoe c''\rtoe |
  c''4\halfopen c''-> c''-. c''-- |
  c''4-! c''-^ c''-_ c''\espressivo |
  c''4\signumcongruentiae c''\downprall c''\upmordent c''\lineprall |
}
