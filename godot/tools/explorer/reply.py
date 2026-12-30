#!/usr/bin/env python3
"""reply.py ID [--state answered|done] "words" """
import argparse
from serve import locked, NOTES

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("id")
parser.add_argument("--state", choices=["answered", "done"], default="answered")
parser.add_argument("words")
args = parser.parse_intermixed_args()
with locked(NOTES) as rows:
    for row in rows:
        if row["id"] == args.id and row["state"] != "draft":
            row.update(reply=args.words, state=args.state)
            break
    else:
        parser.error("No sent comment with that ID")
