;;;; The table from the objects that LilyPond prints to items.
;;;;
;;;; rows has a row for each kind of object: to what its items belong, what an
;;;; object that is not printed means, and the procedure that reads it.  These
;;;; procedures are in the modules whose names end in -objects.  Some objects
;;;; need more than one line of the table; their procedure adds the items
;;;; itself.

(define-module (scm reading objects)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-26)
  #:use-module (scm model)
  #:use-module (scm facts)
  #:use-module (scm reading events)
  #:use-module (scm reading helpers)
  #:use-module (scm reading line-objects)
  #:use-module (scm reading mark-objects)
  #:use-module (scm reading note-objects)
  #:use-module (scm reading score-objects)
  #:use-module (scm reading state)
  #:use-module (scm reading tuplets)
  #:export (read-objects! warn-unread))

;;; =======================================================================
;;; The table
;;; =======================================================================

;; Owner says to what the items belong.  With note, chord, voice, staff and
;; score the reader returns a list of items, which with the last three get the
;; time of the object; own-staff is staff, but only for an object that is not
;; in a voice or a line without a staff.  With line the reader returns a line
;; in a voice.  With self it adds everything itself.
;;
;; Unprinted says what happens when LilyPond does not print the object: it is
;; left out (drop), makes its owner hidden (mark), or is read all the same
;; (keep).
(define-object row owner unprinted read)

(define rows (make-hash-table))

