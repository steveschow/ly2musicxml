"""Starts the exporter.  LilyPond calls this file; see report.scm."""

import sys

from musicxml.export import main

if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(main(sys.argv[1:]))
