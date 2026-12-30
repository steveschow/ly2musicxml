;;;; The elements and names for pitches, alterations and written values.

(define-module (scm writing pitches)
  #:use-module (scm model)
  #:export (type-name step-name accidental-name step-elements pitch-elements))

;; From a maxima, whose base-2 logarithm is -3.
(define type-names
  #("maxima" "long" "breve" "whole" "half" "quarter" "eighth" "16th" "32nd"
    "64th" "128th" "256th" "512th" "1024th"))

(define accidental-names
  '((-3/2 . "triple-flat") (-1 . "flat-flat") (-3/4 . "three-quarters-flat")
    (-1/2 . "flat") (-1/4 . "quarter-flat") (0 . "natural")
    (1/4 . "quarter-sharp") (1/2 . "sharp") (3/4 . "three-quarters-sharp")
    (1 . "double-sharp") (3/2 . "triple-sharp")))

;; Returns the name of a written value, without its dots, or #f for one that
;; has no name in MusicXML.
(define (type-name written)
  (define index (+ (written-log written) 3))
  (and (< -1 index (vector-length type-names))
       (vector-ref type-names index)))

;; Returns the letter of a step, which counts from C.
(define (step-name step)
  (string (string-ref "CDEFGAB" (floor-remainder step 7))))

;; Returns the name for an alteration in whole tones.
(define (accidental-name alteration)
  (or (assv-ref accidental-names alteration) "other"))

;; Returns the elements for a step and an alteration.  Prefix is that of the
;; names, as in <root-step>.
(define (step-elements step alteration prefix)
  `((,(symbol-append prefix 'step) ,(step-name step))
    ,(and (not (zero? alteration))
          `(,(symbol-append prefix 'alter) ,(* 2 alteration)))))

;; Returns the elements for a pitch.
(define* (pitch-elements pitch #:optional (prefix (string->symbol "")))
  (append (step-elements (pitch-step pitch) (pitch-alteration pitch) prefix)
          `((,(symbol-append prefix 'octave) ,(pitch-octave pitch)))))
