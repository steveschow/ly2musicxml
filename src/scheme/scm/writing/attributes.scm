;;;; Makes the <attributes> of a measure from the settings of staves.

(define-module (scm writing attributes)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm arranging places)
  #:use-module (scm writing pitches)
  #:export (attributes-element))

;;; =======================================================================
;;; Keys
;;; =======================================================================

;; The steps in the order in which sharps are added to a key.
(define sharp-steps '(3 0 4 1 5 2 6))

;; Returns the alterations of an ordinary key, as an alist from the step.
;; Fifths is the number of sharps, or minus the number of flats.
(define (fifths-alterations fifths)
  (if (negative? fifths)
      (map (cut cons <> -1/2) (take (reverse sharp-steps) (- fifths)))
      (map (cut cons <> 1/2) (take sharp-steps fifths))))

;; Returns the elements for a key with only sharps or only flats in their usual
;; order, or #f.
(define (ordinary-key key)
  (define key-steps (key-alterations key))
  (define alterations
    (map (lambda (item) (cons (key-step-step item) (key-step-alteration item)))
         key-steps))
  (define count (length alterations))
  (define fifths
    (and (not (any key-step-octave key-steps))
         (< count 8)
         (find (lambda (fifths)
                 (define usual (fifths-alterations fifths))
                 (every (cut member <> usual) alterations))
               (list count (- count)))))
  ;; The place of the tonic in the circle of fifths, from C.
  (define tonic (key-tonic key))
  (define place
    (+ (list-ref '(0 2 4 -1 1 3 5) (first tonic)) (* 14 (second tonic))))
  (and fifths
       (= count (length (delete-duplicates alterations)))
       `((fifths ,fifths)
         ,(cond ((= place fifths) '(mode "major"))
                ((= place (+ fifths 3)) '(mode "minor"))
                (else #f)))))

;; Returns the elements for any other key: each step with its alteration, and
;; the octave for those that hold in one octave only.
(define (other-key key)
  (define key-steps (key-alterations key))
  (append
   (append-map (lambda (item)
                 `((key-step ,(step-name (key-step-step item)))
                   (key-alter ,(* 2 (key-step-alteration item)))))
               key-steps)
   (enumerate (lambda (number item)
                (and (key-step-octave item)
                     `(key-octave (@ (number ,number))
                                  ,(key-step-octave item))))
              key-steps 1)))

;;; =======================================================================
;;; The settings
;;; =======================================================================
;;;
;;; Each procedure gets the setting and the number of its staff, or #f.

(define (visibility setting)
  `(print-object ,(and (setting-hidden setting) "no")))

(define (key-element setting staff)
  (define key (setting-value setting))
  `(key (@ (number ,staff) (color ,(setting-color setting))
           ,(visibility setting))
        ,(or (ordinary-key key) (other-key key))))

;; The meters that LilyPond prints as a sign in its style C.
(define common-meters '((((4) 4) . "common") (((2) 2) . "cut")))

;; Returns the element for a time signature.  One without a fraction is that of
;; music without meter.
(define (meter-element setting staff)
  (define fractions (meter-fractions (setting-value setting)))
  (define symbol
    (case (meter-style (setting-value setting))
      ((single-number) "single-number")
      ((C) (and (= (length fractions) 1)
                (assoc-ref common-meters (first fractions))))
      (else #f)))
  (define (fraction-elements fraction)
    `((beats ,(string-join (map number->string (first fraction)) "+"))
      (beat-type ,(second fraction))))
  `(time (@ (number ,staff) (color ,(setting-color setting)) (symbol ,symbol)
            ,(visibility setting))
         ,(if (null? fractions)
              '(senza-misura)
              (append-map fraction-elements fractions))))

(define (clef-element setting staff)
  (define clef (clef->written (setting-value setting)))
  (define octaves (written-clef-octaves clef))
  `(clef (@ (number ,staff) (size ,(and (written-clef-cue clef) "cue"))
            (color ,(setting-color setting)) ,(visibility setting))
         (sign ,(written-clef-sign clef))
         ,(and (written-clef-line clef) `(line ,(written-clef-line clef)))
         ,(and (not (zero? octaves)) `(clef-octave-change ,octaves))))

;; Returns the element for the lines and strings of a staff.  LilyPond counts
;; strings from above, and MusicXML lines from below.
(define (form-element setting staff)
  (define form (setting-value setting))
  `(staff-details (@ (number ,staff) ,(visibility setting))
                  (staff-lines ,(form-lines form))
                  ,(enumerate (lambda (line pitch)
                                `(staff-tuning
                                  (@ (line ,line))
                                  ,(pitch-elements pitch 'tuning-)))
                              (reverse (form-tuning form)) 1)))

;; Returns the element for a transposition: whole octaves, and the rest.
(define (transposition-element setting staff)
  (define value (setting-value setting))
  (define steps (transposition-steps value))
  (define octaves (truncate-quotient steps 7))
  `(transpose (@ (number ,staff))
              (diatonic ,(- steps (* 7 octaves)))
              (chromatic ,(- (transposition-semitones value) (* 12 octaves)))
              ,(and (not (zero? octaves)) `(octave-change ,octaves))))

;; Returns the <attributes> for the settings at one time.  Entries are those
;; with the settings.  Divisions and staves are for the start of a part: the
;; divisions of a quarter note, or #f elsewhere, and the number of its staves.
(define* (attributes-element entries #:optional (divisions #f) (staves 1))
  (define (elements kind make-element)
    (filter-map (lambda (entry)
                  (define setting (entry-content entry))
                  (and (eq? (setting-kind setting) kind)
                       (make-element setting (entry-staff entry))))
                entries))
  `(attributes ,(and divisions `(divisions ,divisions))
               ,(elements 'key key-element)
               ,(elements 'meter meter-element)
               ,(and divisions (> staves 1) `(staves ,staves))
               ,(elements 'clef clef-element)
               ,(elements 'form form-element)
               ,(elements 'transposition transposition-element)))
