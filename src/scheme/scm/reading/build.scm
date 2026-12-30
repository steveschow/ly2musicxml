;;;; The reading stage: builds the model of a score from its report.
;;;;
;;;; This module replays the history of the score and calls the others of the
;;;; folder in their order.

(define-module (scm reading build)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm facts)
  #:use-module (scm reading events)
  #:use-module (scm reading finish)
  #:use-module (scm reading lines)
  #:use-module (scm reading measures)
  #:use-module (scm reading objects)
  #:use-module (scm reading repeats)
  #:use-module (scm reading settings)
  #:use-module (scm reading state)
  #:use-module (scm reading structure)
  #:use-module (scm reading titles)
  #:use-module (scm reading tuplets)
  #:export (read-score))

;;; =======================================================================
;;; The replay
;;; =======================================================================

;; Adds the source for a staff, a voice or a line.  What a new context has set
;; comes next in the history, so that a voice gets its staff with that.  Lines
;; has the line-source of each context.
(define (add-context! state lines context)
  (define kind (context-kind context))
  (define (add-source! source)
    (hashq-set! (state-sources state) context source))
  (case kind
    ((staff)
     (let ((source (new-staff-source context)))
       (add-source! source)
       (set-state-staves! state (cons source (state-staves state)))))
    ((dynamics)
     (let ((source (new-voice-source context)))
       (add-source! source)
       (set-state-voices! state (cons source (state-voices state))))))
  (if (not (eq? kind 'voice))
      (hashq-set! lines context (add-line! state context))))

;; Changes the values of a context.  A voice is added when it gets its staff,
;; and afterwards it is moved.
(define (set-values! state context now values)
  (define (add-voice! staff)
    (define source (new-voice-source context))
    (define model-staff (staff-source-staff (staff-of state staff)))
    (hashq-set! (state-sources state) context source)
    (set-state-voices! state (cons source (state-voices state)))
    (set-staff-voices! model-staff (cons (voice-source-voice source)
                                         (staff-voices model-staff)))
    (move-voice! source staff now))
  (set-context-values! context
                       (merge-properties (context-values context) values))
  (let* ((staff (get context 'staff))
         (source (voice-of state context))
         (moves (if source (voice-source-moves source) '())))
    (if (and (assq 'staff values) (staff-of state staff))
        (cond ((and (not source) (eq? (context-kind context) 'voice))
               (add-voice! staff))
              ((and (pair? moves) (not (eq? (caar moves) staff)))
               (move-voice! source staff now))))))

;; Reads an event.  An error leaves out only that one.
(define (add-event! state lines event)
  (define context (event-context event))
  (define failure
    (format #f "~a is not exported" (first (event-classes event))))
  (define now (event-now event))
  (try-at state now context failure read-event! state event)
  ;; A voice with figured bass is also a line of figures.
  (if (and (event-from? event 'bass-figure-event)
           (not (hashq-get-handle lines context)))
      (hashq-set! lines context (add-line! state context)))
  (let ((line (hashq-ref lines context)))
    (if line
        (try-at state now context failure keep-event! state line event))))

;; Reads the measures, names and settings at the end of a moment.  Here are the
;; objects that LilyPond has made then.
(define (end-moment! state read-measure! now timings here)
  (read-measure! (now-time now) timings
                 (any (lambda (object) (eq? (object-name object) 'BarLine))
                      here))
  (set-state-end! state (now-time now))
  (for-each
   (lambda (source)
     (define context (staff-source-context source))
     (for-each (cut read-names! state <>)
               (cons context (contexts-around context)))
     (if (not (staff-source-start-values source))
         (set-staff-source-start-values!
          source
          `((ensemble . ,(ensemble? context))
            (musicxmlInstrument . ,(get-name context 'musicxmlInstrument))
            (musicxmlSound . ,(get-name context 'musicxmlSound)))))
     (read-settings! state source now
                     (filter (lambda (object)
                               (eq? (object-context object) context))
                             here)))
   (reverse (state-staves state))))

;; Goes through the history of the report: the changes of contexts, the events
;; and the ends of moments in the order in which they happened.  The objects
;; are read after it, because only then it is known what LilyPond prints.
(define (replay! state)
  (define report (state-report state))
  (define lines (make-hash-table))
  (define objects-at (make-hash-table))
  (define read-measure! (make-measure-reader state))
  (for-each (lambda (object) (collect! objects-at (object-now object) object))
            (score-report-objects report))
  (for-each
   (lambda (entry)
     (define data (cdr entry))
     (case (car entry)
       ((context) (add-context! state lines data))
       ((set) (set-values! state (first data) (second data) (third data)))
       ((event) (add-event! state lines data))
       ((step) (end-moment! state read-measure! (car data) (cdr data)
                            (collected objects-at (car data))))))
   (score-report-history report)))

;; Puts the voices, the lines and what is in them in the order in which they
;; came.
(define (seal! state)
  (set-state-voices! state (reverse (state-voices state)))
  (set-state-lines! state (reverse (state-lines state)))
  (for-each (lambda (source)
              (seal-voice! source
                           (reverse (voice-chords
                                     (voice-source-voice source)))))
            (state-voices state))
  (for-each (lambda (line)
              (set-line-source-events! line
                                       (reverse (line-source-events line))))
            (state-lines state)))

;;; =======================================================================
;;; The stage
;;; =======================================================================

;; Returns the score for a report, or raises an error.  Options is an alist
;; with the value of each option, and warn gets the warnings.
(define (read-score report options warn)
  (define state (new-state report options warn))
  (dynamic-wind
    (const #f)
    (lambda () (read-all state))
    (lambda () (warn-of-failures state))))

;; Returns the score, once everything in the report has been read.
(define (read-all state)
  (set-state-staff-lines! state (new-staff-lines))

  ;; Finds the staves, voices and lines, the measures and settings, and all
  ;; notes and rests.
  (replay! state)
  (seal! state)

  ;; Now that all lines are known: the order of the staves, and the staff of
  ;; each line.
  (attach-lines! state)
  (number-bars! state)

  ;; An object belongs to the notes of its event, or to those at its time.
  ;; Lines of dynamics have got their staff above.
  (place-objects! state)
  (read-objects! state)

  ;; The objects have told what is printed of tuplets and octave lines.
  (add-tuplets! state)
  (add-staff-lines! state)

  ;; Copies the notes with all items that they have now.  The lyrics come after
  ;; it, because a repetition has none; the tables of chords by time, in which
  ;; they look for their notes, are without the copies.
  (copy-repeats! state)
  (read-lines! state)

  (warn-unread state)
  (finish-score state (read-titles state
                             (score-report-headers (state-report state)))))
