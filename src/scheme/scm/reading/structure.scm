;;;; Finds the parts and groups of a score from its contexts.

(define-module (scm reading structure)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm facts)
  #:use-module (scm warnings)
  #:use-module (scm reading state)
  #:use-module (scm reading text)
  #:export (add-line! attach-lines! ensemble? read-names! warn-of-failures
            part-title part-sources make-groups))

;;; =======================================================================
;;; Lines
;;; =======================================================================

;; A staff or a line without a staff.  Staff is the nearest staff-source, and
;; side is where the line stands from it, above or below, or #f inside it.
;; Events are those of a line without a staff, the last one first during the
;; replay.
(define-object line-source context kind ancestors staff side events)

;; Adds the line-source of a context, if it is a line or a staff, and returns
;; it, or #f.  A voice is a line too, because it can have figures.
(define (add-line! state context)
  (define kind
    (let ((kind (context-kind context)))
      (if (eq? kind 'voice) 'figures kind)))
  (and (memq kind '(staff dynamics lyrics chords figures frets))
       (let ((line (make-line-source context kind (contexts-around context)
                                     #f #f '())))
         (set-state-lines! state (cons line (state-lines state)))
         line)))

(define (staff-line? line)
  (eq? (line-source-kind line) 'staff))

;; Returns staves and lines from top to bottom.  Lines are in the order in
;; which LilyPond has created them, which holds unless the score names another
;; line next to them.
(define (order-lines lines)
  (define (index-of ordered name)
    (and name
         (list-index (lambda (line)
                       (equal? (context-id (line-source-context line)) name))
                     ordered)))
  (define (insert ordered index line)
    (append (take ordered index) (list line) (drop ordered index)))
  (fold (lambda (line ordered)
          (define context (line-source-context line))
          (define above
            (index-of ordered (get-text context 'alignAboveContext)))
          (define below
            (index-of ordered (get-text context 'alignBelowContext)))
          (cond (above (insert ordered above line))
                (below (insert ordered (1+ below) line))
                (else (append ordered (list line)))))
        '() lines))

;; Gives a line its nearest staff.  Before and after are the lines around it.
;; The items of a line of dynamics are then those of a voice of that staff.
(define (attach-line! state line before after)
  (define context (line-source-context line))
  (define affinity (get context 'VerticalAxisGroup.staff-affinity))
  (define staff-above (find staff-line? (reverse before)))
  (define staff-below (find staff-line? after))
  (define nearest
    (if (and (number? affinity) (= affinity -1))
        (or staff-below staff-above)
        (or staff-above staff-below)))
  (define near-staff
    (and nearest (staff-of state (line-source-context nearest))))
  ;; A line can also be a voice, which has a staff around it.
  (define staff (or (staff-of state (get context 'staff)) near-staff))
  (set-line-source-staff! line staff)
  (if (and staff (not (memq (staff-source-context staff)
                            (line-source-ancestors line))))
      (set-line-source-side!
       line
       (if (any (lambda (other)
                  (eq? (line-source-context other)
                       (staff-source-context staff)))
                after)
           'above 'below)))
  (if (and near-staff (eq? (line-source-kind line) 'dynamics))
      (let ((voice (voice-of state context))
            (model-staff (staff-source-staff near-staff)))
        (move-voice! voice (staff-source-context near-staff) '(0 . 0))
        (set-voice-source-side! voice (line-source-side line))
        (set-staff-voices! model-staff
                           (cons (voice-source-voice voice)
                                 (staff-voices model-staff))))))

;; Gives each line its nearest staff, and orders the staves.
(define (attach-lines! state)
  (define lines (order-lines (state-lines state)))
  (set-state-ordered! state lines)
  (let loop ((before '()) (after lines))
    (if (pair? after)
        (begin
          (if (not (staff-line? (car after)))
              (attach-line! state (car after) (reverse before) after))
          (loop (cons (car after) before) (cdr after)))))
  (set-state-staves! state
                     (map (lambda (line)
                            (staff-of state (line-source-context line)))
                          (filter staff-line? lines))))

;;; =======================================================================
;;; Names
;;; =======================================================================

;; Whether the score marks a staff as played by several.
(define (ensemble? context)
  (eq? #t (lookup (get context 'InstrumentName.details) 'ensemble)))

;; Keeps the present names of a staff or of a context around staves.
(define (read-names! state context)
  (define names
    (cons (get context 'instrumentName) (get context 'shortInstrumentName)))
  (if (and (or (car names) (cdr names))
           (not (member names (hashq-ref (state-names state) context '()))))
      (collectq! (state-names state) context names)))

;; Returns the names of a context as lists of a long and a short text, first
;; the one that it had first.  Empty ones do not count.
(define (names-of state context)
  (define (name-text name)
    (or (try state "a name is not exported" plain-text (state-warn state) name)
        ""))
  (remove (cut equal? <> '("" ""))
          (map (lambda (names)
                 (list (name-text (car names)) (name-text (cdr names))))
               (collectedq (state-names state) context))))

;; Gives the warnings for the errors while the score was read, each with the
;; bar and the name of the part if they are known.
(define (warn-of-failures state)
  (define (own-name context)
    (and (or (eq? (context-kind context) 'staff)
             (context-is? context 'GrandStaff))
         (find (lambda (name) (not (string-null? name)))
               (map first (names-of state context)))))
  (define (warn-of failure text now context)
    (define name
      (and context (any own-name (cons context (contexts-around context)))))
    (warn-of-error (state-warn state) failure text
                   (place-text (bar-at (state-report state) now)
                               (and name (format #f "\"~a\"" name)))))
  ;; A name that cannot be read adds a failure.
  (let loop ((failures (reverse (state-failures state))))
    (set-state-failures! state '())
    (for-each (cut apply warn-of <>) failures)
    (if (pair? (state-failures state))
        (loop (reverse (state-failures state))))))

;; Returns the names of a part, as names-of has them, and warns of others in
;; it.  Owner is the context that is the part, and sources are its staves.
(define (part-title state owner sources)
  (define names
    (delete-duplicates
     (append-map (cut names-of state <>)
                 (distinct (cons owner (map staff-source-context sources))))))
  (define chosen
    (or (find (lambda (name) (not (string-null? (first name)))) names)
        (if (pair? names) (first names) '("" ""))))
  (for-each
   (lambda (text)
     (if (not (or (string-null? text) (member text chosen)))
         ((state-warn state)
          (string-append "the name \"" text "\" is not exported: a part has "
                         "only one name"))))
   (concatenate names))
  chosen)

;;; =======================================================================
;;; Parts
;;; =======================================================================

;; Returns pairs of the context of each part and its staves, in the order of
;; their first staff.
(define (part-sources state)
  (define staves (state-staves state))
  (define ancestors
    (map (lambda (line)
           (cons (line-source-context line) (line-source-ancestors line)))
         (filter staff-line? (state-lines state))))
  (define (ancestors-of source)
    (assq-ref ancestors (staff-source-context source)))
  ;; The outermost context with a brace around a staff, or #f.
  (define (brace-of source)
    (find (cut context-is? <> 'GrandStaff) (reverse (ancestors-of source))))
  ;; The context that is a part when its brace is not one.
  (define (unit-of source)
    (or (find (cut context-is? <> 'PianoStaff) (ancestors-of source))
        (staff-source-context source)))
  ;; Whether the units of some staves have different names.
  (define (several-names? sources)
    (define names
      (filter pair? (map (lambda (source) (names-of state (unit-of source)))
                         sources)))
    (> (length (delete-duplicates (map first names))) 1))
  ;; Whether a voice goes from one unit of some staves to another.
  (define (voice-leaves? sources)
    (any (lambda (voice)
           (define units
             (filter-map (lambda (move)
                           (let ((staff (staff-of state (car move))))
                             (and staff (memq staff sources) (unit-of staff))))
                         (voice-source-moves voice)))
           (> (length (distinct units)) 1))
         (state-voices state)))
  ;; The context that is the part of a staff.  A GrandStaff is several parts
  ;; when its staves have different names and no voice goes from one to
  ;; another.
  (define (owner-of source)
    (define brace (brace-of source))
    (cond
     ((not brace) (staff-source-context source))
     ((context-is? brace 'PianoStaff) brace)
     (else
      (let ((sources (filter (lambda (other) (eq? (brace-of other) brace))
                             staves)))
        (if (and (several-names? sources) (not (voice-leaves? sources)))
            (unit-of source)
            brace)))))
  (define owners (map owner-of staves))
  (map (lambda (owner)
         (cons owner (filter-map (lambda (source own) (and (eq? own owner)
                                                           source))
                                 staves owners)))
       (distinct owners)))

;;; =======================================================================
;;; Groups
;;; =======================================================================

;; Returns the contexts with a name for which LilyPond makes no sign, in the
;; form of state-signs.
(define (unsigned-groups state)
  (define lines (state-lines state))
  (define signed (map first (state-signs state)))
  (define (staves-in context)
    (filter (lambda (source)
              (any (lambda (line)
                     (and (eq? (line-source-context line)
                               (staff-source-context source))
                          (memq context (line-source-ancestors line))))
                   lines))
            (state-staves state)))
  (filter-map (lambda (context)
                (and (not (memq context signed))
                     (not (staff-of state context))
                     (pair? (names-of state context))
                     (list context 'none (staves-in context))))
              (distinct (append-map line-source-ancestors lines))))

;; Returns whether bar lines go through a group, because of the group or of a
;; context around it.
(define (connected-bars? state context)
  (any (cut memq <> (state-connected state))
       (cons context (contexts-around context))))

;; Returns the groups of parts, the outer ones first: the signs at the start of
;; the system.  Parts are the pairs from part-sources.
(define (make-groups state parts)
  (define owners (map car parts))
  (define (part-of source)
    (list-index (lambda (part) (memq source (cdr part))) parts))
  ;; Named has the contexts whose name a group has already.
  (define (sign->group context sign sources named)
    (define indices (filter-map part-of sources))
    (define names
      (if (memq context named) '() (names-of state context)))
    (define name (if (pair? names) (first names) '("" "")))
    (and (pair? indices)
         (not (memq context owners))
         (let* ((start (apply min indices))
                (end (apply max indices))
                (single? (= start end)))
           ;; A group of one part is there only for its name.
           (and (not (and single? (string-null? (first name))))
                (make-group start end (if single? 'none sign)
                            (first name) (second name)
                            (connected-bars? state context))))))
  (define groups
    (let loop ((signs (append (reverse (state-signs state))
                              (unsigned-groups state)))
               (named '()) (result '()))
      (if (null? signs)
          (filter identity (reverse result))
          (let ((sign (car signs)))
            (loop (cdr signs) (cons (first sign) named)
                  (cons (sign->group (first sign) (second sign) (third sign)
                                     named)
                        result))))))
  (stable-sort groups
               (lambda (a b)
                 (or (< (group-first a) (group-first b))
                     (and (= (group-first a) (group-first b))
                          (> (group-last a) (group-last b)))))))
