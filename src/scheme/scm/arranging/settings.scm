;;;; Puts the settings of the staves of a part in place: clefs, keys, meters,
;;;; transpositions and lines.

(define-module (scm arranging settings)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm arranging pieces)
  #:use-module (scm arranging places)
  #:export (place-settings!))

;; Settings that are written once when all staves agree, and the others.
(define shared-kinds '(key meter transposition))
(define own-kinds '(clef form))

;; Whether a program that reads the file assumes a setting when the file has
;; none.
(define (assumed? setting)
  (define value (setting-value setting))
  (case (setting-kind setting)
    ((transposition)
     (and (zero? (transposition-steps value))
          (zero? (transposition-semitones value))))
    ((form)
     (and (= (form-lines value) 5) (null? (form-tuning value))
          (not (setting-hidden setting))))
    (else #f)))

;; Whether two staves can share a setting.  Either can be #f.
(define (same-setting? a b)
  (if (and a b)
      (every (lambda (field) (equal? (field a) (field b)))
             (list setting-value setting-hidden setting-color))
      (eq? a b)))

;; Returns the settings of a kind, as pairs of a setting and the number of its
;; staff.  It is #f for one that holds for all staves.  When one staff of
;; several changes a setting, and all agree after that, it is written for all.
(define (part-settings staves kind)
  (define settings
    (map (lambda (staff)
           (filter (lambda (setting) (eq? (setting-kind setting) kind))
                   (staff-settings staff)))
         staves))
  ;; For each staff, a table of its settings by their time.
  (define changes
    (map (lambda (settings)
           (define table (make-hash-table))
           (for-each (lambda (setting)
                       (hash-set! table (setting-now setting) setting))
                     settings)
           table)
         settings))
  (define nows
    (map first
         (runs (sort (map setting-now (concatenate settings)) now<?)
               identity)))
  (define shared? (memq kind shared-kinds))
  (define (changed now before current)
    (if (and shared?
             (every (cut same-setting? <> (first current)) current))
        (list (cons (set-fields (first current) ((setting-now) now)) #f))
        (filter-map (lambda (number setting last-setting)
                      (and setting (not (eq? setting last-setting))
                           (cons setting number)))
                    (iota (length staves) 1) current before)))
  (let loop ((nows nows) (before (map (const #f) staves)) (result '()))
    (if (null? nows)
        (concatenate (reverse result))
        (let ((current (map (cut hash-ref <> (car nows) <>) changes before)))
          (loop (cdr nows) current
                (cons (changed (car nows) before current) result))))))

;; Puts the settings of all staves in place.
;;
;; They stand at the start of a measure, or before everything of their staff at
;; their time but the ends of lines.  A clef can also stand among grace notes,
;; which must be in place already.  At the end of the score a setting counts
;; only for grace notes there.
(define (place-settings! places staves)
  (define measures (places-measures places))
  (define (place! setting number)
    (define staff (or number 1))
    (define now (setting-now setting))
    (define time (now-time now))
    (if (not (or (and (>= time (last-end measures))
                      (not (grace-notes? places staff time)))
                 (and (zero? time) (assumed? setting))))
        (put! places
              (cond ((> (now-grace now) before-grace)
                     (grace-layer places staff time))
                    ((measure-starts? measures time) start-layer)
                    (else (staff-layer staff)))
              time setting
              #:staff number #:grace (now-grace now) #:rank setting-rank)))
  (for-each (lambda (kind)
              (for-each (lambda (row) (place! (car row) (cdr row)))
                        (part-settings staves kind)))
            (append shared-kinds own-kinds)))
