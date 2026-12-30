# ==========================================================================
# Tests of the MusicXML exporter.  Run them in this folder with "make test".
#
#   whole/    a score (.ly); its files (.xml), its warnings (.txt), the PDF
#   scores/   a longer score (.ly); its notes and length agree with LilyPond
#
# All tests run for both exporters, the one in Python and the one in Scheme, so
# both must write the same files.
#
# To run only some, add TESTS="whole/notes scores/song".  For another LilyPond,
# add LILYPOND=/path/to/lilypond.  Tests whose \version is newer than that
# LilyPond are left out.
#
# For an exporter in another folder, add SOURCE=/path/to/folder.  The words of
# the warnings are then not compared, only their number.
#
# To run all tests with several versions of LilyPond, one after the other:
#   make test-versions VERSIONS="/path/to/lilypond /path/to/another/lilypond"
#
# The first run downloads the official MusicXML 4.0 schema to schema/.
# ==========================================================================

LILYPOND ?= lilypond
GS       ?= gs
SCHEMA   ?= schema
SOURCE   ?=

SCHEMA_URL   = https://raw.githubusercontent.com/w3c/musicxml/v4.0/schema
SCHEMA_FILES = musicxml.xsd xlink.xsd xml.xsd catalog.xml

export LILYPOND
export GS
export SCHEMA          := $(abspath $(SCHEMA))
export MUSICXML_TESTS  := $(CURDIR)
export MUSICXML_SOURCES := \
    $(abspath $(or $(SOURCE),../src/python ../src/scheme))
export COUNT_WARNINGS  := $(SOURCE)

test: $(SCHEMA)/musicxml.xsd
	@sh run-tests.sh $(TESTS)

# Runs all tests with each LilyPond in VERSIONS, and lists the results.
test-versions: $(SCHEMA)/musicxml.xsd
	@test -n "$(VERSIONS)" || { echo 'Name them: VERSIONS="..."'; exit 1; }
	@sh test-versions.sh $(VERSIONS)

# The files get their names only when all are complete.
$(abspath schema)/musicxml.xsd:
	@echo "Downloading the MusicXML 4.0 schema to schema/"
	@rm -rf schema.new && mkdir schema.new
	@for file in $(SCHEMA_FILES); do \
	    curl -fsSL -o schema.new/$$file $(SCHEMA_URL)/$$file || exit 1; \
	done
	@rm -rf schema && mv schema.new schema

.PHONY: test test-versions
