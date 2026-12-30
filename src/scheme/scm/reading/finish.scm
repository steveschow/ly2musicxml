;;;; Makes the finished score from what the other readers have found.  Lists of
;;;; items and settings, which have the last one first until here, get the
;;;; order in which things were read.

(define-module (scm reading finish)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm model)
  #:use-module (scm facts)
  #:use-module (scm reading measures)
  #:use-module (scm reading state)
  #:use-module (scm reading structure)
  #:export (finish-score))

;;; =======================================================================
;;; Notes and voices
;;; =======================================================================

;; Returns the notes of a chord, in which those that LilyPond prints at the
;; same place are one, with the items of all.
(define (join-notes notes)
  (define (same-place? a b)
    (and (note-pitch a) (note-place a) (note-pitch b)
         (equal? (note-place a) (note-place b))))
  (define (join-items! note other)
    (for-each
     (lambda (item)
       (if (not (any (cut same-item? item <> 'span 'pair) (note-items note)))
           (set-note-items! note (append (note-items note) (list item)))))
     (note-items other)))
  (reverse
   (fold (lambda (note result)
           (define same (find (cut same-place? note <>) (reverse result)))
           (if same
               (begin (join-items! same note) result)
               (cons note result)))
         '() notes)))

;; Returns the number of a staff in its part, or #f.  Contexts are those of the
;; staves of the part.
(define (staff-number context contexts)
  (let ((index (list-index (cut eq? <> context) contexts)))
    (and index (1+ index))))

;; Gives a chord the number of its staff, and joins its notes.  Own is the
;; context of the staff that has its voice.
(define (finish-chord! state chord own contexts)
  (define context (hashq-ref (state-chord-staffs state) chord))
  (define number (staff-number context contexts))
  (set-chord-items! chord (reverse (chord-items chord)))
  (for-each (lambda (note) (set-note-items! note (reverse (note-items note))))
            (chord-notes chord))
  (cond ((not number)
         ((state-warn state)
          "a note on a staff of another part is written on its own staff"))
        ((not (eq? context own)) (set-chord-staff! chord number)))
  (set-chord-notes! chord (join-notes (chord-notes chord))))

;; Returns up or down when the score sets the stems of all notes so, or #f.
(define (stems-of chords)
  (define (written-direction chord)
    (define stem (find-item (chord-items chord) 'stem))
    (and stem (item-ref stem 'written) (item-ref stem 'direction)))
  (define directions
    (delete-duplicates
     (map written-direction
          (filter (lambda (chord)
                    (and (eq? (chord-kind chord) 'notes)
                         (not (grace-chord? chord))))
                  chords))
     eq?))
  (and (= (length directions) 1)
       (memq (first directions) '(up down))
       (first directions)))

;; Returns a procedure that gives an item the height of its object, if that is
;; known, instead of the object.  It is in tenths of the space between two
;; staff lines, from the top line of a staff.  The procedure gets the item and
;; the context of the staff.  With
;; #:or-highest? the highest staff of the system replaces one that is not
;; there.
(define (height-setter report)
  ;; The number of the system in which an object starts, and its height; and
  ;; the top lines of the staves in each system, by their contexts.
  (define places (make-hash-table))
  (define (read-system! heights number)
    (define-values (staves others)
      (partition (lambda (pair) (eq? (object-name (car pair)) 'StaffSymbol))
                 heights))
    (for-each (lambda (pair)
                (if (not (hashq-ref places (car pair)))
                    (hashq-set! places (car pair) (cons number (cdr pair)))))
              others)
    (map (lambda (pair) (cons (object-context (car pair)) (cdr pair)))
         (reverse staves)))
  (define tops
    (map-in-order read-system! (score-report-heights report)
                  (iota (length (score-report-heights report)))))
  (lambda* (item context #:key (or-highest? #f))
    (define object (item-ref item 'object))
    (define place (and object (hashq-ref places object)))
    (define staves (if place (list-ref tops (car place)) '()))
    (define top
      (or (assq-ref staves context)
          (and or-highest? (pair? staves) (apply max (map cdr staves)))))
    (item-with item 'object #f
               'height
               (and top
                    (/ (floor-quotient (+ (- (cdr place) top) 5) 10) 10)))))

;; Gives the items of a voice its side, and the number of the staff on which it
;; is when that is not its own.  Both ends of a line have the staff of its
;; start.
(define (finish-items state source contexts set-height)
  (define own (car (last (voice-source-moves source))))
  (define side (voice-source-side source))
  (define starts (make-hash-table))
  (map
   (lambda (item)
     (define span (item-ref item 'span))
     (define staff
       (or (and span (hash-ref starts span))
           (staff-source-context (staff-at state source (item-now item)))))
     (define number (and (not (eq? staff own)) (staff-number staff contexts)))
     (if span (hash-set! starts span staff))
     (set-height
      (apply item-with item
             (append (if (and side (not (eq? (item-ref item 'type) 'stop)))
                         (list 'side side)
                         '())
                     (if number (list 'staff number) '())))
      staff))
   (reverse (voice-items (voice-source-voice source)))))

;;; =======================================================================
;;; Endings of repeats
;;; =======================================================================

;; Returns a table of the times at which a repeat ends, printed or not, or at
;; which a sign for one stands.
(define (repeat-ends state)
  (define ends (make-hash-table))
  (for-each
   (lambda (item)
     (if (or (eq? (item-kind item) 'repeat-end)
             (string-index (or (item-ref item 'end) "") #\:))
         (hash-set! ends (item-time item) #t)))
   (items-of (append (state-items state)
                     (append-map (compose staff-items staff-source-staff)
                                 (state-staves state)))
             'repeat-end 'bar-line))
  ends)

;; Returns the items for the endings of repeats, with the texts that LilyPond
;; prints.  One that starts inside another is left out.
(define (ending-items state)
  (define texts (reverse (items-of (state-items state) 'ending-text)))
  (define endings (reverse (state-endings state)))
  (define ends (repeat-ends state))
  (define (text-at time)
    (find (lambda (text) (= (item-time text) time)) texts))
  (define (make-ends ending text end)
    (define shared
      (list 'numbers (ending-numbers ending) 'color (item-ref text 'color)))
    (list (apply build-item 'ending (cons (ending-start ending) 0)
                 'type 'start 'text (item-ref text 'text) shared)
          (apply build-item 'ending (cons end 0)
                 'type (if (hash-ref ends end) 'stop 'discontinue) shared)))
  (if (not (every (lambda (text)
                    (memv (item-time text) (map ending-start endings)))
                  texts))
      ((state-warn state) "a volta bracket without a repeat is not exported"))
  (let loop ((left endings) (last-end 0) (result '()))
    (if (null? left)
        (concatenate (reverse result))
        (let* ((ending (car left))
               (end (or (ending-end ending) (state-end state)))
               (text (text-at (ending-start ending))))
          (cond
           ((not text) (loop (cdr left) last-end result))
           ((< (ending-start ending) last-end)
            ((state-warn state) "an ending inside another is not exported")
            (loop (cdr left) last-end result))
           (else (loop (cdr left) end
                       (cons (make-ends ending text end) result))))))))

;;; =======================================================================
;;; The score
;;; =======================================================================

(define (finish-staff! state source contexts set-height)
  (define staff (staff-source-staff source))
  (set-staff-settings! staff (reverse (staff-settings staff)))
  (set-staff-items! staff
                    (map (cut set-height <> (staff-source-context source))
                         (reverse (staff-items staff))))
  (set-staff-voices! staff (reverse (staff-voices staff)))
  (for-each
   (lambda (voice)
     (for-each (cut finish-chord! state <> (staff-source-context source)
                    contexts)
               (voice-chords voice))
     (set-voice-stems! voice (stems-of (voice-chords voice))))
   (staff-voices staff)))

;; Returns a part.  Owner is the context that is the part, and sources are its
;; staves.
(define (finish-part state owner sources set-height)
  (define contexts (map staff-source-context sources))
  ;; The first value that a staff has at its start.
  (define (start-value name)
    (any (lambda (source)
           (assq-ref (or (staff-source-start-values source) '()) name))
         sources))
  (define title (part-title state owner sources))
  (for-each (cut finish-staff! state <> contexts set-height) sources)
  (for-each
   (lambda (source)
     (define moves (voice-source-moves source))
     (if (and (pair? moves) (memq (car (last moves)) contexts))
         (set-voice-items! (voice-source-voice source)
                           (finish-items state source contexts
                                         set-height))))
   (state-voices state))
  (make-part (first title) (second title) (map staff-source-staff sources)
             (make-instrument #f #f (start-value 'musicxmlInstrument)
                              (start-value 'musicxmlSound) #f #f)
             (start-value 'ensemble)))

;; Returns the page size, or #f.  End is that of the report.
(define (read-page-size end)
  (define paper (or (assq-ref end 'paper) '()))
  (define lengths
    (map (cut assq-ref paper <>)
         '(paper-width paper-height left-margin right-margin top-margin
           bottom-margin)))
  (define scale (assq-ref paper 'output-scale))
  (and (number? scale) (not (zero? scale)) (every number? lengths)
       (apply make-page-size (map (cut * scale <>) lengths))))

;; Returns the score.  Titles is an alist of the texts of the header.
(define (finish-score state titles)
  (define sources (part-sources state))
  (define groups (make-groups state sources))
  (define set-height (height-setter (state-report state)))
  (define (set-score-height item)
    (set-height item (staff-source-context (second (first sources)))
                #:or-highest? #t))
  (define end (score-report-end (state-report state)))
  ;; A scale of LilyPond is the space between two lines, in millimeters.
  (define scale (assq-ref end 'scale))
  (define parts
    (map (lambda (part)
           (finish-part state (car part) (cdr part) set-height))
         sources))
  (if (pair? sources)
      (set-state-items! state (map set-score-height (state-items state))))
  (make-score parts groups (build-measures state)
              (append (reverse (items-without (state-items state)
                                              'ending-text))
                      (ending-items state))
              titles (and (number? scale) (not (zero? scale)) (* 4 scale))
              (read-page-size end)))