(for-each
 (lambda (group)
   (for-each (cut hashq-set! rows <>
                  (make-row (first group) (second group) (third group)))
             (cdddr group)))
 `((note mark ,read-notehead NoteHead)
   (note mark ,read-tab-notehead TabNoteHead)
   (chord mark ,read-rest Rest)
   (chord mark ,read-bar-rest MultiMeasureRest)
   (note drop ,read-accidental Accidental AccidentalCautionary)
   (note drop ,read-accidental-mark AccidentalSuggestion)
   (self drop ,add-parentheses! Parentheses)
   (self drop ,add-flag! Flag)
   (self keep ,add-stem! Stem)
   (self drop ,add-beam! Beam)
   (chord drop ,read-script Script MultiMeasureRestScript)
   (note drop ,read-fingering Fingering)
   (note drop ,(text-reader 'pluck) StrokeFinger)
   (note drop ,read-string-number StringNumber)
   (self drop ,add-breath! BreathingSign)
   (self drop ,add-caesura-script! CaesuraScript)
   (chord drop ,read-stem-tremolo StemTremolo)
   (chord drop ,read-bend-after BendAfter)
   (self keep ,add-tie! Tie)
   (self drop ,(half-tie-reader 'let-ring) LaissezVibrerTie)
   (self drop ,(half-tie-reader 'repeat-tie) RepeatTie)
   (self drop ,add-slur! Slur PhrasingSlur)
   (self drop ,add-glissando! Glissando)
   (self drop ,add-bend! BendSpanner)
   (self keep ,add-arpeggio! Arpeggio)
   (self drop ,add-arpeggio! ChordBracket ChordSlur)
   (voice drop ,read-dynamic DynamicText)
   (line drop ,read-hairpin Hairpin)
   (line drop ,read-dynamic-line DynamicTextSpanner)
   (line drop ,read-text-line TextSpanner)
   (voice drop ,read-text TextScript MultiMeasureRestText CombineTextScript)
   (staff drop ,read-text InstrumentSwitch UnaCordaPedal)
   (self drop ,add-trill! TrillSpanner)
   (self keep ,read-tuplet-part! TupletBracket TupletNumber)
   (own-staff keep ,read-bar-line BarLine)
   (score drop ,read-ending-text VoltaBracket)
   (score drop ,read-tempo-mark MetronomeMark)
   (score drop ,(mark-reader 'rehearsal) RehearsalMark)
   (score drop ,read-words TextMark SectionLabel SegnoMark CodaMark)
   (score drop ,read-jump JumpScript)
   (self keep ,add-sign! SystemStartBar SystemStartBrace SystemStartBracket
         SystemStartSquare)
   (self drop ,add-connection! SpanBar)))

;; Objects that are read together with something else.
(define read-elsewhere
  '(TrillPitchAccidental StaffSymbol LyricText StanzaNumber ChordName FretBoard
    BassFigure ClusterSpannerBeacon OttavaBracket))

;; Objects that only arrange others, that are read with an event or a property
;; of a context, or for which there is a warning about their context.
(define silent
  '(AccidentalPlacement Ambitus AmbitusAccidental AmbitusLine BarNumber
    BassFigureAlignment BassFigureAlignmentPositioning BassFigureBracket
    BassFigureContinuation BassFigureLine BreakAlignGroup BreakAlignment
    CenteredBarNumber CenteredBarNumberLineSpanner ChordSquare Clef
    ClefModifier ClusterSpanner ControlPoint ControlPolygon CueClef
    CueEndClef DotColumn Dots DoublePercentRepeat DoubleRepeatSlash
    DynamicLineSpanner FingerGlideSpanner FingeringColumn GraceSpacing
    GridChordName GridPoint InstrumentName KeyCancellation KeySignature
    LaissezVibrerTieColumn LedgerLineSpanner LeftEdge LyricExtender
    LyricHyphen LyricSpace MelodyItem MultiMeasureRestNumber
    NonMusicalPaperColumn NoteCollision NoteColumn NoteName NoteSpacing
    PaperColumn PercentRepeat PianoPedalBracket RepeatSlash
    RepeatTieColumn RestCollision ScriptColumn ScriptRow SostenutoPedal
    SostenutoPedalLineSpanner SpacingSpanner SpanBarStub StaffGrouper
    StaffSpacing StemStub SustainPedal SustainPedalLineSpanner System
    TieColumn TimeSignature TrillPitchGroup TrillPitchHead
    TrillPitchParentheses UnaCordaPedalLineSpanner VerticalAlignment
    VerticalAxisGroup VoltaBracketSpanner))

;; Warns of printed objects that are not exported, or of their event when that
;; is not exported either.
(define (warn-unread state)
  (define (known? name)
    (or (hashq-ref rows name) (memq name read-elsewhere) (memq name silent)))
  (for-each
   (lambda (object)
     (define event (object-event object))
     (cond ((or (known? (object-name object)) (not (printed? object))))
           ((and event (memq (first (event-classes event)) unread-events))
            (warn-of-event state event))
           (else
            ((state-warn state)
             (format #f "~a is not exported" (object-name object))))))
   (score-report-objects (state-report state))))

;;; =======================================================================
;;; Reading
;;; =======================================================================

;; Returns what the items of an object belong to, or #f.  Kind is the owner in
;; its row.
(define (find-owner state kind place)
  (define voice (place-voice place))
  (case kind
    ((note) (or (place-note place) (chord-at state place)))
    ((chord) (chord-at state place))
    ((voice line) (and voice (voice-source-voice voice)))
    (else
     (let ((source (and (not (and voice (eq? kind 'own-staff)))
                        (staff-of-place state place))))
       (and source (staff-source-staff source))))))

;; Adds the items of an object that belongs to the score.
(define (read-score-object! state object row)
  (define now (cons (now-time (place-now (place-of state object))) 0))
  (for-each (lambda (item)
              (define new
                (item-with item 'color (object-color object)
                           'object object))
              (set-item-now! new now)
              (add-score-item! state new))
            ((row-read row) state object)))

;; Adds the items of an object to their owner.
(define (read-object! state object row)
  (define place (place-of state object))
  (define kind (row-owner row))
  (cond
   ((and (not (printed? object)) (eq? (row-unprinted row) 'drop)))
   ((eq? kind 'self) ((row-read row) state object))
   ((not place))
   ((eq? kind 'score) (read-score-object! state object row))
   (else
    (let ((owner (find-owner state kind place)))
      (cond
       (owner (read-owned! state object row place owner))
       ((and (printed? object) (not (eq? kind 'own-staff)))
        ((state-warn state)
         "a mark where no note or rest starts is not exported")))))))

;; Adds the items of an object to an owner that is a note, a chord, a voice or
;; a staff.
(define (read-owned! state object row place owner)
  (define now (place-now place))
  (define voice (place-voice place))
  (define color (object-color object))
  ;; The side of a line without a staff holds for all its items.
  (define side (and voice (voice-source-side voice)))
  (define more
    `(color ,color
      ,@(if side (list 'side side) '())
      ,@(if (memq (row-owner row) '(note chord))
            '()
            (list 'object object))
      ;; Beside a rest of several measures an item has a time of its own.
      ,@(if (and (chord? owner) (not (place-chord place))
                 (> (now-time now) (chord-time owner)))
            (list 'at (now-time now))
            '())))
  (define (add-line-ends! result)
    (if (object-end object)
        (add-span! state (line-kind result) owner owner
                   `((color . ,color))
                   (merge-properties (line-start result) (names->alist more))
                   (line-stop result)
                   #:start-now now #:stop-now (object-end object))
        ((state-warn state)
         (format #f "a ~a without both ends is not exported"
                 (object-name object)))))
  (define (add-new-item! item)
    (define new (apply item-with item more))
    (set-item-now! new (and (not (memq (row-owner row) '(note chord))) now))
    (add-item! owner new))
  (if (and (not (printed? object)) (eq? (row-unprinted row) 'mark))
      (add-item! owner (build-item 'hidden #f)))
  (let ((result ((row-read row) state object)))
    (if (line? result)
        (add-line-ends! result)
        (for-each add-new-item! result))))

;; Reads all objects.  An error in one leaves out only that one.  Stems come
;; first, because beams need their places.
(define (read-objects! state)
  (define (read-one! object)
    (define row (hashq-ref rows (object-name object)))
    (if (and row (object-live object))
        (try-at state (object-now object) (object-context object)
                (format #f "a ~a is not exported" (object-name object))
                read-object! state object row)))
  (define (stem? object)
    (eq? (object-name object) 'Stem))
  (define-values (stems others)
    (partition stem? (score-report-objects (state-report state))))
  (for-each read-one! stems)
  (try state "a missing stem is not exported" add-missing-stems! state)
  (for-each read-one! others))
