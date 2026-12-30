;;;; Makes the <notations> of a note.
;;;;
;;;; marks has a row for each mark that LilyPond knows by a name, and notations
;;;; one for each other kind of item.  A row names the group inside <notations>
;;;; in which the element stands, or none when it stands there directly.

(define-module (scm writing notations)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm writing pitches)
  #:use-module (scm writing spans)
  #:export (notations-element))

;;; =======================================================================
;;; Marks
;;; =======================================================================

;; The group, the name of the element and its own attributes for each mark.
(define marks
  '((accent articulations accent)
    (staccato articulations staccato)
    (tenuto articulations tenuto)
    (staccatissimo articulations staccatissimo)
    (marcato articulations strong-accent)
    (portato articulations detached-legato)
    (espressivo articulations soft-accent)
    (upbow technical up-bow)
    (downbow technical down-bow)
    (flageolet technical harmonic)
    (open technical open-string)
    (halfopen technical half-muted)
    (stopped technical stopped)
    (snappizzicato technical snap-pizzicato)
    (thumb technical thumb-position)
    (heel technical heel)
    (lheel technical heel)
    (rheel technical heel)
    (varheel technical heel)
    (toe technical toe)
    (ltoe technical toe)
    (rtoe technical toe)
    (vartoe technical toe)
    (trill ornaments trill-mark)
    (turn ornaments turn)
    (reverseturn ornaments inverted-turn)
    (haydnturn ornaments haydn)
    (slashturn ornaments turn (slash "yes"))
    (prall ornaments inverted-mordent)
    (mordent ornaments mordent)
    (prallprall ornaments inverted-mordent (long "yes"))
    (bachschleifer ornaments schleifer)))

;; On a wind instrument and on a drum an open mark is not an open string.
(define blown-open '(technical open))

(define fermatas
  '((fermata . "normal") (shortfermata . "angled")
    (veryshortfermata . "double-angled") (longfermata . "square")
    (verylongfermata . "double-square") (henzeshortfermata . "half-curve")
    (henzelongfermata . "double-dot")))

;; The symbols of marks that have no element of their own.
(define symbols
  '((prallmordent . "ornamentPrecompTrillWithMordent")
    (signumcongruentiae . "mensuralSignumUp")))

