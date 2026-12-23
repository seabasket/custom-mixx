#!/usr/bin/env python3
"""Checks that a running Mixxx has read the stick of make-stick.mjs.

python3 tests/check-libraries.py .../settings/mixxxdb.sqlite
"""
import pathlib
import sqlite3
import sys

database = sqlite3.connect(pathlib.Path(sys.argv[1]).resolve().as_uri() + "?mode=ro", uri=True)
failed = False
for source, playlists in (("rekordbox", ("Warm up", "Peak time")), ("serato", ("Deep vol. 1", "Deep vol. 2"))):
    songs = database.execute(f"SELECT count(*) FROM {source}_library WHERE title = 'Second Sun'").fetchone()[0]
    names = [name for (name,) in database.execute(f"SELECT name FROM {source}_playlists")]
    missing = [name for name in playlists if not any(name in found for found in names)]
    print(f"{source}: {names}")
    if not songs or missing:
        print(f"::error::Mixxx did not read the {source} library of the stick")
        failed = True
sys.exit(failed)
