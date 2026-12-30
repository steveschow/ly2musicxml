%% Exports each score as a MusicXML file, beside the PDF.  Include this file
%% first; the options can be set after it.
%%
%% When only the Scheme version of the exporter is installed, that one is used.

\version "2.24.0"

#(let* ((folder (dirname (car (ly:input-file-line-char-column (*location*)))))
        (report (string-append folder "/report.scm")))
   (cond
    ((defined? 'musicxmlBeams))
    ((not (file-exists? report))
     (ly:parser-include-string
      (format #f "\\include \"~a/musicxml-scheme.ily\"" folder)))
    (else
     ;; Not use-modules: LilyPond forgets all modules after each file on its
     ;; command line, but Guile would not load this one again.
     (save-module-excursion
      (lambda ()
        (primitive-load report)))
     ;; LilyPond ignores these two properties of a staff.
     (for-each
      (lambda (name)
        (set-object-property! name 'translation-type? string?)
        (set-object-property! name 'translation-doc "for the export")
        (set! all-translation-properties
              (cons name all-translation-properties)))
      '(musicxmlInstrument musicxmlSound))
     (for-each (lambda (option)
                 (ly:parser-define! (car option) (cdr option)))
               (@ (report) options))
     ((@ (report) watch-books!))
     ;; The kinds of score are defined only inside a \layout block, and
     ;; LilyPond 2.24 does not have all of them.
     (ly:parser-include-string
      "\\layout {
         #(for-each
           (lambda (kind)
             (if (defined? kind)
                 (ly:parser-include-string
                  (format #f \"\\\\context { \\\\~a
                     \\\\consists #(@ (report) make-reporter) }\"
                          kind))))
           '(Score ChordGridScore StandaloneRhythmScore VaticanaScore))
       }"))))
