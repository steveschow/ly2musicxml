%% Exports each score as a MusicXML file, beside the PDF, with the Scheme
%% version of the exporter.  Include this file first; the options can be set
%% after it.

\version "2.24.0"

%% The modules are in the folder scm beside this file.  LilyPond forgets all
%% modules after each file on its command line, but Guile would not load these
%% again, so they are put back.  This is an expression of its own, because the
%% next one can only be read when the modules are there.
#(let ((root (resolve-module '() #f)))
   (if (not (module-ref-submodule root 'scm))
       (begin
         (set! %load-path
               (cons (dirname
                      (car (ly:input-file-line-char-column (*location*))))
                     %load-path))
         (resolve-interface '(scm report))
         (let ((modules (module-ref-submodule root 'scm)))
           (add-hook! (@@ (lily) after-session-hook)
                      (lambda ()
                        (module-define-submodule! root 'scm modules)))))))

#(if (not (defined? 'musicxmlBeams))
     (begin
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
                 (@ (scm report) options))
       ((@ (scm report) watch-books!))
       ;; The kinds of score are defined only inside a \layout block, and
       ;; LilyPond 2.24 does not have all of them.
       (ly:parser-include-string
        "\\layout {
           #(for-each
             (lambda (kind)
               (if (defined? kind)
                   (ly:parser-include-string
                    (format #f \"\\\\context { \\\\~a
                       \\\\consists #(@ (scm report) make-reporter) }\"
                            kind))))
             '(Score ChordGridScore StandaloneRhythmScore VaticanaScore))
         }")))
