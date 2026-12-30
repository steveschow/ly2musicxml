;;;; Makes the <part> elements with their measures.

(define-module (scm writing parts)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm warnings)
  #:use-module (scm arranging arrange)
  #:use-module (scm arranging pieces)
  #:use-module (scm arranging places)
  #:use-module (scm writing attributes)
  #:use-module (scm writing bars)
  #:use-module (scm writing directions)
  #:use-module (scm writing harmony)
  #:use-module (scm writing notes)
  #:use-module (scm writing spans)
  #:export (find-divisions part-element))

;; Returns the smallest number of divisions of a quarter note that makes all
;; times whole numbers.  Parts are the arranged-parts.
(define (find-divisions parts)
  (define (entry-times entry)
    (define content (entry-content entry))
    (list (position-offset (entry-position entry))
          (cond ((chord-piece? content) (chord-piece-duration content))
                ((item? content) (or (item-ref content 'length) 0))
                (else 0))))
  (define (measure-times measure)
    (cons (arranged-measure-length measure)
          (append-map entry-times (arranged-measure-entries measure))))
  (fold (lambda (time result) (lcm result (denominator (* 4 time))))
        1
        (append-map measure-times
                    (append-map arranged-part-measures parts))))

;;; =======================================================================
;;; Items
;;; =======================================================================

;; What is needed for the elements of a part.
(define-object part-writer id divisions number-of notes warn)

;; Returns the element for a sign of a repetition on a staff.
(define (style-element entry sign)
  `(attributes (measure-style (@ (number ,(entry-staff entry))) ,sign)))

;; Returns the element for an item that is not part of a note, or #f.
(define (item-element writer entry)
  (define item (entry-content entry))
  (define staff (entry-staff entry))
  (define type (item-ref item 'type))
  (case (item-kind item)
    ((bar-line) (bar-element item (part-writer-warn writer)))
    ((chord-symbol chord-diagram) (harmony-element item staff))
    ((figures)
     (figures-element item (* 4 (part-writer-divisions writer)
                              (item-ref item 'length))))
    ((instrument-change)
     `(sound (instrument-change
              (@ (id ,(instrument-id (part-writer-id writer)
                                     (item-ref item 'number)))))))
    ((multiple-rest)
     (style-element entry `(multiple-rest ,(item-ref item 'measures))))
    ((measure-repeat)
     (style-element entry
                    `(measure-repeat (@ (type ,type))
                                     ,(and (eq? type 'start)
                                           (item-ref item 'measures)))))
    ((beat-repeat)
     (style-element entry
                    `(beat-repeat (@ (type ,type)
                                     (slashes ,(item-ref item 'slashes))
                                     (use-dots ,(item-ref item 'dots))))))
    (else (direction-element item ((part-writer-number-of writer) item)
                             (entry-voice entry) staff))))

;; Returns the elements for a chord-piece or an item, as a list.
(define (content-elements writer entry)
  (if (chord-piece? (entry-content entry))
      (piece-elements (part-writer-notes writer) entry)
      (let ((made (item-element writer entry)))
        (if made (list made) '()))))

;;; =======================================================================
;;; Measures
;;; =======================================================================

;; Returns the element that goes from one time in the measure to another, or
;; #f.
(define (move writer start end)
  (define distance (* 4 (part-writer-divisions writer) (- end start)))
  (cond ((zero? distance) #f)
        ((positive? distance) `(forward (duration ,distance)))
        (else `(backup (duration ,(- distance))))))

;; Returns the elements of a layer, or an empty list when nothing is written.
;; Start is the time in the measure at which the layer before has ended, and
;; length that of the measure, to whose end each layer goes.
(define (layer-elements writer entries start length)
  ;; What stands together: the settings at a time, or the other entries.
  (define (group-key entry)
    (cons (position-offset (entry-position entry))
          (setting? (entry-content entry))))
  (define (own-duration entry)
    (define content (entry-content entry))
    (if (and (chord-piece? content)
             (not (grace-chord? (chord-piece-chord content))))
        (chord-piece-duration content)
        0))
  (let loop ((groups (runs entries group-key)) (time start) (result '()))
    (if (null? groups)
        (if (null? result)
            '()
            (reverse (cons (move writer time length) result)))
        (let* ((group (car groups))
               (offset (car (group-key (first group))))
               (made (if (cdr (group-key (first group)))
                         (list (attributes-element group))
                         (append-map (cut content-elements writer <>)
                                     group))))
          (if (null? made)
              (loop (cdr groups) time result)
              (loop (cdr groups)
                    (apply + offset (map own-duration group))
                    (cons* made (move writer time offset) result)))))))

(define (break? entry)
  (define content (entry-content entry))
  (and (item? content) (memq (item-kind content) '(line-break page-break))))

;; Whether a setting stands at the start of a measure.
(define (start-setting? entry)
  (and (setting? (entry-content entry))
       (equal? (position-layer (entry-position entry)) start-layer)))

(define (break-element entry)
  (define page? (eq? (item-kind (entry-content entry)) 'page-break))
  `(print (@ (new-page ,page?) (new-system ,(not page?)))))

;; Returns a <measure>.  First says that it is the first one of the part, and
;; staves is the number of staves.
(define (measure-element writer measure first? staves)
  (define entries (arranged-measure-entries measure))
  (define length (arranged-measure-length measure))
  (define settings (filter start-setting? entries))
  (define others
    (remove (lambda (entry) (or (break? entry) (start-setting? entry)))
            entries))
  ;; The first layer starts at the start of the measure, and each other one
  ;; where the last one has ended.
  (define layers
    (fold (lambda (layer result)
            (define made
              (layer-elements writer layer (if (null? result) 0 length)
                              length))
            (if (null? made) result (append result made)))
          '()
          (runs others (compose position-layer entry-position))))
  `(measure (@ (number ,(arranged-measure-number measure))
               (implicit ,(arranged-measure-implicit measure)))
            ,(map break-element (filter break? entries))
            ,(and (or first? (pair? settings))
                  (attributes-element settings
                                      (and first?
                                           (part-writer-divisions writer))
                                      staves))
            ,(if (null? layers) (list (move writer 0 length)) layers)))

;; Returns the <part> for an arranged-part.  Id is its ID; listed says that the
;; part has a list of its instruments; divisions are those of a quarter note;
;; arpeggios is what arpeggio-numbers has returned.
(define (part-element arranged id listed? divisions arpeggios options warn)
  (define measures (arranged-part-measures arranged))
  (define staves (length (part-staves (arranged-part-part arranged))))
  (define number-of (make-numberer measures arpeggios warn))
  ;; The name for a warning, or the number of a part without one.
  (define name
    (let ((name (part-name (arranged-part-part arranged))))
      (if (string-null? name)
          (string-append "part " (substring id 1))
          (format #f "\"~a\"" name))))
  (define writer
    (make-part-writer id divisions number-of
                      (make-note-writer id (arranged-part-instruments arranged)
                                        listed? divisions number-of options
                                        warn)
                      warn))
  `(part (@ (id ,id))
         ,(enumerate (lambda (index measure)
                       (with-place
                        (place-text (arranged-measure-number measure) name)
                        (lambda ()
                          (measure-element writer measure (zero? index)
                                           staves))))
                     measures)))
