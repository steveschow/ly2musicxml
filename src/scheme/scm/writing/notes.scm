;;;; Makes the <note> elements.

(define-module (scm writing notes)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm arranging instruments)
  #:use-module (scm arranging pieces)
  #:use-module (scm arranging places)
  #:use-module (scm writing directions)
  #:use-module (scm writing notations)
  #:use-module (scm writing pitches)
  #:export (piece-elements instrument-id))

;;; =======================================================================
;;; Noteheads and places
;;; =======================================================================

;; LilyPond's styles of noteheads.  Those not here change only the drawing.
(define noteheads
  '((cluster . "cluster") (cross . "x") (xcircle . "circle-x")
    (diamond . "diamond") (triangle . "triangle") (slash . "slash")))

;; The names of the shapes in solmization, which LilyPond has in several looks.
(define shapes
  '(("do" . "do") ("re" . "re") ("mi" . "mi") ("fa" . "fa") ("sol" . "so")
    ("la" . "la") ("ti" . "ti")))
(define shape-looks '("Thin" "Mirror" "Funk" "Walker"))

;; Returns the name for a style of LilyPond, or #f.  Written is the written
;; value of the note, or #f.
(define (notehead-name style written)
  (define text (if style (symbol->string style) ""))
  (define look (find (cut string-suffix? <> text) shape-looks))
  (cond
   ((assq-ref noteheads style))
   ((string-prefix? "harmonic" text) "diamond")
   ;; Old notation has diamonds from the whole note on.
   ((or (string-suffix? "mensural" text) (string-prefix? "petrucci" text))
    (and written (>= (written-log written) 0) "diamond"))
   (else
    (assoc-ref shapes
               (if look
                   (string-drop-right text (string-length look))
                   text)))))

;; The height of the note on the line of each clef.  Others have no pitches.
(define clef-heights '((G . 32) (F . 24) (C . 28)))

;; The height of the lowest line without such a clef: E4.
(define lowest-line 30)

;; Returns the height of the note on the line of a clef, or #f when its lines
;; have no pitches.  Clef can be #f.
(define (clef-height clef)
  (and clef (assq-ref clef-heights (clef-sign clef))))

;; Whether a note is written as <unpitched>: one with a place of its own that
;; is a drum or has a clef without pitches.
(define (unpitched? note clef)
  (and (note-place note)
       (not (and (note-pitch note) (clef-height clef)))))

;; Returns the <pitch> or <unpitched> for a note that is printed at a place of
;; its own.  It is a pitch when the clef has pitches, and its own pitch when
;; that is its place.
(define (place-element note clef)
  (define place (note-place note))
  (define base
    (if (clef-height clef)
        (- (+ (clef-height clef) (* 7 (clef-octaves clef)))
           (clef-position clef)
           (1- (clef-lines clef)))
        lowest-line))
  (define height
    (+ (staff-place-position place) (staff-place-middle place) base))
  (define printed
    (make-pitch (floor-remainder height 7) 0 (floor-quotient height 7)))
  (cond
   ((unpitched? note clef) `(unpitched ,(pitch-elements printed 'display-)))
   ((= (pitch-height (note-pitch note)) height)
    `(pitch ,(pitch-elements (note-pitch note))))
   (else `(pitch ,(pitch-elements printed)))))

;;; =======================================================================
;;; Tremolos and lyrics
;;; =======================================================================

;; Returns the items of a piece with the strokes of its tremolos.  The strokes
;; of a tremolo and the flags of a note give the speed together, and a piece of
;; a note can have other flags than the note.
(define (with-strokes items piece)
  (define own
    (if (chord-piece-written piece)
        (written-flags (chord-piece-written piece))
        0))
  (define (with-own item strokes)
    (and (positive? strokes) (item-with item 'strokes strokes)))
  (filter-map
   (lambda (item)
     (case (item-kind item)
       ((tremolo)
        (with-own item
                  (- (+ (item-ref item 'strokes)
                        (written-flags
                         (chord-written (chord-piece-chord piece))))
                     own)))
       ((note-tremolo)
        (with-own item (- (integer-length (item-ref item 'tremolo)) 3 own)))
       (else item)))
   items))

;; Returns the <lyric> for a syllable.  Extends says that an extender starts at
;; it.
(define (syllable-element item extends?)
  (define fonts (font-attributes (item-ref item 'styles)))
  (define before? (item-ref item 'before))
  (define after? (item-ref item 'after))
  (define texts
    (append-map (lambda (text)
                  `((elision "\u203f") (text (@ ,fonts) ,text)))
                (item-ref item 'texts)))
  `(lyric (@ (number ,(item-ref item 'number))
             (placement ,(item-ref item 'side))
             (color ,(item-ref item 'color)))
          (syllabic ,(cond ((and before? after?) "middle")
                           (before? "end")
                           (after? "begin")
                           (else "single")))
          ;; An elision stands only between two texts.
          ,(if (null? texts) '() (cdr texts))
          ,(and extends?
                `(extend (@ (type "start")
                            (color ,(item-ref item 'extend-color)))))))

;; Returns the <lyric> elements of a note.  An extender that ends on its own
;; note is left out.
(define (lyric-elements items)
  ;; Whether any item has a type and the number of another.
  (define (other? item type)
    (any (lambda (other)
           (and (eq? (item-ref other 'type) type)
                (equal? (item-ref other 'number) (item-ref item 'number))))
         items))
  (filter-map
   (lambda (item)
     (cond
      ((not (item-ref item 'type))
       (syllable-element item (and (item-ref item 'extends)
                                   (not (other? item 'stop)))))
      ((other? item #f) #f)
      (else
       `(lyric (@ (number ,(item-ref item 'number))
                  (placement ,(item-ref item 'side)))
               (extend (@ (type "stop") (color ,(item-ref item 'color))))))))
   (keyed-sort items (cut item-ref <> 'number))))

;;; =======================================================================
;;; The parts of a note
;;; =======================================================================

;; The largest number of a beam that MusicXML has.
(define most-beams 8)

;; What all notes of a part have in common: the ID of the part, its
;; instruments, whether the part has a list of them, the divisions of a quarter
;; note, the procedure that gives the number of a line, an alist of the
;; options, and the procedure for warnings.
(define-object note-writer
  part-id instruments listed divisions number-of options warn)

;; Returns the ID of an instrument of a part.
(define (instrument-id part-id number)
  (format #f "~a-I~a" part-id number))

;; Whether an option wants a beam or the direction of a stem.
(define (wanted? writer option item)
  (case (assq-ref (note-writer-options writer) option)
    ((all) #t)
    ((written) (item-ref item 'written))
    (else #f)))

;; Returns the tie items of a note, with those between its pieces.  Note is #f
;; for a rest.
(define (tie-items piece note items)
  (define clef (chord-piece-clef piece))
  ;; In tablature the tie between two pieces is not printed.
  (define hidden? (and clef (eq? (clef-sign clef) 'TAB)))
  (define (between type)
    (list (build-item 'tie #f 'type type 'hidden hidden?)))
  (append (if (and note (not (chord-piece-first piece))) (between 'stop) '())
          (items-of items 'tie)
          (if (and note (not (chord-piece-last piece)))
              (between 'start)
              '())))

;; Returns the element for the pitch of a note, or for a rest.  Height is the
;; item for a rest that is typed at a pitch, or #f.
(define (pitch-element piece note height)
  (define rest-pitch
    (and height
         (set-fields (item-ref height 'pitch) ((pitch-alteration) 0))))
  (cond
   ((not note)
    `(rest (@ (measure ,(eq? (chord-kind (chord-piece-chord piece))
                             'bar-rest)))
           ,(and rest-pitch (pitch-elements rest-pitch 'display-))))
   ((note-place note) (place-element note (chord-piece-clef piece)))
   (else `(pitch ,(pitch-elements (note-pitch note))))))

;; Returns the element for an accidental, or #f.  Notes that are printed at one
;; place can have several, but MusicXML allows one.
(define (accidental-element accidentals warn)
  (if (> (length accidentals) 1)
      (warn "only one of several accidentals at a note is exported"))
  (and (pair? accidentals)
       (let ((item (first accidentals)))
         `(accidental (@ (parentheses ,(item-ref item 'parentheses))
                         (color ,(item-ref item 'color)))
                      ,(accidental-name (item-ref item 'alteration))))))

;; Returns the element that names the instrument of a note, or #f when the part
;; itself says it.
(define (instrument-element writer piece note)
  (define instruments (note-writer-instruments writer))
  (and (or (several-instruments? instruments)
           (and (note-writer-listed writer)
                (unpitched? note (chord-piece-clef piece))))
       `(instrument
         (@ (id ,(instrument-id (note-writer-part-id writer)
                                (instrument-number instruments note)))))))

;; Whether an open mark on a note is not an open string: on a drum and on the
;; brass, which General MIDI counts from 56 to 63.
(define (blown? writer note)
  (define instruments (note-writer-instruments writer))
  (define instrument
    (list-ref (instruments-written instruments)
              (1- (instrument-number instruments note))))
  (or (instrument-drum instrument)
      (string-prefix? "brass." (or (instrument-sound instrument) ""))
      (<= 56 (or (instrument-program instrument) 0) 63)))

;; Returns the element for the ratio of a tuplet, or #f.
(define (ratio-element ratio)
  (define actual (ratio-actual ratio))
  (define normal (ratio-normal ratio))
  (and (not (= actual normal 1))
       `(time-modification (actual-notes ,actual) (normal-notes ,normal))))

;; Returns the element for a stem, or #f.  Stem is the item, or #f.
(define (stem-element writer written stem)
  (and stem (>= (written-log written) 1)
       (let ((direction (item-ref stem 'direction)))
         (and (or (eq? direction 'none) (wanted? writer 'musicxmlStems stem))
              `(stem (@ (color ,(item-ref stem 'color))) ,direction)))))

;; Returns the element for a notehead that is not an ordinary one, or #f.
;; Notehead, parentheses and harmonic are the items, or #f.
(define (notehead-element written notehead parentheses harmonic)
  (define name
    (and notehead (notehead-name (item-ref notehead 'style) written)))
  (define color (and notehead (item-ref notehead 'color)))
  (and (or name color parentheses harmonic)
       `(notehead (@ (parentheses ,(->bool parentheses)) (color ,color))
                  ,(cond (name name)
                         (harmonic "diamond")
                         (else "normal")))))

;; Returns the elements for the beams at a chord.  Beam is the item, or #f.
(define (beam-elements writer piece beam)
  (define levels (chord-piece-levels piece))
  (if (and levels (wanted? writer 'musicxmlBeams beam))
      (enumerate (lambda (number level)
                   `(beam (@ (number ,number)
                             (fan ,(and (equal? level "begin")
                                        (item-ref beam 'fan)))
                             (color ,(item-ref beam 'color)))
                          ,level))
                 (take levels (min most-beams (length levels))) 1)
      '()))

;;; =======================================================================
;;; Notes
;;; =======================================================================

;; Returns the element for a note or rest.  Entry is that of its piece.  Note
;; is #f for a rest, and own-items are those of the note at this piece.  First
;; says that it is the first note of the chord, which has the items of the
;; chord.
(define (note-element writer entry note own-items first?)
  (define warn (note-writer-warn writer))
  (define divisions (note-writer-divisions writer))
  (define piece (entry-content entry))
  (define chord (chord-piece-chord piece))
  (define grace? (grace-chord? chord))
  (define written (chord-piece-written piece))
  (define chord-items
    (if first?
        (chord-piece-items piece)
        (apply items-of (chord-piece-items piece) chord-wide)))
  (define items (append own-items chord-items))
  ;; Returns the item of a kind, first that of the note itself.
  (define (find-own kind)
    (or (find-item own-items kind) (find-item chord-items kind)))
  (define type (and written (type-name written)))
  (define ties (tie-items piece note items))
  (define cue? (and note (find-own 'cue)))
  (define rest (find-own 'rest))
  (define others (with-strokes (items-without items 'tie) piece))
  (if (and written (not type))
      (warn (string-append "a note value that has no name in MusicXML is "
                           "written without it")))
  `(note
    (@ (print-object ,(and (find-own 'hidden) "no"))
       (color ,(and rest (item-ref rest 'color))))
    ,(and grace? `(grace (@ (slash ,(->bool (find-own 'slash))))))
    ,(and cue? '(cue))
    ,(and (not first?) '(chord))
    ,(pitch-element piece note (find-own 'height))
    ,(and (not grace?)
          `(duration ,(* 4 divisions (chord-piece-duration piece))))
    ,(and (not cue?)
          (map (lambda (type)
                 (and (any (lambda (tie) (eq? (item-ref tie 'type) type)) ties)
                      `(tie (@ (type ,type)))))
               '(stop start)))
    ,(and note (instrument-element writer piece note))
    (voice ,(entry-voice entry))
    ,(and type
          `((type (@ (size ,(and cue? "cue"))) ,type)
            ,(make-list (written-dots written) '(dot))))
    ,(accidental-element (items-of items 'accidental) warn)
    ,(ratio-element (chord-ratio chord))
    ,(and written (stem-element writer written (find-own 'stem)))
    ,(notehead-element written (find-own 'notehead) (find-own 'parentheses)
                       (find-own 'harmonic))
    ,(and (entry-staff entry) `(staff ,(entry-staff entry)))
    ,(and first? (beam-elements writer piece (find-own 'beam)))
    ,(notations-element (append ties others) (note-writer-number-of writer)
                        (and note (blown? writer note)) warn)
    ,(lyric-elements (items-of items 'lyric))))

;; Returns the elements for the notes of a chord-piece, or for its rest.
(define (piece-elements writer entry)
  (define notes (chord-piece-notes (entry-content entry)))
  (enumerate (lambda (index row)
               (note-element writer entry (car row) (cdr row) (zero? index)))
             (if (null? notes) '((#f)) notes)))
