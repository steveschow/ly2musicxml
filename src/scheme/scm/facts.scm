;;;; What report.scm tells of a score, in the form that the exporter uses.
;;;;
;;;; report.scm makes these objects while LilyPond works.  Values that need no
;;;; other form, such as numbers, symbols and durations, are those of LilyPond.
;;;; A moment is a pair of a time and a grace time, and a pitch is that of the
;;;; model.

(define-module (scm facts)
  #:use-module (srfi srfi-1)
  #:use-module (scm model)
  #:export (bar-at new-context new-event new-object new-score-report
            get get-text get-name get-number get-items context-is?
            contexts-around
            event-length related printed? lookup headers-of text-value?
            style-name))

;; A command for a text, with its arguments.  Types says for each argument
;; whether it is a markup, a markup-list or other.  Prints has the markups that
;; a command of the score prints, and is #f for LilyPond's own.  Placements and
;; details are those of a chord diagram that LilyPond had to read.
(define-object markup command types arguments prints placements details)

;; A context, such as a staff or a voice.  Types has its name and those from
;; which it is derived.  Values are those of the present moment while the
;; history of the score is replayed, and after that those at its end.  A
;; property such as Object.property is one that it sets for its objects.
(define-object context type types id parent values)

;; An event that a context has received, or that was found inside one; then
;; context is #f.  The first of its classes is its own; the others are more
;; general.
(define-object event context now classes values)

;; A graphical object.  Now is when LilyPond has made it, and end when it
;; ended, or #f.  Settings are properties as they are set, which can be
;; functions; values are those that LilyPond has calculated.  Live is #f for
;; one that LilyPond has removed: it is only known from other objects.
(define-object object name context now end event live settings values)

;; Everything that is known of one score.  Head and end are alists.  History
;; has a pair of a kind (context, set, event or step) and its data for all that
;; happened.  Errors are lists about what is not in the report: what is left
;; out, what has gone wrong, the time and the context, which can be #f.
;; Systems and pages are the times at which they start.  Heights has for each
;; system an alist from objects beside a staff, and the symbols of the staves,
;; to their heights above the origin of the system, in thousandths of the space
;; between two staff lines.  Headers has an alist for each \header block that
;; holds, first that of the score.
(define-object score-report
  head headers history objects errors end systems pages heights)

;; Things are made empty, because others can lead to them before they are read.
(define (new-context) (make-context #f '() "" #f '()))
(define (new-event) (make-event #f #f '(none) '()))
(define (new-object) (make-object 'none #f #f #f #f #f '() '()))
(define (new-score-report head)
  (make-score-report head '() '() '() '() '() '() '() '()))

;; Returns the number that LilyPond gives the bar at a time, or #f.  Only the
;; warning for an error needs it.
(define (bar-at report now)
  (define step
    (find (lambda (entry)
            (and (eq? (car entry) 'step) (equal? (cadr entry) now)))
          (score-report-history report)))
  (and step (assq-ref (caddr step) 'currentBarNumber)))

;;; =======================================================================
;;; Properties
;;; =======================================================================

(define (values-of thing)
  (cond ((context? thing) (context-values thing))
        ((event? thing) (event-values thing))
        (else (object-values thing))))

;; A score can set most properties to anything.  Get returns the default for
;; one that is not set, and the procedures for one type also for a value of any
;; other type.
(define* (get thing name #:optional (default #f))
  (let ((entry (assq name (values-of thing))))
    (if (and entry (not (null? (cdr entry)))) (cdr entry) default)))

(define (get-text thing name)
  (let ((value (get thing name)))
    (and (string? value) value)))

;; Returns a text that is not empty, or #f.
(define (get-name thing name)
  (let ((text (get-text thing name)))
    (and text (not (string-null? text)) text)))

(define* (get-number thing name #:optional (default 0))
  (let ((value (get thing name)))
    (if (number? value) value default)))

(define (get-items thing name)
  (let ((value (get thing name)))
    (if (list? value) value '())))

(define (text-value? value)
  (or (string? value) (markup? value)))

;; A name that can be a symbol or a string, as a symbol, or #f.
(define (style-name value)
  (cond ((symbol? value) value)
        ((string? value) (string->symbol value))
        (else #f)))

(define (context-is? context type)
  (memq type (context-types context)))

;; The contexts around one, first the nearest, without the score.
(define (contexts-around context)
  (let ((parent (context-parent context)))
    (if (and parent (pair? (context-types parent))
             (not (context-is? parent 'Score)))
        (cons parent (contexts-around parent))
        '())))

;; The length of an event in whole notes, without grace time.
(define (event-length event)
  (now-time (get event 'length '(0 . 0))))

;; The objects to which a property leads, as a list.
(define (related object name)
  (let ((value (get object name '())))
    (filter object? (if (list? value) value (list value)))))

(define (printed? object)
  (define settings (object-settings object))
  (and (object-live object)
       (not (eq? #t (assq-ref settings 'transparent)))
       (let ((stencil (assq-ref settings 'stencil)))
         (and stencil (not (null? stencil))))))

;; The value of a key in an alist, or a default.  What is no alist has none.
(define* (lookup alist key #:optional (default #f))
  (let ((entry (and (list? alist)
                    (find (lambda (entry)
                            (and (pair? entry) (equal? (car entry) key)))
                          alist))))
    (if entry (cdr entry) default)))

;;; =======================================================================
;;; Titles
;;; =======================================================================

;; Returns the \header blocks that hold for each score of a book, in the order
;; in which LilyPond processes the scores.  A score comes once for each of its
;; layouts, or once when it has no output block at all, but never when its
;; music has no length.  Book is the alist of a book, or of a part of it, and
;; outer has the blocks around it, first the nearest.
(define* (headers-of book #:optional (outer '()))
  (define blocks (cons (assq-ref book 'header) outer))
  (append
   (append-map (lambda (part) (headers-of part blocks))
               (assq-ref book 'parts))
   (append-map
    (lambda (score)
      (define kinds (assq-ref score 'kinds))
      (if (equal? (assq-ref score 'length) '(0 . 0))
          '()
          (make-list (if (null? kinds) 1 (count (lambda (kind)
                                                  (eq? kind 'layout))
                                                kinds))
                     (cons (assq-ref score 'header) blocks))))
    (assq-ref book 'scores))))
