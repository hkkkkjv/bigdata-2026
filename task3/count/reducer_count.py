#!/usr/bin/env python3
# -*- coding: utf-8 -*-
import sys

current_movie = None
current_count = 0

for line in sys.stdin:
    line = line.strip()
    if not line:
        continue
    
    # Разделяем по табуляции: movie_id \t count
    parts = line.split('\t', 1)
    if len(parts) != 2:
        continue
        
    movie_id, count_str = parts
    
    # Безопасное преобразование в число
    try:
        count = int(count_str)
    except ValueError:
        continue
    
    # Агрегация: если тот же фильм — суммируем
    if movie_id == current_movie:
        current_count += count
    else:
        # Выводим результат для предыдущего фильма
        if current_movie is not None:
            print("{}\t{}".format(current_movie, current_count))
        # Начинаем новый фильм
        current_movie = movie_id
        current_count = count 

if current_movie is not None:
    print("{}\t{}".format(current_movie, current_count))

#docker exec namenode hdfs dfs -cat /output/movie_counts/part-00000 | sort -t$'\t' -k2 -nr | head -10