;; Returns the group and the element for the name of a mark that has no row.
;; The element has the name as its text.
(define (other-mark name)
  (define text (symbol->string name))
  (cond
   ((any (cut string-contains text <>) '("prall" "mordent" "turn"))
    '(ornaments other-ornament))
   ((memq name '(halfopenvertical heelcircle)) '(technical other-technical))
   (else '(articulations other-articulation))))

;; Returns a pair of the group and the element for a mark.  Blown says that an
;; open mark is no open string.
(define (mark-notation item blown?)
  (define name (item-ref item 'name))
  (define side (item-ref item 'side))
  (define color (item-ref item 'color))
  (define known (assq-ref marks name))
  (define row
    (cond ((and blown? (eq? name 'open)) blown-open)
          (else (or known (other-mark name)))))
  (define content
    (cond ((eq? name 'flageolet) '(natural))
          (known #f)
          (else name)))
  (if (assq name fermatas)
      `(none . (fermata (@ (color ,color)
                           (type ,(and (eq? side 'below) "inverted")))
                        ,(assq-ref fermatas name)))
      `(,(first row) . (,(second row)
                        (@ (placement ,side) (color ,color)
                           (smufl ,(assq-ref symbols name)) ,(cddr row))
                        ,content))))

;;; =======================================================================
;;; Other kinds of items
;;; =======================================================================
;;;
;;; Each procedure gets the item, the number of its line, or #f, and a
;;; procedure for warnings.  It returns the element, a list of elements or #f.

;; Returns the attributes that most elements have.
(define (common item number)
  `((placement ,(item-ref item 'side)) (number ,number)
    (color ,(item-ref item 'color))))

;; Returns the type of the end of a line, and at its start its look.
(define (line-attributes item)
  (define type (item-ref item 'type))
  `((type ,type) (line-type ,(and (eq? type 'start) (item-ref item 'line)))))

;; Makes a procedure for a line whose element has only attributes.
(define (make-line name)
  (lambda (item number warn)
    `(,name (@ ,(line-attributes item) ,(common item number)))))

;; Makes a procedure for an element with the text of the item.
(define (make-text name)
  (lambda (item number warn)
    `(,name (@ ,(common item number)) ,(item-ref item 'text))))

;; Returns the sign of a tie, unless LilyPond does not print it.
(define (make-tie item number warn)
  (and (not (item-ref item 'hidden))
       `(tied (@ ,(line-attributes item) ,(common item number)))))

;; Makes a procedure for a tie with one end.
(define (make-half-tie type)
  (lambda (item number warn)
    `(tied (@ (type ,type) ,(common item number)))))

;; Returns the element for a glissando: a wavy one has its own name.
(define (make-glissando item number warn)
  `(,(line-pool item) (@ ,(line-attributes item) ,(common item number))))

(define (make-arpeggio item number warn)
  `(arpeggiate (@ (direction ,(item-ref item 'direction))
                  ,(common item number))))

;; Returns the element for an end of the bracket before a chord.
(define (make-non-arpeggio item number warn)
  `(non-arpeggiate (@ (type ,(item-ref item 'end)) ,(common item number))))

;; Returns the elements for an end of a trill line.
(define (make-trill item number warn)
  (define semitones (item-ref item 'semitones))
  (define alteration (item-ref item 'alteration))
  (define step
    (assv-ref '((0 . "unison") (1 . "half") (2 . "whole")) semitones))
  (define line
    `(wavy-line (@ (type ,(item-ref item 'type)) ,(common item number))))
  (if (and semitones (not step))
      (warn "the interval of a trill is not exported"))
  (if (eq? (item-ref item 'type) 'start)
      (list `(trill-mark (@ (placement ,(item-ref item 'side))
                            (color ,(item-ref item 'color))
                            (trill-step ,step)))
            (and alteration `(accidental-mark ,(accidental-name alteration)))
            line)
      line))

;; Returns the element for an accidental above or below the note.
(define (make-accidental-mark item number warn)
  `(accidental-mark (@ ,(common item number))
                    ,(accidental-name (item-ref item 'alteration))))

;; Returns the element for an end of a tuplet.  It has no color of its own, but
;; its numbers do.
(define (make-tuplet item number warn)
  (define (number-element name key)
    (define value (item-ref item key))
    (and value
         `(,name (tuplet-number (@ (color ,(item-ref item 'color)))
                                ,value))))
  `(tuplet (@ (type ,(item-ref item 'type)) (placement ,(item-ref item 'side))
              (number ,number) (bracket ,(item-ref item 'bracket))
              (show-number ,(item-ref item 'number)))
           ,(number-element 'tuplet-actual 'actual)
           ,(number-element 'tuplet-normal 'normal)))

;; Returns the element for a tremolo on one note.
(define (make-tremolo item number warn)
  `(tremolo (@ (type "single") ,(common item number))
            ,(item-ref item 'strokes)))

;; Returns the element for a tremolo between two notes.
(define (make-note-tremolo item number warn)
  `(tremolo (@ (type ,(item-ref item 'type))) ,(item-ref item 'strokes)))

(define (make-bend item number warn)
  (define form (item-ref item 'form))
  `(bend (@ (color ,(item-ref item 'color)))
         (bend-alter ,(item-ref item 'semitones))
         ,(and form (list form))))

;; Returns the element for a note that is touched for a harmonic.
(define (make-harmonic item number warn)
  `(harmonic (@ ,(common item number)) (touching-pitch)))

(define (make-breath item number warn)
  `(breath-mark (@ ,(common item number))
                ,(assq-ref '((comma . "comma") (tickmark . "tick")
                             (upbow . "upbow"))
                           (item-ref item 'type))))

(define (make-caesura item number warn)
  `(caesura (@ ,(common item number))
            ,(if (eq? (item-ref item 'type) 'curvedcaesura)
                 "curved"
                 "normal")))

;; Returns the element for a fall or doit.
(define (make-bend-after item number warn)
  `(,(if (eq? (item-ref item 'direction) 'up) 'doit 'falloff)
    (@ ,(common item number))))

;; The kinds of items that are written elsewhere in the <note>.
(define not-notations
  '(accidental beam cue height hidden lyric notehead parentheses rest slash
    stem))

;; The group and the procedure for each kind of item.
(define notations
  `((tie none ,make-tie)
    (let-ring none ,(make-half-tie "let-ring"))
    (repeat-tie none ,(make-half-tie "stop"))
    (slur none ,(make-line 'slur))
    (glissando none ,make-glissando)
    (arpeggio none ,make-arpeggio)
    (non-arpeggio none ,make-non-arpeggio)
    (accidental-mark none ,make-accidental-mark)
    (tuplet none ,make-tuplet)
    (trill ornaments ,make-trill)
    (tremolo ornaments ,make-tremolo)
    (note-tremolo ornaments ,make-note-tremolo)
    (bend technical ,make-bend)
    (harmonic technical ,make-harmonic)
    (fingering technical ,(make-text 'fingering))
    (string technical ,(make-text 'string))
    (tab-string technical ,(make-text 'string))
    (fret technical ,(make-text 'fret))
    (pluck technical ,(make-text 'pluck))
    (breath articulations ,make-breath)
    (caesura articulations ,make-caesura)
    (bend-after articulations ,make-bend-after)))

;;; =======================================================================
;;; All notations of a note
;;; =======================================================================

;; Returns items so that lines end before others start, but one that starts and
;; ends at the same note starts first.
(define (in-line-order items)
  (define starting
    (filter-map (lambda (item)
                  (and (eq? (item-ref item 'type) 'start)
                       (item-ref item 'span)))
                items))
  (define (rank item)
    (define span (item-ref item 'span))
    (cond
     ;; It is the end of a tie, and another tie can start at the note.
     ((eq? (item-kind item) 'repeat-tie) -1)
     ((not span) 0)
     ((not (eq? (item-ref item 'type) 'stop)) 1)
     ((member span starting) 2)
     (else 0)))
  (keyed-sort items rank))

;; Returns the <notations> for the items of a note, or #f without any.
;; Number-of gives the number of the line of an item, and blown says that an
;; open mark is no open string.
(define (notations-element items number-of blown? warn)
  ;; Returns a pair of the group and what is made of an item, or #f.
  (define (make-row item)
    (define kind (item-kind item))
    (define number (number-of item))
    (cond
     ((eq? kind 'mark) (mark-notation item blown?))
     ((memq kind not-notations) #f)
     ;; A line for which there is no number is left out.
     ((and (item-ref item 'span) (not number)) #f)
     (else
      (let* ((row (or (assq-ref notations kind)
                      (error "no notation for an item of the kind" kind)))
             (made ((second row) item number warn)))
        (and made (cons (first row) made))))))
  (define rows (filter-map make-row (in-line-order items)))
  (define (group name)
    (filter-map (lambda (row) (and (eq? (car row) name) (cdr row))) rows))
  (and (pair? rows)
       `(notations ,(group 'none)
                   ,(map (lambda (name)
                           (define content (group name))
                           (and (pair? content) `(,name ,content)))
                         '(ornaments technical articulations)))))
