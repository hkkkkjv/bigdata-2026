#!/usr/bin/env python3
# -*- coding: utf-8 -*-
import sys

current_movie = None
ratings = []
genres = []

for line in sys.stdin:
    line = line.strip()
    if not line:
        continue
    
    parts = line.split('\t', 2)
    if len(parts) != 3:
        continue
        
    movie_id, record_type, value = parts
    
    # Новый фильм — выводим результаты для предыдущего
    if movie_id != current_movie:
        # Эмитим все комбинации жанр-рейтинг для предыдущего фильма
        if current_movie and genres and ratings:
            for genre in genres:
                for rating in ratings:
                    print("{}\t{}".format(genre, rating))
        # Сброс для нового фильма
        current_movie = movie_id
        ratings = []
        genres = []
    
    # Накопление данных
    if record_type == 'R':
        ratings.append(value)
    elif record_type == 'M':
        genres.append(value)

# Не забыть обработать последний фильм!
if current_movie and genres and ratings:
    for genre in genres:
        for rating in ratings:
            print("{}\t{}".format(genre, rating))