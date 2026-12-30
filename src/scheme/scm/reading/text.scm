;;;; Takes the texts of LilyPond apart into the pieces of an item.
;;;;
;;;; A text is a string or a markup, which is a command with arguments that can
;;;; be texts again.  read-markup turns it into a list of pieces, by a table
;;;; that says what each command does.  The other procedures then join the
;;;; pieces and find metronome marks and note equations among them.
;;;;
;;;; The kinds of pieces, and their values:
;;;;
;;;;   words      a string
;;;;   dynamic    a string in the font for dynamics
;;;;   symbol     the SMuFL name of a symbol
;;;;   signs      a list of <sign>: notes and rests
;;;;   metronome  a <metronome>
;;;;   equation   a list of two lists of <sign>
;;;;   harp       the seven pedals D C B E F G A, as -1, 0 or 1
;;;;   diagram    a pair of the markup of a chord diagram and its
;;;;              details
;;;;   graphic    #f, for what cannot be exported
;;;;   separator  a string between the texts of a command

(define-module (scm reading text)
  #:use-module ((lily) #:select (ly:duration? ly:duration-log
                                 ly:duration-dot-count ly:music-property))
  #:use-module (ice-9 regex)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm beams)
  #:use-module (scm facts)
  #:export (object-pieces plain-text duration->written))

(define graphic (make-piece 'graphic #f '()))

(define (graphic? piece)
  (eq? (piece-kind piece) 'graphic))

(define (piece-with piece value)
  (set-fields piece ((piece-value) value)))

;;; =======================================================================
;;; Symbols
;;; =======================================================================

;; The symbol for each glyph of LilyPond's fonts that has one.
(define glyph-symbols
  '(("accidentals.flatflat" . "accidentalDoubleFlat")
    ("accidentals.flat" . "accidentalFlat")
    ("accidentals.natural" . "accidentalNatural")
    ("accidentals.sharp" . "accidentalSharp")
    ("accidentals.doublesharp" . "accidentalDoubleSharp")
    ("accidentals.mirroredflat.flat"
     . "accidentalThreeQuarterTonesFlatZimmermann")
    ("accidentals.mirroredflat" . "accidentalQuarterToneFlatStein")
    ("accidentals.sharp.slashslash.stem" . "accidentalQuarterToneSharpStein")
    ("accidentals.sharp.slashslash.stemstemstem"
     . "accidentalThreeQuarterTonesSharpStein")
    ("scripts.segno" . "segno")
    ("scripts.coda" . "coda")
    ("scripts.varcoda" . "codaSquare")
    ("scripts.trill" . "ornamentTrill")
    ("scripts.turn" . "ornamentTurn")
    ("scripts.mordent" . "ornamentMordent")
    ("scripts.prall" . "ornamentShortTrill")
    ("scripts.ufermata" . "fermataAbove")
    ("scripts.dfermata" . "fermataBelow")
    ("pedal.Ped" . "keyboardPedalPed")
    ("pedal.*" . "keyboardPedalUp")))

;; The symbol for each alteration in whole tones.
(define alteration-symbols
  '((-1 . "accidentalDoubleFlat")
    (-3/4 . "accidentalThreeQuarterTonesFlatZimmermann")
    (-1/2 . "accidentalFlat")
    (-1/4 . "accidentalQuarterToneFlatStein")
    (0 . "accidentalNatural")
    (1/4 . "accidentalQuarterToneSharpStein")
    (1/2 . "accidentalSharp")
    (3/4 . "accidentalThreeQuarterTonesSharpStein")
    (1 . "accidentalDoubleSharp")))

;; From a breve; those of rests from a maxima.
(define note-symbols
  #("metNoteDoubleWhole" "metNoteWhole" "metNoteHalfUp" "metNoteQuarterUp"
    "metNote8thUp" "metNote16thUp" "metNote32ndUp" "metNote64thUp"
    "metNote128thUp" "metNote256thUp" "metNote512thUp" "metNote1024thUp"))
