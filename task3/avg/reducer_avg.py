#!/usr/bin/env python3
# -*- coding: utf-8 -*-
import sys

current_genre = None
total = 0.0
count = 0

for line in sys.stdin:
    line = line.strip()
    if not line:
        continue
    
    parts = line.split('\t', 1)
    if len(parts) != 2:
        continue
        
    genre, rating_str = parts
    
    try:
        rating = float(rating_str)
    except ValueError:
        continue
    
    if genre != current_genre:
        if current_genre and count > 0:
            avg = total / count
            print("{}\t{:.2f}\t{}".format(current_genre, avg, count))
        current_genre = genre
        total = 0.0
        count = 0
    
    total += rating
    count += 1

# Последний жанр
if current_genre and count > 0:
    avg = total / count
    print("{}\t{:.2f}\t{}".format(current_genre, avg, count))