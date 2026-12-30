#!/bin/bash
# The updater end to end: real exported builds, a pretend GitHub, everything that can go wrong. tools/update_check.sh [--keep] [case]   See tools/release/check.py.
source "$(dirname "$0")/_env.sh"; exec python3 tools/release/check.py "$@"
