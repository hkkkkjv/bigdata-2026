#!/usr/bin/env python3
# -*- coding: utf-8 -*-
import sys

current_rating = None
count = 0

for line in sys.stdin:
    line = line.strip()
    if not line:
        continue
    
    parts = line.split('\t', 1)
    if len(parts) != 2:
        continue
        
    rating, val = parts
    
    if rating != current_rating:
        if current_rating:
            print("{}\t{}".format(current_rating, count))
        current_rating = rating
        count = 0
    
    count += int(val)

# 🔴 Последняя оценка
if current_rating:
    print("{}\t{}".format(current_rating, count))