;;;; Puts the voices, items and figures of a staff in place.

(define-module (scm arranging staves)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm arranging items)
  #:use-module (scm arranging jumps)
  #:use-module (scm arranging pieces)
  #:use-module (scm arranging places)
  #:use-module (scm arranging voices)
  #:export (place-item! place-staves!))

;; Puts an item at its time, with what it means for playing.  Staff and voice
;; are the numbers to write.
(define* (place-item! places jumps item layer #:key (staff #f) (voice #f))
  (define sound (hashq-ref (jumps-sounds jumps) item))
  (define place (and sound (sound-place sound)))
  (define own-staff (or (item-ref item 'staff) staff))
  (define time (item-time item))
  (define plain-item
    (if (item-ref item 'made-by-lilypond) (plain-jump item) item))
  (define content
    (if (memq place '(here before))
        (item-with plain-item 'sound (sound-attributes sound))
        plain-item))
  (if (eq? place 'before)
      (put! places layer time content #:staff own-staff #:voice voice
            #:at-end #t)
      (put! places layer time content #:staff own-staff #:voice voice
            #:grace (now-grace (item-now item))
            ;; Lines end before others start.
            #:rank (if (eq? (item-ref item 'type) 'stop)
                       stop-rank
                       item-rank)))
  (if (number? place)
      (put! places layer place
            (build-item 'sound #f 'sound (sound-attributes sound))
            #:staff own-staff #:voice voice #:at-end #t)))

;; Returns a procedure that gives the clef on a staff at a time, or #f.  Staff
;; is its number.
(define (make-clef-finder staves)
  (define clefs
    (list->vector
     (map (lambda (staff)
            (list->vector
             (filter (lambda (setting) (eq? (setting-kind setting) 'clef))
                     (staff-settings staff))))
          staves)))
  (lambda (staff time)
    (define own (vector-ref clefs (1- staff)))
    (define index
      (upper-index own time
                   (lambda (time clef)
                     (< time (now-time (setting-now clef))))))
    (and (positive? (vector-length own))
         (setting-value (vector-ref own (max 0 (1- index)))))))

;;; =======================================================================
;;; Lines of voices
;;; =======================================================================

;; The chords of a voice without overlaps, divided into pieces.  Number is that
;; of the voice, and staff that of its staff.  Pieces-of is a table from a
;; chord to its pieces, and timed is a vector of the pieces without grace
;; notes.
(define-object voice-line number staff chords pieces-of timed)

(define (new-voice-line number staff chords measures clef-at)
  (define pieces-of (make-hash-table))
  (for-each
   (lambda (chord)
     (define own-staff (or (chord-staff chord) staff))
     (hashq-set! pieces-of chord
                 (chord-pieces chord measures (cut clef-at own-staff <>))))
   chords)
  (make-voice-line number staff chords pieces-of
                   (list->vector (append-map (cut hashq-ref pieces-of <>)
                                             (remove grace-chord? chords)))))

;; Returns the piece that sounds at a time, or #f.  Grace notes do not count.
(define (piece-at line time)
  (define pieces (voice-line-timed line))
  (define index
    (1- (upper-index pieces time
                     (lambda (time piece) (< time (chord-piece-time piece))))))
  (and (>= index 0)
       (let ((piece (vector-ref pieces index)))
         (and (< time (chord-piece-end piece)) piece))))

;; Returns where grace notes are written.  Those after a divided note stand in
;; its last piece.
(define (grace-time line time)
  (define around (piece-at line time))
  (define last-piece
    (and around
         (last (hashq-ref (voice-line-pieces-of line)
                          (chord-piece-chord around)))))
  (if (and around (not (chord-piece-first last-piece))
           (< (chord-time (chord-piece-chord around)) time)
           (<= time (chord-piece-time last-piece)))
      (+ (chord-piece-time last-piece)
         (/ (chord-piece-duration last-piece) 2))
      time))

;; Puts all pieces in place, and the changes of instrument before them.
;; Changes is a table from a chord to the number of the new instrument.
(define (place-line! places line changes)
  (define voice (voice-line-number line))
  (define layer (voice-layer voice))
  (define staff (voice-line-staff line))
  (define (place-chord! chord)
    (define grace (now-grace (chord-now chord)))
    (define change (hashq-ref changes chord))
    (if change
        (put! places layer (chord-time chord)
              (build-item 'instrument-change #f 'number change)
              #:staff staff #:voice voice #:grace grace #:rank change-rank))
    (for-each
     (lambda (piece)
       (define time (chord-piece-time piece))
       (put! places layer
             (if (grace-chord? chord) (grace-time line time) time)
             piece
             #:staff (or (chord-staff chord) staff) #:voice voice
             #:grace grace #:rank piece-rank))
     (hashq-ref (voice-line-pieces-of line) chord)))
  (for-each place-chord! (voice-line-chords line)))

;; Returns the voice-lines of a staff, and pairs of each of its voices and the
;; number of that, or #f for one without notes, as two values.  Number is that
;; of the staff, and numbers are the voice-numbers.
(define (staff-lines staff number numbers measures clef-at)
  (define voices (order-voices (staff-voices staff)))
  (define (lines-of voice)
    (map-in-order (lambda (chords)
                    (new-voice-line (take-number! numbers chords) number
                                    chords measures clef-at))
                  (without-overlaps (voice-chords voice))))
  ;; The numbers are given in the order of the voices.
  (define lines (map-in-order lines-of voices))
  (values (concatenate lines)
          (map (lambda (voice own-lines)
                 (cons voice
                       (and (pair? own-lines)
                            (voice-line-number (first own-lines)))))
               voices lines)))

;;; =======================================================================
;;; Items and figures
;;; =======================================================================

;; Returns the items of a staff that are directions or chord symbols.
(define (ordered-items staff)
  (define (diagram-in-text? item)
    (and (eq? (item-kind item) 'chord-diagram) (not (item-ref item 'root))))
  (define items (items-without (staff-items staff) 'bar-line 'figures))
  ;; Diagrams in a text, which have no root, come after others.
  (join-pedals
   (join-at-time (append (remove diagram-in-text? items)
                         (filter diagram-in-text? items))
                 'chord-symbol 'chord-diagram 'frame)))

;; Puts the items of the staves and their voices in the layers of their voices
;; or of the staves.  When one of a staff is at a grace note, all at its time
;; stand among the notes of the voice that has it.  Entries are what
;; share-items has returned.
(define (place-items! places jumps entries)
  (define grace-times (make-hash-table))
  (define (key entry)
    (cons (placed-item-staff entry) (item-time (placed-item-item entry))))
  (define (place! entry)
    (define item (placed-item-item entry))
    (define staff (placed-item-staff entry))
    (define line (placed-item-line entry))
    (place-item! places jumps item
                 (cond (line (voice-layer line))
                       ((hash-ref grace-times (key entry))
                        (grace-layer places staff (item-time item)))
                       (else (staff-layer staff)))
                 #:staff staff #:voice (placed-item-voice entry)))
  (for-each
   (lambda (entry)
     (if (not (or (placed-item-line entry)
                  (zero? (now-grace (item-now (placed-item-item entry))))))
         (hash-set! grace-times (key entry) #t)))
   entries)
  (for-each place! entries))

;; Puts the figures of a staff in place.  Number is that of the staff.
;;
;; Figures have no time of their own in MusicXML.  They are written before the
;; note or rest that sounds at their time, and follow each other from the start
;; of that note.
(define (place-figures! places number lines figures)
  (define measures (places-measures places))
  (define (put-figures! layer time item)
    (put! places layer time item #:staff number #:rank figure-rank))
  ;; Last-piece is the note of the figures before, and last-end their end.
  (define (place! item last-piece last-end)
    (define time (item-time item))
    (define length
      (min (item-ref item 'length)
           (- (measure-end (measure-at measures time)) time)))
    (define own-item (item-with item 'length length))
    (define line (find (cut piece-at <> time) lines))
    (define piece (and line (piece-at line time)))
    (if piece
        (let ((layer (voice-layer (voice-line-number line)))
              (start (chord-piece-time piece)))
          (define filled (if (eq? piece last-piece) last-end start))
          ;; An item without figures fills the time before.
          (if (< filled time)
              (put-figures! layer start
                            (build-item 'figures #f 'length (- time filled))))
          (put-figures! layer start own-item))
        (put-figures! (staff-layer number) time own-item))
    (list piece (+ time length)))
  (fold (lambda (item state) (place! item (first state) (second state)))
        '(#f #f) (join-figures figures)))

;;; =======================================================================
;;; All staves of a part
;;; =======================================================================

;; Puts everything on the staves of a part but their settings and bar lines in
;; place.  Changes is a table from a chord to the number of the new instrument.
(define (place-staves! places staves jumps changes has-drums?)
  (define measures (places-measures places))
  (define clef-at (make-clef-finder staves))
  ;; Returns the voice-lines and the placed-items of each staff.  First-voice
  ;; is the first number for a voice.
  (define (read-staves staves number first-voice)
    (if (null? staves)
        '()
        (let ((staff (car staves))
              (numbers (new-voice-numbers measures first-voice)))
          (call-with-values
              (lambda () (staff-lines staff number numbers measures clef-at))
            (lambda (lines voices)
              (acons lines (placed-items (ordered-items staff) voices number)
                     (read-staves (cdr staves) (1+ number)
                                  (voice-numbers-next numbers))))))))
  (define rows (read-staves staves 1 1))
  ;; All notes come first, because items look for grace notes.
  (for-each (cut place-line! places <> changes) (append-map car rows))
  (place-items! places jumps
                (share-items (append-map cdr rows) has-drums?))
  (for-each (lambda (number staff row)
              (place-figures! places number (car row)
                              (items-of (staff-items staff) 'figures)))
            (iota (length staves) 1) staves rows))
