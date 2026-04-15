Я подготовлю для вас комплексный план занятия по основам Hadoop для курса Big Data. Это будет практико-ориентированное занятие с теоретической базой.

## 🎯 Цели занятия

**Образовательные:**
- Понять проблематику обработки больших данных и роль Hadoop
- Освоить архитектуру HDFS и MapReduce
- Получить практические навыки работы с Hadoop

**Развивающие:**
- Развить системное мышление в области распределенных систем
- Научиться проектировать решения для Big Data

---

### Необходимые компетенции
- **Теоретические:** распределенные системы, консенсус-протоколы, отказоустойчивость
- **Практические:** установка и настройка Hadoop кластера, написание MapReduce-задач
- **Инструменты:** Docker (для быстрого развертывания), Hadoop 3.x, Python/Java

### Материалы для подготовки
- Официальная документация Apache Hadoop
- Книга "Hadoop: The Definitive Guide" (Tom White)
- Датасет для практики: логи веб-сервера или датасет MovieLens (~1GB)

### Техническая подготовка
```bash
# Рекомендуемый стек для демонстрации
- Docker Compose с Hadoop (sequenceiq/hadoop-docker или bde2020)
- Jupyter Notebook для интерактивных примеров
- Hue или Apache Ambari для визуализации (опционально)
```

---

### Часть 1: Введение и мотивация (15 мин)

**Контекст:**
- Проблема: данные растут быстрее, чем мощности одного сервера
- CAP-теорема и компромиссы в распределенных системах
- История: от Google File System и MapReduce (2004) к Apache Hadoop (2006)

**Интерактивный элемент:**
> "Представьте: у вас 10 ТБ логов. Один сервер читает со скоростью 100 МБ/с. Сколько времени займет обработка?" 
> *(Ответ: ~28 часов на одном сервере vs ~3 часа на 10 серверах)*

---

### Часть 2: Архитектура HDFS (20 мин)

**Ключевые концепции:**

| Компонент                     |          Функция                                        | Отказоустойчивость |
| NameNode                     |   Метаданные, namespace                 | HA с Active/Standby |
| DataNode                       |    Хранение блоков (128MB)              | Репликация (x3) |
| Secondary NameNode | Контрольные точки                             | Не резервный NN! |

**Принципы проектирования:**
- *Write Once, Read Many* — оптимизация под аналитику
- Локальность данных — «переносим вычисления к данным, не наоборот»
- Репликация: первая копия — локально, вторая — в другой стойке, третья — на другом узле

**Демонстрация (живое выполнение):**

```bash
# Запуск контейнера
// docker run --name hadoop -p 50070:50070 -p 8088:8088 -d sequenceiq/hadoop-docker:2.7.1

# Работа с HDFS
hdfs dfs -mkdir /user/student
hdfs dfs -put /local/data.csv /user/student/
hdfs dfs -ls /user/student
hdfs dfs -cat /user/student/data.csv | head
```

### Часть 3: Модель вычислений MapReduce (25 мин)

**Концептуальная модель:**

```
Input → Split → Map → Shuffle → Reduce → Output
         (K,V)   (K,V)    сортировка   агрегация
```

**Фаза Map:**
- InputFormat разбивает входные данные на сплиты
- RecordReader преобразует сплит в пары (key, value)
- Mapper обрабатывает каждую пару

**Фаза Reduce:**
- Shuffle: передача промежуточных данных
- Sort: группировка по ключу
- Reducer: агрегация значений

**Практический пример — Word Count:**

```python
#!/usr/bin/env python3
"""mapper.py"""
import sys

for line in sys.stdin:
    line = line.strip()
    words = line.split()
    for word in words:
        print(f"{word}\t1")
```

```python
#!/usr/bin/env python3
"""reducer.py"""
import sys
from collections import defaultdict

current_word = None
current_count = 0
word = None

for line in sys.stdin:
    line = line.strip()
    word, count = line.split('\t', 1)
    
    try:
        count = int(count)
    except ValueError:
        continue

    if current_word == word:
        current_count += count
    else:
        if current_word:
            print(f"{current_word}\t{current_count}")
        current_word = word
        current_count = count

if current_word == word:
    print(f"{current_word}\t{current_count}")
```

**Запуск на Hadoop:**
```bash
hadoop jar $HADOOP_HOME/share/hadoop/tools/lib/hadoop-streaming-*.jar \
    -input /user/student/input.txt \
    -output /user/student/output \
    -mapper "python3 mapper.py" \
    -reducer "python3 reducer.py" \
    -file mapper.py \
    -file reducer.py
```

