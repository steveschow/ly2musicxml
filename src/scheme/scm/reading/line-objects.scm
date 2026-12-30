;;;; Reads the objects that go from one note to another: ties, slurs, bends,
;;;; arpeggios, hairpins and trills.

(define-module (scm reading line-objects)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm tools)
  #:use-module (scm model)
  #:use-module (scm facts)
  #:use-module (scm reading helpers)
  #:use-module (scm reading state)
  #:use-module (scm reading text)
  #:export (add-tie! add-slur! add-glissando! half-tie-reader add-bend!
            add-arpeggio! read-hairpin read-dynamic-line read-text-line
            add-trill!))

;;; =======================================================================
;;; Lines from chord to chord, or from note to note
;;; =======================================================================

(define (warn-of-ends state object)
  ((state-warn state)
   (format #f "a ~a without both ends is not exported" (object-name object))))

;; Makes a reader that adds both ends of a line to what is at its ends.  A line
;; whose ends are one note is left out: LilyPond has divided it.  Owner-of
;; finds what is at an end.  Start-properties and shared-properties return
;; alists for the start and for both ends.  Link is the name of the property
;; that joins the ends.
(define* (line-reader kind owner-of start-properties shared-properties
                      #:optional (link 'span))
  (lambda (state line)
    (define left (end-of line 'left))
    (define right (end-of line 'right))
    (define start (owner-of state left))
    (define stop
      (let ((stop (owner-of state right)))
        ;; A glissando from a divided note goes to the note after it.
        (if (and start (eq? start stop) (eq? kind 'glissando))
            (next-note state (chord-of state left))
            stop)))
    (cond
     ((or (not start) (not (owner-of state right)))
      (if (and left right) (warn-of-ends state line)))
     ((or (not stop) (eq? start stop)))
     (else
      (add-span! state kind start stop
                 (acons 'color (object-color line) (shared-properties line))
                 (start-properties line)
                 (list (cons 'from-grace
                             (and (chord? start) (grace-chord? start)
                                  (= (chord-time start) (chord-time stop)))))
                 #:link link)))))

;; Returns the first note of the chord after a chord, or #f.
(define (next-note state chord)
  (define after
    (chords-after (voice-of-chord state chord) chord (const #t)))
  (and after (pair? (chord-notes after)) (first (chord-notes after))))

(define (curve-properties curve)
  `((side . ,(object-side curve)) (line . ,(curve-type curve))))

(define no-properties (const '()))

;; A tie that is not printed still joins its notes.
(define add-tie!
  (line-reader 'tie note-of curve-properties
               (lambda (tie) `((hidden . ,(not (printed? tie))))) 'pair))

(define add-slur!
  (line-reader 'slur chord-of curve-properties no-properties))

(define add-glissando!
  (line-reader 'glissando note-of no-properties
               (lambda (line) `((line . ,(line-type line))))))

;; Makes a reader for a tie with one end.  Kind is that of the item.
(define (half-tie-reader kind)
  (lambda (state tie)
    (define note (note-of state (end-of tie 'note-head)))
    (if note
        (add-item! note (build-item kind #f 'side (object-side tie)
                                    'color (object-color tie))))))

;; Gives each note at the start of a bend its interval: that to the note on the
;; same line in the next chord.
(define (add-bend! state bend)
  (define style (style-name (get bend 'style)))
  (define (heads end) (related (end-of bend end) 'note-heads))
  (define (add! head targets)
    (define note (note-of state head))
    (define target
      (note-of state
               (find (lambda (other)
                       (equal? (get other 'staff-position)
                               (get head 'staff-position)))
                     targets)))
    (define change
      (if target
          (- (pitch-semitones (note-pitch target))
             (pitch-semitones (note-pitch note)))
          0))
    (if (not (zero? change))
        (add-item! note
                   (build-item 'bend #f 'semitones change
                               'form
                               (cond ((memq style '(pre-bend pre-bend-hold))
                                      'pre-bend)
                                     ((negative? change) 'release)
                                     (else #f))
                               'color (object-color bend)))))
  (if (eq? style 'hold)
      ((state-warn state) "a held bend is not exported")
      (let ((targets (heads 'right)))
        (for-each (cut add! <> targets) (heads 'left)))))

;; Gives the chords at an arpeggio its sign, or the outer notes of each staff
;; the ends of a bracket.
(define (add-arpeggio! state arpeggio)
  (define chords
    (chords-of state (append-map (cut related <> 'note-heads)
                                 (related arpeggio 'stems))))
  (define stencil (assq-ref (object-settings arpeggio) 'stencil))
  (define drawn
    (if (procedure? stencil) (->text (or (procedure-name stencil) "")) ""))
  (define direction (get arpeggio 'arpeggio-direction))
  (define color (object-color arpeggio))
  (define span (new-span! state))
  (define (remove-signs! chord)
    (set-chord-items! chord (items-without (chord-items chord) 'arpeggio))
    (for-each (lambda (note)
                (set-note-items!
                 note (items-without (note-items note) 'non-arpeggio)))
              (chord-notes chord)))
  (define (staff-of chord)
    (hashq-ref (state-chord-staffs state) chord))
  (define (height note)
    (if (note-pitch note) (pitch-height (note-pitch note)) 0))
  (define (add-bracket-end! note end)
    (add-item! note (build-item 'non-arpeggio #f 'span span 'end end
                                'color color)))
  ;; Adds the bracket for the chords of one staff.
  (define (add-bracket! staff)
    (define notes
      (keyed-sort (append-map chord-notes
                              (filter (lambda (chord)
                                        (eq? (staff-of chord) staff))
                                      chords))
                  height))
    (add-bracket-end! (first notes) 'bottom)
    (add-bracket-end! (last notes) 'top))
  (define (add-sign! chord)
    (add-item! chord
               (build-item 'arpeggio #f 'span span 'color color
                           'direction
                           (and (number? direction)
                                (if (positive? direction) 'up 'down)))))
  ;; One through several voices takes the place of theirs.
  (if (> (length chords) 1) (for-each remove-signs! chords))
  (if (or (string-contains drawn "bracket") (string-contains drawn "slur"))
      (for-each add-bracket! (distinct (map staff-of chords)))
      (for-each add-sign! chords)))

;;; =======================================================================
;;; Lines with a time
;;; =======================================================================

;; Reads a hairpin.  The circle for silence is at its thin end.
(define (read-hairpin state hairpin)
  (define grows? (positive? (get-number hairpin 'grow-direction 1)))
  (define niente? (eq? #t (get hairpin 'circled-tip)))
  (make-line 'hairpin
             `((grow . ,(if grows? 'crescendo 'diminuendo))
               (niente . ,(and grows? niente?))
               (side . ,(object-side hairpin)))
             `((niente . ,(and (not grows?) niente?)))))

;; Makes a reader for a text with a line: the texts at its ends, and dashes or
;; a bracket.  Without a line it is only the texts.  Start-text and stop-text
;; return the pieces for the ends.
(define (text-line-reader start-text stop-text)
  (lambda (state line)
    (define style (get line 'style 'line))
    (define side (object-side line))
    (define dashed? (eq? style 'dashed-line))
    (define start (start-text state line))
    (define (add-stop! item)
      (set-item-now! item (object-end line))
      (add-item! (voice-source-voice (place-source (place-of state line)))
                 item))
    (cond
     ((eq? style 'none)
      (if (object-end line)
          (for-each add-stop!
                    (text-items 'words (stop-text state line) 'side side
                                'color (object-color line))))
      (text-items 'words start 'side side))
     (else
      (make-line (if dashed? 'dashes 'bracket)
                 `((text . ,start) (side . ,side)
                   (line . ,(and (not dashed?) (line-type line))))
                 `((text . ,(stop-text state line))))))))

;; Makes a procedure that returns the pieces of the text at an end of a line,
;; left or right.
(define (bound-text end)
  (lambda (state line)
    (define text (lookup (lookup (get line 'bound-details) end) 'text))
    (if text
        (object-pieces (state-warn state) line #:text text)
        '())))

(define (own-text state line)
  (object-pieces (state-warn state) line))

(define (no-text state line)
  '())

(define read-dynamic-line (text-line-reader own-text no-text))
(define read-text-line
  (text-line-reader (bound-text 'left) (bound-text 'right)))

;; Adds a trill with a line to the notes at its ends.
(define (add-trill! state line)
  (define start (chord-at state (place-of state line)))
  (define voice (voice-of-chord state start))
  ;; Without an end the line goes to the end of the voice.
  (define end (or (object-end line) '(+inf.0 . 0)))
  (define stop (and voice (last-chord voice end)))
  (define pitch (event-value line 'pitch))
  (define (semitones)
    (and (pitch? pitch) (pair? (chord-notes start))
         (- (pitch-semitones pitch)
            (pitch-semitones (note-pitch (first (chord-notes start)))))))
  (define alteration
    (fold (lambda (object found)
            (if (and (eq? (object-name object) 'TrillPitchAccidental)
                     (printed? object))
                (get object 'alteration)
                found))
          #f
          (if (object-event line)
              (collectedq (state-caused state) (object-event line))
              '())))
  (if stop
      (add-span! state 'trill start stop
                 `((color . ,(object-color line)))
                 `((side . ,(object-side line)) (semitones . ,(semitones))
                   (alteration . ,alteration))
                 '() #:stop-now end)
      ((state-warn state) "a trill line without both ends is not exported")))