(define rest-symbols
  #("restMaxima" "restLonga" "restDoubleWhole" "restWhole" "restHalf"
    "restQuarter" "rest8th" "rest16th" "rest32nd" "rest64th" "rest128th"
    "rest256th" "rest512th" "rest1024th"))

;; Returns the symbol for a sign, or #f.
(define (sign-symbol sign)
  (let ((names (if (sign-rest sign) rest-symbols note-symbols))
        (index (+ (written-log (sign-written sign))
                  (if (sign-rest sign) 3 1))))
    (and (< -1 index (vector-length names)) (vector-ref names index))))

;;; =======================================================================
;;; What the commands do
;;; =======================================================================

;; An action gets the styles, the markup and a procedure that reads one text
;; with these styles, and returns pieces.  The procedures of this section are
;; actions or make them; the table of commands below has one for each command.

;; The action of a command that only prints its texts.
(define (print-texts styles markup read)
  (if (null? (texts-of markup))
      (list graphic)
      (read-all markup styles)))

;; Makes an action that adds a style to all texts of a command.
(define (styled style)
  (lambda (styles markup read)
    (read-all markup (lset-adjoin eq? styles style))))

;; A frame around a text.  Each command makes one of its own, so that the words
;; in two boxes are not joined.
(define-object shape name)

;; Makes an action that puts a frame around all texts of a command.
(define (shaped name)
  (lambda (styles markup read)
    (read-all markup (cons (make-shape name) styles))))

;; Makes an action that takes styles away.
(define (unstyled . names)
  (lambda (styles markup read)
    (read-all markup (lset-difference eq? styles names))))

;; Makes an action that puts a separator between the texts of a command.
(define (joined separator)
  (lambda (styles markup read)
    (join-pieces (map read (texts-of markup)) separator)))

;; Makes an action that prints one argument of a command.
(define (only index)
  (lambda (styles markup read)
    (read (list-ref (markup-arguments markup) index))))

;; Makes an action that prints the words that make-text returns for the
;; arguments.
(define (worded make-text)
  (lambda (styles markup read)
    (list (make-piece 'words (apply make-text (markup-arguments markup))
                      styles))))