---

### Часть 4: Экосистема Hadoop (15 мин)

**Стек технологий:**

```
┌─────────────────────────────────────┐
│  Уровень приложений: Hive, Pig, Spark          │
├────────────────────────────────────┤
│  Уровень обработки: MapReduce, YARN         │
├────────────────────────────────────┤
│  Уровень хранения: HDFS, HBase                     │
├────────────────────────────────────┤
│  Уровень ресурсов: YARN (Yet Another           │
│  Resource Negotiator)                                         │
└─────────────────────────────────────┘
```

**YARN как операционная система для Big Data:**
- ResourceManager — глобальный планировщик
- NodeManager — агент на каждом узле
- ApplicationMaster — управление конкретным приложением

---

### Часть 5: Практикум (15 мин)

**Задание для студентов (работа в парах):**

**Вариант А (базовый):** Анализ логов веб-сервера
- Найти топ-10 IP-адресов по количеству запросов
- Подсчитать распределение HTTP-статусов

**Вариант Б (продвинутый):** Анализ датасета MovieLens
- Подсчитать средний рейтинг по жанрам
- Найти фильмы с наибольшим количеством оценок

**Шаблон решения:**
```python
# mapper_movies.py — извлекает (movie_id, rating)
# reducer_avg.py — вычисляет средний рейтинг
```

---

## 📋 Материалы для студентов

### Подготовка к занятию
- Установить Docker Desktop
- Скачать образ: `docker pull sequenceiq/hadoop-docker:2.7.1`
- Освежить знания Python и базовых команд Linux

