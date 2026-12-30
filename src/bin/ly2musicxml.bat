@echo off
rem ==========================================================================
rem Writes the MusicXML of LilyPond scores, and no PDF:
rem
rem     ly2musicxml [LilyPond options] score.ly ...
rem
rem This file must be in the folder bin of the exporter.
rem
rem It runs the lilypond of the PATH, or the one named in LILYPOND.
rem ==========================================================================

setlocal

set "help="
if "%~1"=="" set "help=2"
if "%~1"=="-h" set "help=0"
if "%~1"=="--help" set "help=0"

if defined help (
    echo Usage: ly2musicxml [LilyPond options] score.ly ...
    echo Writes score.musicxml, and no PDF.  All options go to LilyPond.
    exit /b %help%
)

if not defined LILYPOND set "LILYPOND=lilypond"

rem The folder of this file, with the slashes that LilyPond uses.
set "folder=%~dp0"
set "folder=%folder:\=/%"

rem LilyPond 2.24 cannot read a path with a space in include-settings, but it can
rem with -I.
"%LILYPOND%" -I "%folder%.." -dinclude-settings=musicxml.ily -dno-print-pages %*
exit /b %ERRORLEVEL%
