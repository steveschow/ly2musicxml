;;;; Takes the report of each score through the stages, and writes its file.

(define-module (scm export)
  #:use-module (srfi srfi-1)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm facts)
  #:use-module (scm options)
  #:use-module (scm warnings)
  #:use-module (scm reading build)
  #:use-module (scm arranging arrange)
  #:use-module (scm writing score)
  #:use-module (scm writing xml)
  #:export (export-scores))

;; Returns the breaks of a kind that an option wants.  Chosen are the times
;; that LilyPond found.  Arranged? says whether it has arranged the pages;
;; otherwise it has chosen no breaks.
(define (chosen-breaks items kind option chosen arranged?)
  (cond ((eq? option 'none) '())
        ((or (eq? option 'written) (not arranged?)) (items-of items kind))
        (else (map (lambda (time) (build-item kind (cons time 0))) chosen))))

;; Returns the text of the file for the report of a score, or "" when it has no
;; file.
(define (score-text report warn)
  (define head (score-report-head report))
  (define (convert)
    (define options (checked-options (assq-ref head 'options) warn))
    (define (option name)
      (assq-ref options name))
    (define score (read-score report options warn))
    (define items (score-items score))
    (define arranged? (pair? (score-report-systems report)))
    (define breaks
      (append (chosen-breaks items 'line-break (option 'musicxmlLineBreaks)
                             (score-report-systems report) arranged?)
              (chosen-breaks items 'page-break (option 'musicxmlPageBreaks)
                             (score-report-pages report) arranged?)))
    (define (write-score)
      (define result
        (set-fields score
                    ((score-items)
                     (append (items-without items 'line-break 'page-break)
                             breaks))))
      (document-text
       (score-element (arrange result warn)
                      (string-append "LilyPond " (assq-ref head 'version))
                      options warn)))
    (if (null? (score-parts score))
        (begin (warn "a score without staves is not exported") "")
        (write-score)))
  (cond
   ((not (assq-ref head 'text)) (convert))
   ;; The command for a rhythm in a text also makes a score, but that is only a
   ;; sign.
   ((equal? (->text (assq-ref head 'type)) "StandaloneRhythmScore") "")
   (else (warn "a score inside a text is not exported") "")))

;; Writes a file.  The text is complete, so an error before leaves no part of a
;; file.
(define (write-file name text warn)
  (catch 'system-error
    (lambda ()
      (call-with-output-file name
        (lambda (port)
          (set-port-encoding! port "UTF-8")
          (display text port))))
    (lambda details
      (warn (format #f "~a was not written: ~a" (basename name)
                    (strerror (system-error-errno details)))))))

;; How many files have been written for each name of a book.
(define file-counts (make-hash-table))

;; Exports all scores of a book.  Name is that for the files, without an
;; extension, and warn gets the text of each warning.
(define (export-scores reports name warn)
  (define (export report)
    (define give-warning (make-warner warn))
    (define count (1+ (hash-ref file-counts name 0)))
    (define file
      (format #f "~a~a.musicxml" name
              (if (= count 1) "" (format #f "-~a" count))))
    (define text
      (attempt give-warning "a score is not exported" score-text report
               give-warning))
    ;; A score without a file uses no number, but one that fails does.
    (if (not (equal? text ""))
        (hash-set! file-counts name count))
    (if (and text (not (string-null? text)))
        (write-file file text give-warning)))
  (for-each export reports))
