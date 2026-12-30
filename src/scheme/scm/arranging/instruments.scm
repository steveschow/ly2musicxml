;;;; Finds the instruments of a part, and the changes between them.

(define-module (scm arranging instruments)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:export (find-instruments several-instruments? drums? instrument-number
            instrument-changes))

;; The instruments of a part, first the drums and then the others, in the order
;; of their first notes.  Written has each once, as it is written.  Numbers is
;; an alist from the instrument of a note to its number, from 1, and chords are
;; those that have notes, in the order of time.
(define-object instruments written numbers chords)

(define (note-chords part)
  (stable-sort
   (filter (lambda (chord) (pair? (chord-notes chord)))
           (append-map voice-chords
                       (append-map staff-voices (part-staves part))))
   (lambda (a b) (now<? (chord-now a) (chord-now b)))))

;; Returns an instrument in which values that are not set come from the part,
;; but for a drum only when it is the only instrument.  Defaults is the
;; instrument of the part.
(define (complete instrument defaults alone?)
  (if (and (instrument-drum instrument) (not alone?))
      instrument
      (set-fields instrument
                  ((instrument-export-name)
                   (or (instrument-export-name instrument)
                       (instrument-export-name defaults)))
                  ((instrument-sound)
                   (or (instrument-sound instrument)
                       (instrument-sound defaults))))))

;; Returns a drum without the values that another instrument has too, because
;; these do not name it.  Others are all instruments of the part.
(define (without-shared drum others warn)
  ;; Returns the value that value-of gives for the drum, or #f.
  (define (own-value value-of)
    (define value (value-of drum))
    (define sharing
      (filter (lambda (other)
                (and value
                     (not (equal? (instrument-name other)
                                  (instrument-name drum)))
                     (equal? (value-of other) value)))
              others))
    (if (any instrument-drum sharing)
        (warn (string-append "musicxmlInstrument and musicxmlSound cannot "
                             "name several drums")))
    (and (null? sharing) value))
  (set-fields drum
              ((instrument-export-name) (own-value instrument-export-name))
              ((instrument-sound) (own-value instrument-sound))))

;; Returns the instruments of a part.
(define (find-instruments part warn)
  (define chords (note-chords part))
  (define found
    (let ((found (delete-duplicates
                  (map note-instrument (append-map chord-notes chords)))))
      ;; Without notes there is still the instrument of the part.
      (if (null? found)
          (list (part-instrument part))
          (append (filter instrument-drum found)
                  (remove instrument-drum found)))))
  (define all
    (map (cut complete <> (part-instrument part) (= (length found) 1)) found))
  (define final
    (map (lambda (instrument)
           (if (instrument-drum instrument)
               (without-shared instrument all warn)
               instrument))
         all))
  (define written (delete-duplicates final))
  (define (number result)
    (1+ (list-index (cut equal? result <>) written)))
  (make-instruments written (map cons found (map number final)) chords))

;; Whether the notes must say which instrument plays them.
(define (several-instruments? instruments)
  (pair? (cdr (instruments-written instruments))))

;; Whether any of them is a drum.
(define (drums? instruments)
  (->bool (any instrument-drum (instruments-written instruments))))

;; Returns the number of the instrument of a note, from 1.
(define (instrument-number instruments note)
  (assoc-ref (instruments-numbers instruments) (note-instrument note)))

;; Returns a table of where the part goes to another instrument: the number of
;; the instrument by the chord at which it starts.
;;
;; That is where no note that starts or still sounds has the instrument that
;; was named last.  A part with drums only has no changes.
(define (instrument-changes instruments)
  (define result (make-hash-table))
  (define (number-of note)
    (instrument-number instruments note))
  (define (follow groups sounding named)
    (if (pair? groups)
        (let* ((starting (car groups))
               (time (chord-time (first starting)))
               (sounding
                (append starting
                        (filter (lambda (chord) (> (chord-end chord) time))
                                sounding)))
               (number (number-of (first (chord-notes (first starting))))))
          (if (any (lambda (note) (eqv? (number-of note) named))
                   (append-map chord-notes sounding))
              (follow (cdr groups) sounding named)
              (begin
                (if named (hashq-set! result (first starting) number))
                (follow (cdr groups) sounding number))))))
  (if (and (several-instruments? instruments)
           (not (every instrument-drum (instruments-written instruments))))
      (follow (runs (instruments-chords instruments) chord-now) '() #f))
  result)
