#!/usr/bin/env python3
import sys

for line in sys.stdin:
    line = line.strip()
    if not line:
        continue
    parts = line.split("::")
    if len(parts) != 4:
        continue
    movie_id = parts[1]
    print("{}\t1".format(movie_id))