### Рекомендуемые ресурсы
1. [Hadoop Documentation](https://hadoop.apache.org/docs/stable/)
2. [HDFS Architecture Guide](https://hadoop.apache.org/docs/stable/hadoop-project-dist/hadoop-hdfs/HdfsDesign.html)
3. [MapReduce Tutorial](https://hadoop.apache.org/docs/stable/hadoop-mapreduce-client/hadoop-mapreduce-client-core/MapReduceTutorial.html)

---

## 🔧 Альтернативные сценарии

**Если нет возможности развернуть Hadoop локально:**
- Использовать [Google Cloud Dataproc](https://cloud.google.com/dataproc) (есть free tier)
- [Cloudera QuickStart VM](https://www.cloudera.com/downloads/quickstart_vms.html) (VirtualBox)
- Симулятор: [Hadoop Single Node Cluster на AWS](https://aws.amazon.com/emr/)

**Для дистанционного формата:**
- Предварительно записать видео с демонстрацией HDFS
- Использовать Jupyter Hub с общим доступом к кластеру
- Практикум через Jupyter Notebook с pyhdfs или snakebite




Настройка кластера

Pseudo-Distributed Mode (рекомендуется)
Этот вариант имитирует multi-node кластер на одной машине — идеально для понимания архитектуры.

Шаг 1: Подготовка окружения
# Создаем рабочую директорию
mkdir ~/hadoop-cluster && cd ~/hadoop-cluster

# Создаем docker-compose.yml
cat > docker-compose.yml << 'EOF'
version: '3.8'

services:
  namenode:
    image: bde2020/hadoop-namenode:2.0.0-hadoop3.2.1-java8
    container_name: namenode
    environment:
      - CLUSTER_NAME=hadoop-cluster
      - CORE_CONF_fs_defaultFS=hdfs://namenode:9000
    ports:
      - "9870:9870"  # NameNode Web UI
      - "9000:9000"  # HDFS RPC
    volumes:
      - namenode-data:/hadoop/dfs/name
    networks:
      - hadoop-network

  datanode1:
    image: bde2020/hadoop-datanode:2.0.0-hadoop3.2.1-java8
    container_name: datanode1
    environment:
      - CORE_CONF_fs_defaultFS=hdfs://namenode:9000
      - SERVICE_PRECONDITION=namenode:9870
    ports:
      - "9864:9864"  # DataNode Web UI
    volumes:
      - datanode1-data:/hadoop/dfs/data
    networks:
      - hadoop-network
    depends_on:
      - namenode

  datanode2:
    image: bde2020/hadoop-datanode:2.0.0-hadoop3.2.1-java8
    container_name: datanode2
    environment:
      - CORE_CONF_fs_defaultFS=hdfs://namenode:9000
      - SERVICE_PRECONDITION=namenode:9870
    ports:
      - "9865:9864"  # DataNode Web UI (маппинг на другой порт)
    volumes:
      - datanode2-data:/hadoop/dfs/data
    networks:
      - hadoop-network
    depends_on:
      - namenode

  resourcemanager:
    image: bde2020/hadoop-resourcemanager:2.0.0-hadoop3.2.1-java8
    container_name: resourcemanager
    environment:
      - CORE_CONF_fs_defaultFS=hdfs://namenode:9000
      - YARN_CONF_yarn_resourcemanager_hostname=resourcemanager
      - SERVICE_PRECONDITION=namenode:9000
    ports:
      - "8088:8088"  # ResourceManager Web UI
    networks:
      - hadoop-network
    depends_on:
      - namenode

  nodemanager:
    image: bde2020/hadoop-nodemanager:2.0.0-hadoop3.2.1-java8
    container_name: nodemanager
    environment:
      - CORE_CONF_fs_defaultFS=hdfs://namenode:9000
      - YARN_CONF_yarn_resourcemanager_hostname=resourcemanager
      - SERVICE_PRECONDITION=resourcemanager:8088
    ports:
      - "8042:8042"  # NodeManager Web UI
    networks:
      - hadoop-network
    depends_on:
      - resourcemanager

  historyserver:
    image: bde2020/hadoop-historyserver:2.0.0-hadoop3.2.1-java8
    container_name: historyserver
    environment:
      - CORE_CONF_fs_defaultFS=hdfs://namenode:9000
      - SERVICE_PRECONDITION=namenode:9000 resourcemanager:8088
    ports:
      - "8188:8188"  # JobHistory Web UI
    networks:
      - hadoop-network
    depends_on:
      - namenode
      - resourcemanager

volumes:
  namenode-data:
  datanode1-data:
  datanode2-data:

networks:
  hadoop-network:
    driver: bridge
EOF


Шаг 2: Запуск и проверка
# Запуск кластера
docker-compose up -d

# Ждем 30-60 секунд для инициализации
sleep 30

# Проверка статуса
docker-compose ps

# Проверка HDFS
docker exec -it namenode hdfs dfsadmin -report

# Проверка живых узлов (должно быть 2 DataNode)
docker exec -it namenode hdfs dfsadmin -report | grep "Live datanodes"

Шаг 3: Доступ к интерфейсам
Сервис
URL
Описание
NameNode
http://localhost:9870
Управление HDFS, просмотр файлов
DataNode 1
http://localhost:9864
Статус первого DataNode
DataNode 2
http://localhost:9865
Статус второго DataNode
ResourceManager
http://localhost:8088
Мониторинг YARN приложений
NodeManager
http://localhost:8042
Статус NodeManager
JobHistory
http://localhost:8188
История завершенных задач



Шаг 4: Тестовое задание WordCount
# Подготовка входных данных
docker exec -it namenode bash -c "
  mkdir -p /tmp/input && \
  echo 'hello world hello hadoop' > /tmp/input/file1.txt && \
  echo 'hadoop is great world is great' > /tmp/input/file2.txt
"
# Загрузка в HDFS
docker exec -it namenode hdfs dfs -mkdir -p /user/root/input
docker exec -it namenode hdfs dfs -put /tmp/input/*.txt /user/root/input/
# Проверка загрузки
docker exec -it namenode hdfs dfs -ls /user/root/input/
# Запуск MapReduce (встроенный пример)
docker exec -it resourcemanager bash -c "
  hadoop jar \$HADOOP_HOME/share/hadoop/mapreduce/hadoop-mapreduce-examples-*.jar \
    wordcount /user/root/input /user/root/output
"
# Проверка результата
docker exec -it namenode hdfs dfs -cat /user/root/output/part-r-00000



🎓 Задание для самостоятельной работы

Цель: Настроить кластер и выполнить анализ данных
Задачи:
Развернуть кластер (Вариант B)
Загрузить датасет (например, MovieLens 1M)
Написать MapReduce-задание для подсчета:
Количества оценок по фильмам
Среднего рейтинга по жанрам
Визуализировать результаты через веб-интерфейс
Критерии приемки:
Скриншот работающего NameNode UI с загруженными данными
Результат выполнения MapReduce-задания
Краткий отчет о времени выполнения на разном объеме данных



📊 Рекомендуемые датасеты
1. Текстовые логи (для WordCount и базового анализа)

Вариант А: Сгенерировать synthetic-данные
# Создать тестовый файл с логами (1-100 MB)
docker exec -it namenode bash -c "
mkdir -p /tmp/logs && cd /tmp/logs
# Генератор логов веб-сервера
for i in {1..10000}; do
  echo \"\$(date '+%d/%b/%Y:%H:%M:%S') \$(shuf -n 1 -e 200 201 404 500) GET /api/\$(shuf -n 1 -e users products orders)/index.html HTTP/1.1\" >> access.log
done
# IP-адреса для анализа геолокации
for i in {1..5000}; do
  printf '192.168.%d.%d\n' \$((RANDOM % 255)) \$((RANDOM % 255))
done > ips.txt
"
# Загрузить в HDFS
hdfs dfs -mkdir -p /logs
hdfs dfs -put /tmp/logs/access.log /logs/
hdfs dfs -put /tmp/logs/ips.txt /logs/


Структура для анализа:
IP-адреса → подсчет уникальных, геолокация
HTTP-статусы → распределение кодов
URL-пути → популярные endpoints
Временные метки → анализ пиковой нагрузки


2. MovieLens (для рейтингов и рекомендаций)

# Скачать и загрузить (на машине с интернетом)
wget https://files.grouplens.org/datasets/movielens/ml-1m.zip
unzip ml-1m.zip

# Формат ratings.dat: UserID::MovieID::Rating::Timestamp
# Пример: 1::1193::5::978300760

# Загрузить в HDFS
hdfs dfs -mkdir -p /movielens
hdfs dfs -put ratings.dat /movielens/

Задания для студентов:
Топ-10 фильмов по количеству оценок
Средний рейтинг по жанрам (нужен movies.dat)
Распределение оценок (1-5 звезд)


3. Государственные открытые данные (для реалистичных кейсов)

Источник
Формат
Размер
Задачи
data.gov
CSV, JSON
1MB-1GB
Аналитика, ETL
Kaggle Datasets
CSV
10MB-500MB
ML-подготовка
NYC Taxi & Limousine
CSV, Parquet
1GB+
Гео-аналитика




📋 Пример MapReduce для CSV-анализа


Mapper (Python):

#!/usr/bin/env python3
import sys

for line in sys.stdin:
    line = line.strip()
    if not line or line.startswith('date'):
        continue
    parts = line.split(',')
    if len(parts) >= 4:
        product = parts[1]
        amount = parts[2]
        print(f"{product}\t{amount}")


Reducer:

#!/usr/bin/env python3
import sys
from collections import defaultdict

totals = defaultdict(int)

for line in sys.stdin:
    product, amount = line.split('\t')
    try:
        totals[product] += int(amount)
    except:
        continue

for product, total in sorted(totals.items(), key=lambda x: -x[1])[:10]:
    print(f"{product}\t{total}")





1. Загрузить данные MovieLens

# На машине с интернетом (или внутри контейнера если есть доступ)
wget https://files.grouplens.org/datasets/movielens/ml-1m.zip
unzip ml-1m.zip

# Загрузить в HDFS
hdfs dfs -put ml-1m/ratings.dat /movielens/
hdfs dfs -put ml-1m/movies.dat /movielens/
hdfs dfs -put ml-1m/users.dat /movielens/

# Проверить
hdfs dfs -ls /movielens
hdfs dfs -cat /movielens/ratings.dat | head -5



📊 Структура данных

ratings.dat (UserID::MovieID::Rating::Timestamp)
movies.dat (MovieID::Title::Genres)


Задача 1: Количество оценок по фильмам

Mapper (mapper_count.py)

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


Reducer (reducer_count.py)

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


Запуск в Hadoop

# Загрузить скрипты в контейнер
docker cp mapper_count.py namenode:/home/hadoop/work/
docker cp reducer_count.py namenode:/home/hadoop/work/


# Сделать исполняемыми
docker exec namenode chmod +x /tmp/mapper_count.py /tmp/reducer_count.py

# Запустить MapReduce
docker exec -w /home/hadoop/work namenode bash -c "
    hadoop jar /opt/hadoop-3.2.1/share/hadoop/tools/lib/hadoop-streaming-3.2.1.jar \
        -file mapper_count.py \
        -file reducer_count.py \
        -input /movielens/ratings.dat \
        -output /output/movie_counts \
        -mapper 'python3 mapper_count.py' \
        -reducer 'python3 reducer_count.py'
"

-file mapper_count.py — без пути, только имя файла
-mapper 'python3 mapper_count.py' — тоже относительный путь
-w /home/hadoop/work — рабочая директория внутри контейнера


# Посмотреть результат (топ-10 по количеству оценок)
# ✅ Успешное завершение: должен быть файл _SUCCESS
docker exec namenode hdfs dfs -ls /output/movie_counts/

# 📊 Просмотр результатов (топ-10 фильмов по количеству оценок)
docker exec namenode hdfs dfs -cat /output/movie_counts/part-00000 | \
    sort -t$'\t' -k2 -nr | head -10

#  Общее количество уникальных фильмов
docker exec namenode hdfs dfs -cat /output/movie_counts/part-00000 | wc -l

#  Общая сумма оценок (для проверки)
docker exec namenode hdfs dfs -cat /output/movie_counts/part-00000 | \
    awk -F'\t' '{sum+=$2} END {print "Total ratings:", sum}'

Задача 2: Средний рейтинг по жанрам
Подход: Двухэтапный MapReduce (Join + Aggregation)
mapper_join.py — объединение ratings и movies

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



reducer_join.py — джойн и эмиссия пар (жанр, рейтинг)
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

# 🔴 Не забыть обработать последний фильм!
if current_movie and genres and ratings:
    for genre in genres:
        for rating in ratings:
            print("{}\t{}".format(genre, rating))


mapper_avg.py — identity mapper (просто передаёт данные)

#!/usr/bin/env python3
import sys

for line in sys.stdin:
    print(line.strip())


reducer_avg.py — вычисление среднего по жанру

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

# 🔴 Последний жанр
if current_genre and count > 0:
    avg = total / count
    print("{}\t{:.2f}\t{}".format(current_genre, avg, count))


# === JOB 1: Join ratings + movies ===
docker exec namenode hdfs dfs -rm -r /output/genre_join 2>/dev/null

docker exec -w /home/hadoop/work namenode bash -c "
    hadoop jar /opt/hadoop-3.2.1/share/hadoop/tools/lib/hadoop-streaming-3.2.1.jar \
        -file mapper_join.py \
        -file reducer_join.py \
        -input /movielens/ratings.dat \
        -input /movielens/movies.dat \
        -output /output/genre_join \
        -mapper 'python3 mapper_join.py' \
        -reducer 'python3 reducer_join.py'
"

# === JOB 2: Average by genre ===
docker exec namenode hdfs dfs -rm -r /output/genre_avg 2>/dev/null

docker exec -w /home/hadoop/work namenode bash -c "
    hadoop jar /opt/hadoop-3.2.1/share/hadoop/tools/lib/hadoop-streaming-3.2.1.jar \
        -file mapper_avg.py \
        -file reducer_avg.py \
        -input /output/genre_join/part-00000 \
        -output /output/genre_avg \
        -mapper 'python3 mapper_avg.py' \
        -reducer 'python3 reducer_avg.py'
"

# === Просмотр результатов ===
docker exec namenode hdfs dfs -cat /output/genre_avg/part-00000 | sort -t$'\t' -k2 -nr

Задача 3: Распределение оценок (1-5 звёзд)
Простой одноэтапный MapReduce
Mapper_rating_dist.py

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

reducer_rating_dist.py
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

# Последняя оценка
if current_rating:
    print("{}\t{}".format(current_rating, count))

—------—------—------—------—------—------—------—------—------—------—------—------—------—------—------

# Удалить старый вывод
docker exec namenode hdfs dfs -rm -r /output/rating_dist 2>/dev/null

# Запустить MapReduce
docker exec -w /home/hadoop/work namenode bash -c "
    hadoop jar /opt/hadoop-3.2.1/share/hadoop/tools/lib/hadoop-streaming-3.2.1.jar \
        -file mapper_rating_dist.py \
        -file reducer_rating_dist.py \
        -input /movielens/ratings.dat \
        -output /output/rating_dist \
        -mapper 'python3 mapper_rating_dist.py' \
        -reducer 'python3 reducer_rating_dist.py'
"

# Просмотр результатов
docker exec namenode hdfs dfs -cat /output/rating_dist/part-00000 | sort -t$'\t' -k1 -n

# Простая гистограмма в терминале:
docker exec namenode hdfs dfs -cat /output/rating_dist/part-00000 | sort -t$'\t' -k1 -n | \
    awk -F'\t' '{
        bar = ""; 
        for(i=0; i<$2/10000; i++) bar = bar "#"; 
        print "Rating "$1": "bar" ("$2")"
    }'



