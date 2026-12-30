@echo off
rem ==========================================================================
rem Installs or updates the exporter:
rem
rem     install.bat [--scheme or --both] FOLDER
rem
rem This installs the Python version, the experimental Scheme version with
rem --scheme, or both.
rem
rem FOLDER is in LilyPond's include path.  The exporter goes in the folder
rem musicxml in it.  An older copy there is replaced.
rem ==========================================================================

setlocal

set "version=python"
set "folder=%~1"
if "%~1"=="--scheme" set "version=scheme"
if "%~1"=="--both" set "version=both"
if not "%version%"=="python" set "folder=%~2"

if "%folder%"=="" (
    echo Usage: install.bat [--scheme or --both] FOLDER
    echo Installs the exporter in FOLDER\musicxml, or updates it there.
    exit /b 2
)

set "source=%~dp0src"
for %%F in ("%folder%") do set "library=%%~fF"
set "target=%library%\musicxml"
set "new=%library%\musicxml.new"

rem Only a folder that has the exporter may be replaced.
if exist "%target%" if not exist "%target%\musicxml.ily" (
    echo install.bat: "%target%" is something else; nothing is changed
    exit /b 1
)
if exist "%new%" (
    echo install.bat: "%new%" is in the way; nothing is changed
    exit /b 1
)

rem The old copy goes only when the new one is complete.
rem The Scheme version also needs musicxml.ily, which starts it when the Python
rem version is not there.
xcopy "%source%\bin" "%new%\bin" /E /I /Q /Y >nul || goto failed
copy /Y "%source%\python\musicxml.ily" "%new%\" >nul || goto failed
if not "%version%"=="scheme" (
    xcopy "%source%\python" "%new%" /E /I /Q /Y >nul || goto failed
)
if not "%version%"=="python" (
    xcopy "%source%\scheme" "%new%" /E /I /Q /Y >nul || goto failed
)
if exist "%target%" rmdir /S /Q "%target%"
if exist "%target%" (
    echo install.bat: "%target%" cannot be replaced; is a file in use?
    echo The new copy is in "%new%".
    exit /b 1
)
move "%new%" "%target%" >nul || exit /b 1

echo The exporter is installed in "%target%"
echo To use the command ly2musicxml, add this folder to Path in the environment
echo variables, if it is not there yet:
echo.
echo     %target%\bin
exit /b 0

:failed
if exist "%new%" rmdir /S /Q "%new%"
echo install.bat: the files cannot be copied; nothing is changed
exit /b 1
