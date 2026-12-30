;;;; Decides which items are written once for a staff, and joins those that are
;;;; one element in MusicXML.

(define-module (scm arranging items)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:export (placed-items share-items join-at-time join-pedals join-figures))

;;; =======================================================================
;;; Items of several voices
;;; =======================================================================

;; An item of a staff, with the number of that staff.  Line is the number of
;; the voice among whose notes it stands, or #f for an item of the staff or of
;; a voice without notes.  Voice is the number that is written for it, or #f
;; when it holds for the whole staff.
(define-object placed-item item staff line in-cue voice)

;; Returns a placed-item for each item of a staff and of its voices, which are
;; pairs of a voice and its number, or #f without notes.  Number is that of the
;; staff.
(define (placed-items items voices number)
  (define (place-voice voice line)
    (define in-cue?
      (->bool (any (lambda (chord) (find-item (chord-items chord) 'cue))
                   (voice-chords voice))))
    (map (cut make-placed-item <> number line in-cue? #f)
         (voice-items voice)))
  (append (map (cut make-placed-item <> number #f #f #f) items)
          (append-map place-voice (map car voices) (map cdr voices))))

(define (stop? entry)
  (eq? (item-ref (placed-item-item entry) 'type) 'stop))

(define (span-of entry)
  (item-ref (placed-item-item entry) 'span))

;; Returns what items have in common that can be one: their staff, time and
;; kind.  A text with dashes and one with another line are of one kind.
(define (sharing-key entry)
  (define item (placed-item-item entry))
  (define kind (item-kind item))
  (list (or (item-ref item 'staff) (placed-item-staff entry))
        (item-now item) (if (eq? kind 'dashes) 'bracket kind)))

;; Returns the placed-items of a part that are written, with their voices.
;;
;; An item is for the whole staff, and equal ones at a time are written once.
;; It has a voice only among cue notes, or where another voice has a different
;; item of its kind at that time.  All staves of a part are looked at together,
;; because a voice can go to another staff.  Items of drums get no voice.
(define (share-items entries has-drums?)
  (define stops (make-hash-table))
  (define groups (make-hash-table))
  (define lines (make-hash-table))
  ;; Whether two items at one place, and the ends of their lines, say the same.
  ;; They can have different sides and colors, and only that of a voice from
  ;; another staff has a staff.
  (define (same? entry other)
    (define (same-items? a b)
      (same-item? a b 'span 'side 'color 'staff 'height))
    (define (stop-of entry)
      (hash-ref stops (span-of entry)))
    (and (same-items? (placed-item-item entry) (placed-item-item other))
         (or (not (stop-of entry)) (not (stop-of other))
             (same-items? (stop-of entry) (stop-of other)))))
  ;; Sets the voice of an entry, and returns whether it is written.
  (define (decide! entry)
    (define others (collected groups (sharing-key entry)))
    (define line (placed-item-line entry))
    (cond
     ((placed-item-in-cue entry)
      (set-placed-item-voice! entry (and (not has-drums?) line))
      #t)
     ((not (eq? entry (find (lambda (other)
                              (and (not (placed-item-in-cue other))
                                   (same? other entry)))
                            others)))
      #f)
     (else
      (if (and line (not has-drums?)
               (any (lambda (other)
                      (and (not (memv (placed-item-line other)
                                      (list #f line)))
                           (not (same? other entry))))
                    others))
          (set-placed-item-voice! entry line))
      #t)))
  (for-each (lambda (entry)
              (if (stop? entry)
                  (if (span-of entry)
                      (hash-set! stops (span-of entry)
                                 (placed-item-item entry)))
                  (collect! groups (sharing-key entry) entry)))
            entries)
  (let ((starts (filter decide! (remove stop? entries))))
    (for-each (lambda (entry)
                (if (span-of entry)
                    (hash-set! lines (span-of entry)
                               (list (placed-item-voice entry)))))
              starts)
    ;; The end of a line follows its start.
    (append starts
            (filter (lambda (entry)
                      (define found
                        (and (stop? entry) (hash-ref lines (span-of entry))))
                      (if found (set-placed-item-voice! entry (car found)))
                      found)
                    entries))))

;;; =======================================================================
;;; Items that are one element
;;; =======================================================================

;; Joins items of two kinds that have the same time.  The first of the one kind
;; gets a property of the first of the other, which then goes.  Further ones
;; stay as they are.  Name is that of the property.
(define (join-at-time items kind other-kind name)
  (define firsts (make-hash-table))
  (define (first-of kind item)
    (hash-ref firsts (cons kind (item-time item))))
  (for-each (lambda (item)
              (define key (cons (item-kind item) (item-time item)))
              (if (not (hash-ref firsts key)) (hash-set! firsts key item)))
            (items-of items kind other-kind))
  (filter-map
   (lambda (item)
     (define owner (first-of kind item))
     (define other (first-of other-kind item))
     (cond ((and other (eq? item owner))
            (item-with item name (item-ref other name)))
           ((and owner (eq? item other)) #f)
           (else item)))
   items))

;; Makes one change of a pedal with a line that is released and pressed at one
;; time.  All its lines then have the same span.
(define (join-pedals items)
  (define ends (make-hash-table))
  (define first-spans (make-hash-table))
  ;; Whether an item is the end of a pedal line.
  (define (line? item)
    (and (memq (item-kind item) '(sustain sostenuto))
         (memq (item-ref item 'style) '(bracket mixed))))
  (define (key item type)
    (list (item-kind item) type (item-now item)))
  (define (first-span span)
    (hash-ref first-spans span span))
  (define (join item)
    (define start? (eq? (item-ref item 'type) 'start))
    (define span (item-ref item 'span))
    (define other (hash-ref ends (key item (if start? 'stop 'start))))
    (cond
     ((not other) (item-with item 'span (first-span span)))
     ((not start?) #f)
     (else
      (hash-set! first-spans span (first-span (item-ref other 'span)))
      (item-with item 'type 'change 'side #f 'span (first-span span)))))
  (for-each (lambda (item)
              (if (line? item)
                  (hash-set! ends (key item (item-ref item 'type)) item)))
            items)
  (filter-map (lambda (item) (if (line? item) (join item) item))
              (stable-sort items (lambda (a b)
                                   (now<? (item-now a) (item-now b))))))

;;; =======================================================================
;;; Figured bass
;;; =======================================================================

;; Returns the figures of all lines in the order of their times.  Those at one
;; time are one item, which lasts until the next at most.
(define (join-figures items)
  (define (values-of group name)
    (map (cut item-ref <> name) group))
  (define (join group following)
    (define time (item-time (first group)))
    (define longest (apply max (values-of group 'length)))
    (item-with (first group)
               'figures (append-map (lambda (figures) (or figures '()))
                                    (values-of group 'figures))
               'length (if following
                           (min longest
                                (- (item-time (first following)) time))
                           longest)
               'parentheses
               (every identity (values-of group 'parentheses))))
  (define groups (runs (keyed-sort items item-time) item-time))
  (if (null? groups)
      '()
      (map join groups (append (cdr groups) '(#f)))))
