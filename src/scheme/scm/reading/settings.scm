;;;; Reads the clefs, keys, time signatures and other settings of the staves.

(define-module (scm reading settings)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm model)
  #:use-module (scm facts)
  #:use-module (scm reading state)
  #:export (line-count read-settings!))

;; The sign of a clef by its glyph.  Other glyphs are not exported.
(define clef-signs
  '(("clefs.G" . G) ("clefs.GG" . G) ("clefs.tenorG" . G)
    ("clefs.F" . F) ("clefs.C" . C) ("clefs.varC" . C)
    ("clefs.percussion" . percussion) ("clefs.varpercussion" . percussion)
    ("clefs.tab" . TAB) ("markup.moderntab" . TAB)))

;;; =======================================================================
;;; Values
;;; =======================================================================

;; Returns the number of lines of a staff.  Context is the staff, or a voice in
;; it.
(define (line-count context)
  ;; LilyPond has a function here unless the score sets a list.
  (define positions (get-items context 'StaffSymbol.line-positions))
  (define staff (get context 'staff))
  (cond ((pair? positions) (length positions))
        ((and staff (context-is? staff 'TabStaff))
         (length (get-items context 'stringTunings)))
        (else (get-number context 'StaffSymbol.line-count 5))))

;; Returns the clef of a staff, or #f for one that is not exported.
(define (read-clef context)
  (define cue? (not (member (get-text context 'cueClefGlyph) '(#f ""))))
  (define (property name cue-name)
    (get-number context (if cue? cue-name name)))
  (define sign
    (assoc-ref clef-signs
               (get context (if cue? 'cueClefGlyph 'clefGlyph))))
  (and sign
       (make-clef sign
                  (inexact->exact
                   (floor (property 'clefPosition 'cueClefPosition)))
                  ;; LilyPond counts the transposition in steps.
                  (truncate-quotient
                   (property 'clefTransposition 'cueClefTransposition) 7)
                  (line-count context) cue?)))

;; Returns the key of a staff, or #f when it has none.
(define (read-key context)
  (define tonic (get context 'tonic))
  (define (read-entry entry)
    (let ((step (car entry)) (alteration (cdr entry)))
      (and (not (zero? alteration))
           ;; The octave of the middle C is 0 for LilyPond, and 4 here.
           (if (pair? step)
               (make-key-step (+ 4 (car step)) (cdr step) alteration)
               (make-key-step #f step alteration)))))
  (and (pitch? tonic)
       (make-key (list (pitch-step tonic) (pitch-alteration tonic))
                 (filter-map read-entry (get-items context 'keyAlterations)))))

;; Returns a part of a time signature as a list of its beats and its unit, in
;; whole numbers, or #f.  Value is a pair of a number of beats, or a list of
;; them, and a unit.  A beat that is a dotted note, as in 2 and 8/3, gives
;; whole numbers: 6 and 8.
(define (read-fraction value)
  (and (pair? value)
       (let ((beats (if (list? (car value)) (car value) (list (car value))))
             (unit (cdr value)))
         (and (number? unit) (exact? unit) (positive? unit)
              (every (lambda (beat) (and (integer? beat) (exact? beat))) beats)
              (list (map (cut * <> (denominator unit)) beats)
                    (numerator unit))))))

;; Returns the meter of a staff, or #f for one that cannot be read.  Music
;; without a time signature has a meter without fractions.
(define (read-meter context)
  ;; LilyPond 2.24 has another name for the property.
  (define entry
    (any (cut assq <> (context-values context))
         '(timeSignature timeSignatureFraction)))
  (define value (and entry (cdr entry)))
  (define fractions
    (map read-fraction
         (cond ((not value) '())
               ((list? value) value)
               (else (list value)))))
  (and entry
       (or (not value) (pair? value) (null? value))
       (every identity fractions)
       (make-meter fractions (get context 'TimeSignature.style))))

(define (read-transposition context)
  (define pitch (get context 'instrumentTransposition))
  (define middle (make-pitch 0 0 4))
  (if (pitch? pitch)
      (make-transposition (- (pitch-height pitch) (pitch-height middle))
                          (- (pitch-semitones pitch) (pitch-semitones middle)))
      (make-transposition 0 0)))

(define (read-form context)
  (make-form (line-count context)
             (if (context-is? context 'TabStaff)
                 (filter pitch? (get-items context 'stringTunings))
                 '())))

;; For each kind of setting: how it is read, its name in a warning when that
;; cannot be done, or #f, and the objects that LilyPond prints for it.
(define-object setting-row kind read name objects)

(define setting-rows
  (list
   (make-setting-row 'clef read-clef "clef" '(Clef CueClef CueEndClef))
   (make-setting-row 'key read-key #f '(KeySignature))
   (make-setting-row 'meter read-meter "time signature" '(TimeSignature))
   (make-setting-row 'transposition read-transposition #f '())
   (make-setting-row 'form read-form #f '(StaffSymbol))))

;;; =======================================================================
;;; Changes
;;; =======================================================================

;; Returns whether LilyPond does not print a setting.  Source is the
;; staff-source, and found has the objects that LilyPond has made for the
;; setting now.
(define (hidden? kind value source found)
  (define last-setting (assq-ref (staff-source-latest source) kind))
  (cond ((eq? kind 'transposition) #f)
        ((and (eq? kind 'form) (eq? #t (staff-source-stopped source))) #t)
        ((and (eq? kind 'form) (null? found) last-setting)
         (setting-hidden last-setting))
        ;; A key without alterations has no object.
        ((and (eq? kind 'key) (null? found)) (pair? (key-alterations value)))
        (else (not (any printed? found)))))

;; Returns whether a setting is the same as the last one of its kind, or #f
;; when there is none.
(define (stays? last-setting value hidden)
  (and last-setting
       (let ((last-value (setting-value last-setting)))
         (case (setting-kind last-setting)
           ;; The line of a clef counts from the lowest one.
           ((clef) (equal? (clef->written last-value) (clef->written value)))
           ;; Another style counts only when LilyPond prints it.
           ((meter) (if hidden
                        (equal? (meter-fractions last-value)
                                (meter-fractions value))
                        (equal? last-value value)))
           ((form) (and (eq? (setting-hidden last-setting) hidden)
                        (equal? last-value value)))
           (else (equal? last-value value))))))

;; Warns of what is lost of a clef of a staff.
(define (warn-of-clef state context clef)
  (define transposition
    (get-number context (if (clef-cue clef)
                            'cueClefTransposition
                            'clefTransposition)))
  (if (not (zero? (modulo transposition 7)))
      ((state-warn state) "a clef is moved by octaves only"))
  (if (and (memq (clef-sign clef) '(G F C))
           (odd? (+ (clef-position clef) (clef-lines clef) 1)))
      ((state-warn state)
       "a clef between two lines is written on the lower one")))

(define (add-setting! source setting)
  (define staff (staff-source-staff source))
  (define latest (staff-source-latest source))
  (set-staff-settings! staff (cons setting (staff-settings staff)))
  (set-staff-source-latest! source
                            (merge-properties latest
                                   (list (cons (setting-kind setting)
                                               setting)))))

;; Adds the settings of a staff that differ from the last ones.  Now is the
;; present time.  The first settings hold from the start of the score.  Later
;; the first one at a time stands before all grace notes, and another one at
;; its own grace time.  Objects are those that LilyPond has made for the staff
;; now.
(define (read-settings! state source now objects)
  ;; A staff that LilyPond creates later has the time signatures of the others
  ;; until then.
  (if (and (null? (staff-settings (staff-source-staff source)))
           (positive? (now-time now)) (not (state-own-bars state)))
      (for-each
       (lambda (setting)
         (if (and (eq? (setting-kind setting) 'meter)
                  (< (now-time (setting-now setting)) (now-time now)))
             (add-setting! source setting)))
       (reverse
        (staff-settings
         (staff-source-staff (last (state-staves state)))))))
  (for-each
   (lambda (row)
     (try-at state now (staff-source-context source)
             (format #f "a ~a is not exported" (setting-row-kind row))
             read-setting! state source now row objects))
   setting-rows))

;; Adds the setting of one kind when it differs from the last one.
(define (read-setting! state source now row objects)
  (define kind (setting-row-kind row))
  (define context (staff-source-context source))
  (define value ((setting-row-read row) context))
  (define found
    (filter (lambda (object)
              (memq (object-name object) (setting-row-objects row)))
            objects))
  (define last-setting (assq-ref (staff-source-latest source) kind))
  (if (not value)
      (if (and (setting-row-name row) (any printed? found))
          ((state-warn state)
           (format #f "a ~a is of a kind that is not exported"
                   (setting-row-name row))))
      (let ((hidden (hidden? kind value source found)))
        (if (not (stays? last-setting value hidden))
            (begin
              (if (eq? kind 'clef) (warn-of-clef state context value))
              (add-setting!
               source
               (make-setting
                kind
                (cons (if last-setting (now-time now) 0)
                      (if (and last-setting
                               (= (now-time (setting-now last-setting))
                                  (now-time now)))
                          (now-grace now)
                          before-grace))
                value hidden (any object-color found))))))))
