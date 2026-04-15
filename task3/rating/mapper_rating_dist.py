#!/usr/bin/env python3
# -*- coding: utf-8 -*-
import sys
import os

input_file = os.environ.get('mapreduce_map_input_file', '')

# Обрабатываем только ratings.dat
if 'ratings.dat' not in input_file:
    sys.exit(0)

for line in sys.stdin:
    line = line.strip()
    if not line:
        continue
    
    parts = line.split("::")
    if len(parts) >= 3:
        rating = parts[2]  # Rating is the 3rd field
        # Эмитим (рейтинг, 1) для подсчёта
        print("{}\t1".format(rating))