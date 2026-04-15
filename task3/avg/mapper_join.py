#!/usr/bin/env python3
# -*- coding: utf-8 -*-
import sys
import os

# Определяем тип файла по пути
input_file = os.environ.get('mapreduce_map_input_file', '')

for line in sys.stdin:
    line = line.strip()
    if not line:
        continue
    
    parts = line.split("::")
    
    if 'ratings.dat' in input_file and len(parts) >= 3:
        # ratings: UserID::MovieID::Rating::Timestamp
        movie_id = parts[1]
        rating = parts[2]
        # Ключ: movie_id, значение: метка источника + данные
        print("{}\tR\t{}".format(movie_id, rating))
        
    elif 'movies.dat' in input_file and len(parts) >= 3:
        # movies: MovieID::Title::Genres
        movie_id = parts[0]
        genres = parts[2].split("|")  # несколько жанров
        for genre in genres:
            print("{}\tM\t{}".format(movie_id, genre.strip()))