;; Makes an action that prints a symbol.  Find-symbol returns its name for the
;; arguments, or #f.
(define (symbolized find-symbol)
  (lambda (styles markup read)
    (let ((name (apply find-symbol (markup-arguments markup))))
      (list (if name (make-piece 'symbol name styles) graphic)))))

;; Makes an action that prints notes and rests.  Make-signs returns a list of
;; signs for the arguments.  It is a graphic when one of them has no symbol.
(define (signed make-signs)
  (lambda (styles markup read)
    (let ((signs (apply make-signs (markup-arguments markup))))
      (list (if (every sign-symbol signs)
                (make-piece 'signs signs styles)
                graphic)))))

;; The action of a command that takes only space.
(define (print-nothing styles markup read)
  '())

;; The action of a command that draws something.
(define (print-graphic styles markup read)
  (list graphic))

;; The action of a chord diagram.
(define (print-diagram styles markup read)
  (list (make-piece 'diagram (cons markup '()) styles)))

;; The action of \override.  Only the details of a chord diagram count; those
;; nearest to it come first.
(define (print-override styles markup read)
  (define arguments (markup-arguments markup))
  (define details
    (lookup (list (first arguments)) 'fret-diagram-details '()))
  (map (lambda (piece)
         (if (eq? (piece-kind piece) 'diagram)
             (let ((diagram (piece-value piece)))
               (piece-with piece (cons (car diagram)
                                       (append (cdr diagram) details))))
             piece))
       (read (second arguments))))

;; The action of \first-visible: the first text that prints anything.
(define (print-first styles markup read)
  (or (any (lambda (text)
             (let ((pieces (read text))) (and (pair? pieces) pieces)))
           (texts-of markup))
      '()))

(define (print-in-parentheses styles markup read)
  (append (list (make-piece 'words "(" styles))
          (read (first (markup-arguments markup)))
          (list (make-piece 'words ")" styles))))

(define (print-fraction styles markup read)
  (append (read (first (markup-arguments markup)))
          (list (make-piece 'words "/" styles))
          (read (second (markup-arguments markup)))))

;; The action of \harp-pedal, whose text has ^, - or v for each pedal.
(define (print-harp styles markup read)
  (let ((pedals (filter-map (cut assv-ref '((#\^ . -1) (#\- . 0) (#\v . 1)) <>)
                            (string->list
                             (first (markup-arguments markup))))))
    (list (if (= (length pedals) 7)
              (make-piece 'harp pedals styles)
              graphic))))

;;; Words and signs that commands make of their arguments

;; Returns a number as letters: A is 1, and after the last letter come two
;; letters.
(define (number-letters number letters)
  (let ((quotient (floor-quotient (1- number) (string-length letters)))
        (index (floor-remainder (1- number) (string-length letters))))
    (string-append (if (positive? quotient)
                       (number-letters quotient letters)
                       "")
                   (string (string-ref letters index)))))

;; \markletter has no I.
(define (mark-letters number)
  (number-letters number "ABCDEFGHJKLMNOPQRSTUVWXYZ"))

(define (mark-alphabet number)
  (number-letters number "ABCDEFGHIJKLMNOPQRSTUVWXYZ"))

;; Joins the words of a text with single spaces.
(define (wrap-words text)
  (string-join (string-tokenize text (char-set-complement
                                      char-set:whitespace))
               " "))

(define (trim-lines text)
  (string-join (map string-trim-both (string-split text #\newline)) "\n"))

(define (join-syllables text)
  (replace-characters text (cut char=? <> #\~) #\x203f))

(define (duration->written duration)
  (make-written (ly:duration-log duration) (ly:duration-dot-count duration)))

;; Returns a list of one sign without beam, tie and tuplet.
(define (one-sign written rest)
  (list (make-sign written rest '() '() #f #t)))

(define (note-sign duration direction)
  (one-sign (duration->written duration) #f))

(define (note-sign-by-number log dots direction)
  (one-sign (make-written log dots) #f))

(define (rest-sign duration)
  (one-sign (duration->written duration) #t))

(define (rest-sign-by-number log dots)
  (one-sign (make-written log dots) #t))

;;; Rhythms

(define (note-written note)
  (duration->written (ly:music-property note 'duration)))

;; Returns a pair for each note or rest in some music: the note, and the
;; tuplets around it, from the inside.  Tuplets has those around the music.
(define (rhythm-notes music tuplets)
  (define element (ly:music-property music 'element))
  (define parts
    (append (ly:music-property music 'elements)
            (if (null? element) '() (list element))))
  (define around
    (if (eq? (ly:music-property music 'name) 'TimeScaledMusic)
        (cons music tuplets)
        tuplets))
  (if (ly:duration? (ly:music-property music 'duration))
      (list (cons music tuplets))
      (append-map (cut rhythm-notes <> around) parts)))

;; Whether a note in a rhythm has something typed on it.  Name is that of the
;; event, and direction is -1 for a start, 1 for an end, or #f for any.
(define* (has-mark? note name #:optional (direction #f))
  (any (lambda (mark)
         (and (eq? (ly:music-property mark 'name) name)
              (or (not direction)
                  (eqv? (ly:music-property mark 'span-direction) direction))))
       (ly:music-property note 'articulations)))

;; Returns the levels of the beam at each note of a rhythm.
(define (rhythm-levels notes)
  (if (null? notes)
      '()
      (let* ((end (and (has-mark? (first notes) 'BeamEvent -1)
                       (list-index (cut has-mark? <> 'BeamEvent 1) notes)))
             (count (if end (1+ end) 1))
             (flags (map (lambda (note) (written-flags (note-written note)))
                         (take notes count))))
        (append (if (= count 1)
                    '(())
                    (beam-levels
                     (map list
                          (cons 0 (cdr flags))
                          (append (drop-right flags 1) '(0)))))
                (rhythm-levels (drop notes count))))))

;; Returns the signs of a \rhythm.  A sign is plain when it can stand in a note
;; equation: not in a tuplet inside another, or in one of a single note.
(define (rhythm-signs music)
  (define pairs (rhythm-notes music '()))
  (define notes (map car pairs))
  (define (tuplet-notes tuplet)
    (filter-map (lambda (pair) (and (memq tuplet (cdr pair)) (car pair)))
                pairs))
  (define (tuplet-end note tuplet)
    (define same (tuplet-notes tuplet))
    (define type
      (cond ((eq? note (first same)) 'start)
            ((eq? note (last same)) 'stop)
            (else #f)))
    (and type
         (make-sign-tuplet type (ly:music-property tuplet 'denominator)
                           (ly:music-property tuplet 'numerator))))
  (map (lambda (pair before levels)
         (let* ((note (car pair))
                (tuplets (cdr pair))
                (tuplet (and (pair? tuplets) (first tuplets))))
           (make-sign
            (note-written note)
            (eq? (ly:music-property note 'name) 'RestEvent)
            levels
            (append (if (and before (has-mark? before 'TieEvent)) '(stop) '())
                    (if (has-mark? note 'TieEvent) '(start) '()))
            (and tuplet (tuplet-end note tuplet))
            (or (not tuplet)
                (and (= (length tuplets) 1)
                     (pair? (cdr (tuplet-notes tuplet))))))))
       pairs
       (cons #f notes)
       (rhythm-levels notes)))

;;; The table

;; Commands with one action for all of a group.  Those that are not here are
;; read as the texts in them.
(define command-groups
  `((,(joined " ") line fill-line justify wordwrap overlay justify-line)
    (,(joined "") concat combine)
    (,(joined "\n") column center-column dir-column left-column right-column
     general-column column-lines)
    (,(only 0) left-align footnote auto-footnote simple)
    (,(only 1) with-outline with-dimensions-from)
    (,(only 2) page-ref)
    (,(only 3) with-dimension-from)
    (,(only 4) align-on-other)
    (,print-nothing null hspace vspace strut transparent)
    (,(worded wrap-words) wordwrap-string justify-string)
    (,(symbolized (cut assv-ref alteration-symbols <>))
     accidental text-accidental)
    (,print-diagram fret-diagram fret-diagram-terse fret-diagram-verbose)
    (,print-graphic
     draw-line draw-dashed-line draw-dotted-line draw-hline draw-circle
     draw-squiggle-line triangle filled-box beam epsfile image postscript
     path stencil polygon arrow-head score woodwind-diagram slashed-digit
     eyeglasses score-lines customTabClef left-brace right-brace qr-code)
    (,(styled 'bold) bold)
    (,(styled 'italic) italic)
    (,(styled 'dynamic) dynamic)
    (,(shaped 'box) box rounded-box)
    (,(shaped 'circle) circle)
    (,(shaped 'oval) ellipse oval)
    (,(unstyled 'italic) upright)
    (,(unstyled 'bold) medium normal-weight)
    (,(unstyled 'bold 'italic 'dynamic) normal-text)
    (,(worded trim-lines) string-lines)
    (,(worded (lambda (code) (string (integer->char code)))) char)
    (,(worded join-syllables) tied-lyric)
    (,(worded mark-letters) markletter)
    (,(worded mark-alphabet) markalphabet)
    (,print-in-parentheses parenthesize)
    (,print-fraction fraction)
    (,(symbolized (cut assoc-ref glyph-symbols <>)) musicglyph)
    (,(signed note-sign) note)
    (,(signed note-sign-by-number) note-by-number)
    (,(signed rest-sign) rest)
    (,(signed rest-sign-by-number) rest-by-number)
    (,(signed rhythm-signs) rhythm)
    (,print-harp harp-pedal)
    (,print-override override)
    (,print-first first-visible)))

;; Commands without arguments that print one glyph.
(define glyph-commands
  '((doubleflat . "accidentals.flatflat")
    (flat . "accidentals.flat")
    (sesquiflat . "accidentals.mirroredflat.flat")
    (semiflat . "accidentals.mirroredflat")
    (natural . "accidentals.natural")
    (semisharp . "accidentals.sharp.slashslash.stem")
    (sharp . "accidentals.sharp")
    (sesquisharp . "accidentals.sharp.slashslash.stemstemstem")
    (doublesharp . "accidentals.doublesharp")
    (text-natural . "accidentals.natural")
    (text-flat . "accidentals.flat")
    (text-sharp . "accidentals.sharp")
    (text-doubleflat . "accidentals.flatflat")
    (text-doublesharp . "accidentals.doublesharp")
    (segno . "scripts.segno")
    (coda . "scripts.coda")
    (varcoda . "scripts.varcoda")
    (fermata . "scripts.ufermata")))

(define commands (make-hash-table))

(for-each (lambda (group)
            (for-each (cut hashq-set! commands <> (car group)) (cdr group)))
          command-groups)
(for-each (lambda (entry)
            (define symbol (assoc-ref glyph-symbols (cdr entry)))
            (hashq-set! commands (car entry)
                        (lambda (styles markup read)
                          (list (make-piece 'symbol symbol styles)))))
          glyph-commands)

;;; =======================================================================
;;; Reading a text
;;; =======================================================================

;; Returns the name of the command of a markup, as the score writes it.
(define (command-name markup)
  (define name (symbol->string (markup-command markup)))
  (define ending (find (cut string-suffix? <> name)
                       '("-markup-list" "-markup")))
  (string->symbol (if ending
                      (string-drop-right name (string-length ending))
                      name)))

;; Returns the arguments of a command that are texts.
(define (texts-of markup)
  (append-map (lambda (argument type)
                (case type
                  ((markup) (list argument))
                  ;; A command can also return a list of texts.
                  ((markup-list)
                   (if (list? argument) argument (list argument)))
                  (else '())))
              (markup-arguments markup) (markup-types markup)))

;; Returns the pieces of all texts of a command, one after the other.
(define (read-all markup styles)
  (append-map (cut read-markup <> styles) (texts-of markup)))

;; Joins lists of pieces that are not empty, with a separator between them.
(define (join-pieces lists separator)
  (let ((filled (filter pair? lists)))
    (if (null? filled)
        '()
        (append (car filled)
                (append-map
                 (cut cons (make-piece 'separator separator '()) <>)
                 (cdr filled))))))

;; Returns a text in which spaces of special widths, some of which LilyPond
;; itself writes, are spaces.
(define (ordinary-spaces text)
  (replace-characters text (cut char<=? #\x2000 <> #\x200a) #\space))

;; Returns the pieces of a text with the styles around it.
(define (read-markup text styles)
  (define (read part)
    (read-markup part styles))
  (cond
   ((string? text)
    (if (string-null? text)
        '()
        (list (make-piece (if (memq 'dynamic styles) 'dynamic 'words)
                          (ordinary-spaces text) (delq 'dynamic styles)))))
   ((not (markup? text)) '())
   ;; A command of the score, which can have the name of one of LilyPond, is
   ;; what it prints.
   ((markup-prints text)
    => (lambda (prints)
         (if (null? prints) (list graphic) (append-map read prints))))
   (else
    ((hashq-ref commands (command-name text) print-texts) styles text read))))

;;; =======================================================================
;;; Joining pieces
;;; =======================================================================

(define (words? piece)
  (eq? (piece-kind piece) 'words))

(define (separator? piece)
  (eq? (piece-kind piece) 'separator))

(define (same-styles? a b)
  (lset= eq? (piece-styles a) (piece-styles b)))

;; Joins words of one style, and puts the separators into them.  A separator
;; belongs to the words before it, or otherwise to those after it.  Between
;; them only one counts, and none at an end.  Spaces alone have no style.
(define (merge-words pieces)
  ;; Result is in reverse order.  Waiting is the separator for the next words.
  (let loop ((left pieces) (result '()) (waiting ""))
    (define last-piece (and (pair? result) (car result)))
    (define (extend-last text)
      (cons (piece-with last-piece
                        (string-append (piece-value last-piece) text))
            (cdr result)))
    (if (null? left)
        (reverse result)
        (let ((piece (car left)) (following (cdr left)))
          (cond
           ((separator? piece)
            (cond ((or (not last-piece) (null? following)
                       (separator? (car following)))
                   (loop following result waiting))
                  ((words? last-piece)
                   (loop following (extend-last (piece-value piece)) waiting))
                  (else (loop following result (piece-value piece)))))
           ((not (words? piece))
            (loop following (cons piece result) ""))
           ((and last-piece (words? last-piece) (string-null? waiting)
                 (or (same-styles? last-piece piece)
                     (blank? (piece-value piece))))
            (loop following (extend-last (piece-value piece)) ""))
           (else
            (loop following
                  (cons (piece-with piece
                                    (string-append waiting
                                                   (piece-value piece)))
                        result)
                  "")))))))

;; "= 120", "= ca. 120" and "= 120 - 132".
(define speed-pattern
  (make-regexp "^ *= *(ca?\\. *)?([0-9.]*[0-9])( *- *([0-9]+))?"))

;; Returns a number in a text as an exact number.
(define (number-in text)
  (or (string->number (string-append "#e" text))
      (error "not a number:" text)))

;; Returns the metronome piece of "note = 120" and the piece after it, as a
;; list, or #f when signs and words are something else.
(define (read-metronome signs words)
  (define text
    (string-map (lambda (character)
                  (case character
                    ((#\x2013) #\-)
                    ((#\xa0 #\x202f) #\space)
                    (else character)))
                (piece-value words)))
  (define found (regexp-exec speed-pattern (->ascii text)))
  (define sign (first (piece-value signs)))
  (and found
       (not (match:substring found 1))
       (null? (cdr (piece-value signs)))
       (not (sign-rest sign))
       (let ((high (match:substring found 4))
             (after (substring (piece-value words) (match:end found))))
         (list (make-piece 'metronome
                           (make-metronome
                            (sign-written sign)
                            (number-in (match:substring found 2))
                            (and high (number-in high)) #f)
                           (piece-styles signs))
               ;; A space here belongs to what follows.
               (if (blank? after)
                   (make-piece 'separator after '())
                   (piece-with words after))))))

;; Turns "note = 120" into a metronome, and "notes = notes" into an equation.
(define (find-tempos pieces)
  (define (kinds count)
    (map piece-kind (take pieces (min count (length pieces)))))
  (define (note? sign)
    (and (sign-plain sign) (not (sign-rest sign))))
  (cond
   ((null? pieces) '())
   ((and (equal? (kinds 3) '(signs words signs))
         (string=? (string-trim-both (piece-value (second pieces))) "=")
         (every note? (piece-value (first pieces)))
         (every note? (piece-value (third pieces))))
    (cons (make-piece 'equation
                      (list (piece-value (first pieces))
                            (piece-value (third pieces)))
                      (piece-styles (first pieces)))
          (find-tempos (drop pieces 3))))
   ((and (equal? (kinds 2) '(signs words))
         (read-metronome (first pieces) (second pieces)))
    => (lambda (found)
         (cons (first found)
               (find-tempos
                (if (string-null? (piece-value (second found)))
                    (drop pieces 2)
                    (cons (second found) (drop pieces 2)))))))
   (else (cons (car pieces) (find-tempos (cdr pieces))))))

;; Gives a metronome alone in parentheses these as its own.
(define (join-parentheses pieces)
  (define (in-parentheses? before tempo after)
    (and (words? before) (eq? (piece-kind tempo) 'metronome) (words? after)
         (string-suffix? "(" (piece-value before))
         (string-prefix? ")" (piece-value after))))
  (define (without-parentheses before tempo after)
    (filter (lambda (piece) (not (equal? (piece-value piece) "")))
            (list (piece-with before
                              (string-drop-right (piece-value before) 1))
                  (piece-with tempo
                              (set-fields (piece-value tempo)
                                          ((metronome-parentheses) #t)))
                  (piece-with after (string-drop (piece-value after) 1)))))
  (if (< (length pieces) 3)
      pieces
      (let* ((three (take pieces 3))
             (new (if (apply in-parentheses? three)
                      (append (apply without-parentheses three)
                              (drop pieces 3))
                      pieces)))
        (cons (car new) (join-parentheses (cdr new))))))

;; Writes the notes and rests that are no metronome as symbols.
(define (signs->symbols pieces)
  (append-map
   (lambda (piece)
     (if (eq? (piece-kind piece) 'signs)
         (append-map
          (lambda (sign)
            (map (lambda (name) (make-piece 'symbol name (piece-styles piece)))
                 (cons (sign-symbol sign)
                       (make-list (written-dots (sign-written sign))
                                  "metAugmentationDot"))))
          (piece-value piece))
         (list piece)))
   pieces))

;; Leaves out texts of spaces alone, and the spaces at the end.
(define (trim-pieces pieces)
  (define kept
    (remove (lambda (piece) (and (words? piece) (blank? (piece-value piece))))
            pieces))
  (if (and (pair? kept) (words? (last kept)))
      (append (drop-right kept 1)
              (list (piece-with (last kept)
                                (string-trim-right
                                 (piece-value (last kept))))))
      kept))

;; Returns a piece with the names of its shapes instead of the shapes.
(define (with-plain-styles piece)
  (define names
    (delete-duplicates
     (map (lambda (style) (if (shape? style) (shape-name style) style))
          (piece-styles piece))
     eq?))
  (set-fields piece
              ((piece-styles)
               (sort names (lambda (a b) (string<? (symbol->string a)
                                                   (symbol->string b)))))))

;;; =======================================================================
;;; What the other modules use
;;; =======================================================================

;; Returns the pieces of a text, ready for an item.  Styles are those that hold
;; for all of it.  Diagrams says whether chord diagrams are wanted, after all
;; other pieces.
(define* (text-pieces warn text #:key (styles '()) (diagrams #f))
  (define pieces (read-markup text styles))
  (define (diagram? piece) (eq? (piece-kind piece) 'diagram))
  (define found (filter diagram? pieces))
  (define others
    (remove (lambda (piece) (or (diagram? piece) (graphic? piece))) pieces))
  (if (or (any graphic? pieces) (and (pair? found) (not diagrams)))
      (warn "graphics in a text are not exported"))
  (append
   (map with-plain-styles
        (trim-pieces
         (merge-words
          (signs->symbols
           (join-parentheses (find-tempos (merge-words others)))))))
   (if diagrams found '())))

;; Returns the pieces of the text of an object.  Text is another text in it, or
;; #f for its own.  Styles are more than those that LilyPond gives to the
;; object.
(define* (object-pieces warn object
                        #:key (text #f) (styles '()) (diagrams #f))
  (define own-text (or text (get object 'text)))
  (define (style-if property style)
    (if (eq? (get object property) style) (list style) '()))
  (if (text-value? own-text)
      (text-pieces warn own-text
                   #:styles (append styles
                                    (style-if 'font-series 'bold)
                                    (style-if 'font-shape 'italic))
                   #:diagrams diagrams)
      '()))

(define signs-in-names
  '(("accidentalFlat" . "\u266d") ("accidentalNatural" . "\u266e")
    ("accidentalSharp" . "\u266f")))

;; Returns a text for a name or a title: words alone.
(define (plain-text warn text)
  (define (piece-text piece)
    (case (piece-kind piece)
      ((words dynamic) (piece-value piece))
      ((symbol)
       (or (assoc-ref signs-in-names (piece-value piece))
           (begin (warn "a symbol in a name or title is left out") "")))
      (else "")))
  (replace-characters
   (string-trim-both
    (string-concatenate (map piece-text (text-pieces warn text))))
   (cut char=? <> #\newline) #\space))
