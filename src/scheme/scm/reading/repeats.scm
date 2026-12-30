;;;; Writes out percent repeats: copies the notes for which the sign stands.

(define-module (scm reading repeats)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-11)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm facts)
  #:use-module (scm reading state)
  #:export (copy-repeats!))

;;; =======================================================================
;;; Copies
;;; =======================================================================

;; Returns the property that joins an item to others, as a pair of its name and
;; value, or #f: the ends of a line or a tie, or the notes under a beam.
(define (link-of item)
  (any (cut assq <> (item-properties item)) '(span pair group)))

(define (later now shift)
  (and now (cons (+ (now-time now) shift) (now-grace now))))

;; Returns copies of some chords, later by a time.  Of lines and beams only
;; those are kept that have all their ends or notes among the chords.  Each
;; gets a number of its own.
(define (copy-chords state chords shift)
  (define counts (make-hash-table))
  (define spans (make-hash-table))
  ;; Whether everything to which an item is joined is here.
  (define (whole? item)
    (define link (link-of item))
    (or (not link)
        (let ((found (hash-ref counts link)))
          ;; An arpeggio has no ends.
          (= found (or (item-ref item 'size)
                       (if (item-ref item 'type) 2 found))))))
  (define (new-link link)
    (if (not (hash-ref spans link))
        (hash-set! spans link (new-span! state)))
    (list (car link) (hash-ref spans link)))
  (define (copy-item item)
    (define link (link-of item))
    (define at (item-ref item 'at))
    (define copy
      (apply item-with item
             (append (if at (list 'at (+ at shift)) '())
                     (if link (new-link link) '()))))
    (set-item-now! copy (later (item-now item) shift))
    copy)
  (define (copy-items items)
    (map copy-item (filter whole? items)))
  (define (copy-chord chord)
    (define copy
      (set-fields chord
                  ((chord-now) (later (chord-now chord) shift))
                  ((chord-items) (copy-items (chord-items chord)))
                  ((chord-notes)
                   (map (lambda (note)
                          (set-fields note
                                      ((note-items)
                                       (copy-items (note-items note)))))
                        (chord-notes chord)))))
    (hashq-set! (state-chord-staffs state) copy
                (hashq-ref (state-chord-staffs state) chord))
    copy)
  (define (count-links! items)
    (for-each (lambda (item)
                (define link (link-of item))
                (if link
                    (hash-set! counts link (1+ (hash-ref counts link 0)))))
              items))
  (for-each (lambda (chord)
              (count-links! (chord-items chord))
              (for-each (compose count-links! note-items)
                        (chord-notes chord)))
            chords)
  (map copy-chord chords))

;;; =======================================================================
;;; One repetition
;;; =======================================================================

;; One repetition on a staff: from start to end stands what has started by
;; shift earlier.
(define-object repetition staff start end shift slashes)

;; Returns the sign of a repetition, as a pair of its kind and its properties:
;; whole measures or beats.
(define (repetition-sign state repetition)
  (define start
    (hash-ref (state-bars state) (repetition-start repetition)))
  (define after (hash-ref (state-bars state) (repetition-end repetition)))
  (define slashes (repetition-slashes repetition))
  (cond ((and start after)
         `(measure-repeat (measures . ,(- after start))))
        ;; Without slashes the sign is that for beats of different notes.
        ((zero? slashes) '(beat-repeat (slashes . 2) (dots . #t)))
        (else `(beat-repeat (slashes . ,slashes)))))

;; Returns whether a time is partly inside a repetition.
(define (overlaps? start end repetition)
  (and (< start (repetition-end repetition))
       (< (repetition-start repetition) end)))

;; The chords of a voice in two lists: those before the present repetition, the
;; last one first, and those after its start.  End is that of the last chord
;; before, and notes-end that of the last with notes.
(define-object progress source before after end notes-end)

(define (new-progress source)
  (make-progress source '() (voice-chords (voice-source-voice source)) 0 0))

;; Moves the chords that start before a time to the first list.
(define (advance! progress time)
  (define after (progress-after progress))
  (if (and (pair? after) (< (chord-time (car after)) time))
      (let* ((chord (car after)) (end (chord-end chord)))
        (set-progress-after! progress (cdr after))
        (set-progress-before! progress (cons chord (progress-before progress)))
        (set-progress-end! progress (max (progress-end progress) end))
        (if (eq? (chord-kind chord) 'notes)
            (set-progress-notes-end! progress
                                     (max (progress-notes-end progress) end)))
        (advance! progress time))))

;; Returns the chords after the start that are in a repetition.
(define (chords-here progress repetition)
  (filter (lambda (chord)
            (overlaps? (chord-time chord) (chord-end chord) repetition))
          (take-while (lambda (chord)
                        (< (chord-time chord) (repetition-end repetition)))
                      (progress-after progress))))

;; Returns whether the voice has anything of its own there.
(define (has-music? progress repetition)
  (or (> (progress-end progress) (repetition-start repetition))
      (pair? (chords-here progress repetition))
      (any (lambda (skip) (overlaps? (car skip) (cdr skip) repetition))
           (voice-source-skips (progress-source progress)))))

;; Returns whether the voice has notes of its own there.
(define (has-notes? progress repetition)
  (or (> (progress-notes-end progress) (repetition-start repetition))
      (any (lambda (chord) (eq? (chord-kind chord) 'notes))
           (chords-here progress repetition))))

;; Returns the chords that a repetition repeats.
(define (repeated-chords progress repetition)
  (define shift (repetition-shift repetition))
  (define start (- (repetition-start repetition) shift))
  (define end (- (repetition-end repetition) shift))
  (reverse
   (take-while (lambda (chord) (>= (chord-time chord) start))
               (drop-while (lambda (chord) (>= (chord-time chord) end))
                           (progress-before progress)))))

(define (chord<? a b)
  (now<? (chord-now a) (chord-now b)))

;; Adds copies to the chords after the start.
(define (insert-chords! progress chords)
  (set-progress-after! progress
                       (merge (stable-sort (reverse chords) chord<?)
                              (progress-after progress) chord<?)))

;; Gives the voice all chords.  Its tables of chords by time stay without the
;; copies (see read-score).
(define (finish-progress! state progress)
  (define source (progress-source progress))
  (define chords
    (append-reverse (progress-before progress) (progress-after progress)))
  (seal-voice! source chords)
  (for-each (cut hashq-set! (state-chord-voices state) <> source) chords))

;; Copies the notes of one repetition into the voices of its staff.  Returns
;; whether its sign can stand there: not beside notes of another voice.
(define (copy-repetition! state voices repetition)
  (for-each (cut advance! <> (repetition-start repetition)) voices)
  (let*-values
      (((busy free) (partition (cut has-music? <> repetition) voices))
       ((patterns) (map (cut repeated-chords <> repetition) free)))
    ;; All are copied together, because a line can go to another voice.  The
    ;; copies are those for the first voice, then those for the next.
    (fold (lambda (progress pattern copies)
            (define-values (own others)
              (split-at copies (length pattern)))
            (insert-chords! progress own)
            others)
          (copy-chords state (concatenate patterns)
                       (repetition-shift repetition))
          free patterns)
    (or (not (any (cut has-notes? <> repetition) busy))
        (begin
          ((state-warn state)
           (string-append "the sign of a percent repeat is not exported "
                          "beside the notes of another voice"))
          #f))))

;;; =======================================================================
;;; All repetitions
;;; =======================================================================

;; Returns the repetitions of all staves in the order of time.  Several voices
;; of a staff can have the same one.
(define (find-repetitions state)
  (define found (make-hash-table))
  (define (same? a b)
    (and (eq? (repetition-staff a) (repetition-staff b))
         (= (repetition-end a) (repetition-end b))
         (= (repetition-shift a) (repetition-shift b))
         (= (repetition-slashes a) (repetition-slashes b))))
  (define (read-repetition source event)
    (define start (now-time (event-now event)))
    (define length (event-length event))
    (define repetition
      (make-repetition (staff-at state source (cons start 0))
                       start (+ start length)
                       (* length (1- (get-number event 'repeat-count 2)))
                       (get-number event 'slash-count 1)))
    (and (not (any (cut same? <> repetition) (hash-ref found start '())))
         (begin
           (collect! found start repetition)
           repetition)))
  (keyed-sort
   (append-map (lambda (source)
                 (filter-map (cut read-repetition source <>)
                             (reverse (voice-source-repeats source))))
               (state-voices state))
   repetition-start))

;; Adds the signs of a staff.  Those of one kind that follow each other are
;; one.  Signs are pairs of a repetition and what repetition-sign has returned.
(define (add-signs! state staff signs)
  ;; Lists of start, end and sign.
  (define joined
    (reverse
     (fold (lambda (sign result)
             (define start (repetition-start (car sign)))
             (define end (repetition-end (car sign)))
             (if (and (pair? result)
                      (= (second (car result)) start)
                      (equal? (third (car result)) (cdr sign)))
                 (cons (list (first (car result)) end (cdr sign))
                       (cdr result))
                 (cons (list start end (cdr sign)) result)))
           '() signs)))
  (for-each
   (lambda (row)
     (define span (new-span! state))
     (define (add! type time)
       (add-item! (staff-source-staff staff)
                  (make-item (car (third row)) (cons time 0)
                             `((type . ,type) (span . ,span)
                               ,@(cdr (third row))))))
     (add! 'start (first row))
     (if (< (second row) (state-end state))
         (add! 'stop (second row))))
   joined))

;; Writes out all percent repeats, and adds their signs.
(define (copy-repeats! state)
  (define repetitions (find-repetitions state))
  (define voices
    (if (null? repetitions) '() (map new-progress (state-voices state))))
  (define signs
    (filter-map
     (lambda (repetition)
       (define now (cons (repetition-start repetition) 0))
       (define here
         (filter (lambda (progress)
                   (eq? (staff-at state (progress-source progress) now)
                        (repetition-staff repetition)))
                 voices))
       (and (copy-repetition! state here repetition)
            (cons repetition (repetition-sign state repetition))))
     repetitions))
  (define (sign-staff sign) (repetition-staff (car sign)))
  (for-each (cut finish-progress! state <>) voices)
  (for-each (lambda (staff)
              (add-signs! state staff
                          (filter (lambda (sign) (eq? (sign-staff sign) staff))
                                  signs)))
            (distinct (filter-map sign-staff signs))))
