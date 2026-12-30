;;;; Follows the tuplets, and the tremolos between two notes, from their events
;;;; to their items.

(define-module (scm reading tuplets)
  #:use-module (srfi srfi-1)
  #:use-module (scm model)
  #:use-module (scm facts)
  #:use-module (scm reading state)
  #:export (open-tuplets tuplet-ratio tuplets-around note-tuplet-ends!
            read-tuplet! read-tremolo! read-tuplet-part! add-tuplets!))

;; A tuplet, or a tremolo between two notes, while it is read.  Factor is its
;; ratio, and first and last are its chords; properties are those of the later
;; item.  Tremolo is the speed of a tremolo, or #f.
(define-object tuplet span factor end first last tremolo properties)

;;; =======================================================================
;;; Tuplets of a note
;;; =======================================================================

;; Returns the tuplets of a voice that have not ended at a time.
(define (open-tuplets voice now)
  (filter (lambda (tuplet) (now<? now (tuplet-end tuplet)))
          (voice-source-tuplets voice)))

;; Returns the product of some tuplets, not reduced.
(define (tuplet-ratio tuplets)
  (define ratios (map tuplet-factor tuplets))
  (make-ratio (apply * (map ratio-actual ratios))
              (apply * (map ratio-normal ratios))))

;; Returns the tuplets to which a note belongs.  When those of its voice do not
;; make up its scale, they can be in another voice of the staff.  A grace note
;; need not be in the tuplet around it.  Scale is the factor by which LilyPond
;; has multiplied its duration.
(define (tuplets-around state voice now scale)
  (define (fits? tuplets)
    (let ((ratio (tuplet-ratio tuplets)))
      (= (* scale (ratio-actual ratio)) (ratio-normal ratio))))
  (define own (open-tuplets voice now))
  (cond
   ((fits? own) own)
   ((pair? own)
    (if (and (not (zero? (now-grace now))) (= scale 1)) '() own))
   (else
    (let ((staff (staff-at state voice now)))
      (or (any (lambda (other)
                 (let ((tuplets (open-tuplets other now)))
                   (and (pair? tuplets) (fits? tuplets)
                        (eq? (staff-at state other now) staff)
                        tuplets)))
               (reverse (state-voices state)))
          own)))))

;; Makes a chord the last one of the open tuplets, and the first one of those
;; that have none.  Grace notes count only when a tuplet has no others.
(define (note-tuplet-ends! voice chord)
  (define grace? (grace-chord? chord))
  (for-each
   (lambda (tuplet)
     (let ((start (tuplet-first tuplet)))
       (if (or (not start) (and (grace-chord? start) (not grace?)))
           (set-tuplet-first! tuplet chord))
       (if (or (not start) (grace-chord? start) (not grace?))
           (set-tuplet-last! tuplet chord))))
   (voice-source-tuplets voice)))

;;; =======================================================================
;;; Events
;;; =======================================================================

;; Opens a tuplet in a voice, inside the open ones.
(define (add-tuplet! state voice tuplet)
  (set-state-tuplets! state (cons tuplet (state-tuplets state)))
  (set-voice-source-tuplets! voice (append (voice-source-tuplets voice)
                                           (list tuplet))))

;; Opens or ends a tuplet.  Its length says where it ends.  One that ends at a
;; grace note, or that has only grace notes, ends before that time.
(define (read-tuplet! state voice event)
  (define now (event-now event))
  (if (start? event)
      (let ((tuplet (make-tuplet
                     (new-span! state)
                     (make-ratio (get-number event 'denominator 1)
                                 (get-number event 'numerator 1))
                     (cons (+ (now-time now) (event-length event)) 0)
                     #f #f #f '())))
        (hashq-set! (state-tuplet-of state) event tuplet)
        (add-tuplet! state voice tuplet))
      (let ((tuplets (open-tuplets voice now)))
        (if (and (pair? tuplets)
                 (or (not (zero? (now-grace now)))
                     (let ((chord (tuplet-last (last tuplets))))
                       (and chord (grace-chord? chord)))))
            (set-tuplet-end! (last tuplets) now)))))

;; Opens or ends a tremolo between two notes.  It counts as a tuplet of 2 notes
;; in the time of 1, which is open until the event for its end.
(define (read-tremolo! state voice event)
  (if (start? event)
      (add-tuplet! state voice
                   (make-tuplet (new-span! state) (make-ratio 2 1)
                                '(+inf.0 . 0)
                                #f #f (get event 'tremolo-type) '()))
      (let ((tuplet (find tuplet-tremolo
                          (reverse (voice-source-tuplets voice)))))
        (if tuplet (set-tuplet-end! tuplet (event-now event))))))

;;; =======================================================================
;;; Objects and items
;;; =======================================================================

(define (function-named? value name)
  (and (procedure? value) (eq? (procedure-name value) name)))

;; Keeps what the score says about the bracket or number of a tuplet.
(define (read-tuplet-part! state object)
  (define tuplet
    (hashq-ref (state-tuplet-of state) (object-event object)))
  (define settings (object-settings object))
  (define (keep! . properties)
    (set-tuplet-properties! tuplet (merge-properties (tuplet-properties tuplet)
                                          (names->alist properties))))
  (cond
   ((not tuplet))
   ((eq? (object-name object) 'TupletNumber)
    (cond ((not (printed? object)) (keep! 'number "none"))
          ((function-named? (assq-ref settings 'text)
                            'tuplet-number::calc-fraction-text)
           (keep! 'number "both"))))
   (else
    (keep! 'color (object-color object) 'side (object-side object))
    (let ((visible (assq 'bracket-visibility settings)))
      (cond ((not (printed? object)) (keep! 'bracket "no"))
            ((and visible (boolean? (cdr visible)))
             (keep! 'bracket (if (cdr visible) "yes" "no"))))))))

;; Adds both ends of each tuplet to its first and last chord.
(define (add-tuplets! state)
  (for-each
   (lambda (tuplet)
     (define kind (if (tuplet-tremolo tuplet) 'note-tremolo 'tuplet))
     (define ratio (tuplet-factor tuplet))
     (define shared
       (list (cons 'span (tuplet-span tuplet))
             (cons 'tremolo (tuplet-tremolo tuplet))))
     (define start
       `((type . start) (actual . ,(ratio-actual ratio))
         (normal . ,(ratio-normal ratio)) ,@shared
         ,@(tuplet-properties tuplet)))
     ;; One without notes, or with an impossible ratio, has no chords.
     (if (tuplet-first tuplet)
         (begin
           (add-item! (tuplet-first tuplet)
                      (make-item kind #f (clean start)))
           (add-item! (tuplet-last tuplet)
                      (make-item kind #f (clean (acons 'type 'stop
                                                       shared)))))))
   (reverse (state-tuplets state))))
