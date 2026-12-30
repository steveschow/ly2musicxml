;;;; Makes the <direction> elements: texts, dynamics, speeds and the lines that
;;;; are not part of a note.

(define-module (scm writing directions)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm writing pitches)
  #:export (font-attributes direction-element))

;;; =======================================================================
;;; Pieces of a text
;;; =======================================================================

;; The dynamics that have an element of their own.
(define dynamics
  (string-split
   (string-append "p pp ppp pppp ppppp pppppp f ff fff ffff fffff ffffff "
                  "mp mf sf sfp sfpp fp rf rfz sfz sffz fz n pf sfzp")
   #\space))

;; Each enclosure, by the frame around a text.
(define enclosures '((box . rectangle) (circle . circle) (oval . oval)))

;; Returns the attributes for italic and bold.
(define (font-attributes styles)
  `((font-style ,(and (memq 'italic styles) "italic"))
    (font-weight ,(and (memq 'bold styles) "bold"))))

;; Returns the name of the frame around a text, or #f.
(define (enclosure styles)
  (any (lambda (row) (and (memq (car row) styles) (cdr row))) enclosures))

;; Returns the elements for the note of a metronome mark.
(define (beat-elements written)
  `((beat-unit ,(type-name written))
    ,(make-list (written-dots written) '(beat-unit-dot))))

;; Returns a number of a tempo as text, with at most 4 decimals.
(define (tempo-text number)
  (let ((rounded (/ (round (* 10000 number)) 10000)))
    (number->string (if (integer? rounded)
                        rounded
                        (exact->inexact rounded)))))

;; Returns the element for a speed.
(define (metronome-element speed color)
  (define low (tempo-text (metronome-low speed)))
  (define high (and (metronome-high speed)
                    (tempo-text (metronome-high speed))))
  `(metronome (@ (parentheses ,(metronome-parentheses speed)) (color ,color))
              ,(beat-elements (metronome-written speed))
              (per-minute ,(if high (format #f "~a-~a" low high) low))))

;; Returns the element for a note in an equation of rhythms.
(define (metronome-note sign)
  (define written (sign-written sign))
  (define tuplet (sign-tuplet sign))
  `(metronome-note
    (metronome-type ,(type-name written))
    ,(make-list (written-dots written) '(metronome-dot))
    ,(enumerate (lambda (number level)
                  `(metronome-beam (@ (number ,number)) ,level))
                (sign-levels sign) 1)
    ,(map (lambda (type) `(metronome-tied (@ (type ,type)))) (sign-ties sign))
    ,(and tuplet
          `(metronome-tuplet
            (@ (type ,(sign-tuplet-type tuplet)))
            (actual-notes ,(sign-tuplet-actual tuplet))
            (normal-notes ,(sign-tuplet-normal tuplet))))))

;; Returns the element for an equation of notes.  With one note on each side it
;; has a simple form.
(define (equation-element sides color)
  (define left (first sides))
  (define right (second sides))
  `(metronome (@ (color ,color))
              ,(if (= (length left) (length right) 1)
                   (map (compose beat-elements sign-written)
                        (append left right))
                   (list (map metronome-note left)
                         '(metronome-relation "equals")
                         (map metronome-note right)))))

(define (dynamic-element name color)
  `(dynamics (@ (color ,color))
             ,(if (member name dynamics)
                  (list (string->symbol name))
                  `(other-dynamics ,name))))

;; Returns the element for the pedals of a harp.
(define (harp-element alterations color)
  `(harp-pedals (@ (color ,color))
                ,(map (lambda (step alteration)
                        `(pedal-tuning (pedal-step ,step)
                                       (pedal-alter ,alteration)))
                      '(D C B E F G A) alterations)))

;; Returns the element for a piece of a text, or #f.
(define (piece-element piece color)
  (define value (piece-value piece))
  (define styles (piece-styles piece))
  (case (piece-kind piece)
    ((words)
     `(words (@ ,(font-attributes styles) (enclosure ,(enclosure styles))
                (color ,color))
             ,value))
    ((symbol)
     `(symbol (@ (enclosure ,(enclosure styles)) (color ,color)) ,value))
    ((dynamic) (dynamic-element value color))
    ((metronome) (metronome-element value color))
    ((equation) (equation-element value color))
    ((harp) (harp-element value color))
    (else #f)))

;;; =======================================================================
;;; Texts
;;; =======================================================================
;;;
;;; The procedures for texts return a list with the content of each
;;; <direction-type>.

;; Returns the types for a text: words and symbols together, and everything
;; else on its own.
(define (text-types pieces color)
  (define (joined? piece)
    (->bool (memq (piece-kind piece) '(words symbol))))
  (append-map
   (lambda (run)
     (define made (filter-map (cut piece-element <> color) run))
     (if (joined? (first run)) (list made) (map list made)))
   (runs pieces joined?)))

;; Returns the types for a text of only segnos or only codas, which are
;; elements of their own, or #f.
(define (sign-types pieces color)
  (define (only? symbols)
    (every (lambda (piece)
             (and (eq? (piece-kind piece) 'symbol)
                  (member (piece-value piece) symbols)))
           pieces))
  (define name
    (cond ((null? pieces) #f)
          ((only? '("segno")) 'segno)
          ((only? '("coda" "codaSquare")) 'coda)
          (else #f)))
  (and name (list (map (const `(,name (@ (color ,color)))) pieces))))

(define (words-types item)
  (define pieces (item-ref item 'text))
  (define color (item-ref item 'color))
  (or (sign-types pieces color) (text-types pieces color)))

(define (rehearsal-types item)
  (define pieces (item-ref item 'text))
  (define (rehearsal piece)
    (define styles (piece-styles piece))
    `(rehearsal (@ ,(font-attributes styles)
                   (enclosure ,(or (enclosure styles) "none"))
                   (color ,(item-ref item 'color)))
                ,(piece-value piece)))
  (if (every (lambda (piece) (eq? (piece-kind piece) 'words)) pieces)
      (list (map rehearsal pieces))
      (words-types item)))

;;; =======================================================================
;;; Lines
;;; =======================================================================
;;;
;;; These procedures get the item and the number of its line.

(define (start? item)
  (eq? (item-ref item 'type) 'start))

(define (hairpin-types item number)
  `(((wedge (@ (type ,(if (start? item) (item-ref item 'grow) "stop"))
               (number ,number) (niente ,(item-ref item 'niente))
               (color ,(item-ref item 'color)))))))

;; Returns the types for an end of a line with its text before it.  Line is the
;; element for that end.
(define (text-line-types item line)
  (append (text-types (or (item-ref item 'text) '()) (item-ref item 'color))
          (list (list line))))

(define (dashes-types item number)
  (text-line-types
   item `(dashes (@ (type ,(item-ref item 'type)) (number ,number)
                    (color ,(item-ref item 'color))))))

;; Returns the types for an end of a text with another line than dashes.
(define (bracket-types item number)
  (text-line-types
   item `(bracket (@ (type ,(item-ref item 'type)) (number ,number)
                     (line-end "none") (line-type ,(item-ref item 'line))
                     (color ,(item-ref item 'color))))))

;; Returns the types for an end of an octave line.  Its type says where the
;; written notes are, which is the other way.
(define (octave-types item number)
  (define octaves (item-ref item 'number))
  `(((octave-shift (@ (type ,(cond ((not (start? item)) "stop")
                                   ((positive? octaves) "down")
                                   (else "up")))
                      (number ,number) (size ,(1+ (* 7 (abs octaves))))
                      (color ,(item-ref item 'color)))))))

;; Returns the types for a sign or line of a pedal.
(define (pedal-types item number)
  (define style (item-ref item 'style))
  (define sostenuto?
    (and (eq? (item-kind item) 'sostenuto) (start? item)))
  `(((pedal (@ (type ,(if sostenuto? "sostenuto" (item-ref item 'type)))
               (number ,number)
               (line ,(if (memq style '(bracket mixed)) "yes" "no"))
               (sign ,(if (eq? style 'bracket) "no" "yes"))
               (color ,(item-ref item 'color)))))))

;;; =======================================================================
;;; Directions
;;; =======================================================================

;; A procedure for each kind of text, and one for each kind of line.
(define texts
  `((words . ,words-types) (rehearsal . ,rehearsal-types)
    (dynamic . ,words-types) (tempo . ,words-types)))
(define lines
  `((hairpin . ,hairpin-types) (dashes . ,dashes-types)
    (bracket . ,bracket-types) (octave-line . ,octave-types)
    (sustain . ,pedal-types) (sostenuto . ,pedal-types)))

;; Returns an element with its height, after its other attributes.
(define (with-height element height)
  (define content (cdr element))
  (define attributes?
    (and (pair? content) (pair? (car content)) (eq? (caar content) '@)))
  `(,(car element)
    (@ ,@(if attributes? (cdar content) '()) (default-y ,height))
    ,@(if attributes? (cdr content) content)))

;; Returns the <direction> for an item, or only its <sound> when it has nothing
;; to print, or #f.  Number is that of its line, or #f; voice and staff are the
;; numbers that are written, or #f.
(define (direction-element item number voice staff)
  (define kind (item-kind item))
  (define height (item-ref item 'height))
  (define speed (item-ref item 'speed))
  (define sound-attributes (item-ref item 'sound))
  (define sound
    (and (or speed sound-attributes)
         `(sound (@ (tempo ,(and speed (tempo-text speed)))
                   ,(or sound-attributes '())))))
  (define types
    (cond ((assq-ref texts kind) => (lambda (types-of) (types-of item)))
          ((assq-ref lines kind)
           => (lambda (types-of) (if number (types-of item number) '())))
          ((memq kind '(sound speed)) '())
          (else (error "no element for an item of the kind" kind))))
  (if (null? types)
      sound
      `(direction (@ (placement ,(item-ref item 'side))
                     (directive ,(eq? kind 'tempo)))
                  ,(map (lambda (content)
                          `(direction-type
                            ,(if height
                                 (map (cut with-height <> height) content)
                                 content)))
                        types)
                  ,(and voice `(voice ,voice))
                  ,(and staff `(staff ,staff))
                  ,sound)))
