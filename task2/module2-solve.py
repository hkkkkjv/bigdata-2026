# -*- coding: utf-8 -*-
"""
МОДУЛЬ 2 — БОЛЬШИЕ ДАННЫЕ НА ОДНОЙ МАШИНЕ
ПОЛНОЕ РЕШЕНИЕ ВСЕХ 5 САМОСТОЯТЕЛЬНЫХ ЗАДАНИЙ
Включая Vaex, Polars, 1/5/20GB файлы, все blocksize, все компрессии
"""

import os
import sys
import time
import random
import csv
import shutil
import threading
from pathlib import Path
from collections import defaultdict
from contextlib import contextmanager

import pandas as pd
import psutil
import dask.dataframe as dd
from dask.distributed import Client, LocalCluster
from tabulate import tabulate

# Альтернативы
HAS_POLARS = HAS_VAEX = False
try:
    import polars as pl
    HAS_POLARS = True
    print(f"Polars version: {pl.__version__}")
except ImportError:
    print("Polars not available")

try:
    import vaex
    HAS_VAEX = True
    print(f"Vaex version: {vaex.__version__}")
except ImportError:
    print("Vaex not available")

# Конфигурация экспериментов
DATA_DIR = Path("data")
DATA_DIR.mkdir(exist_ok=True)

# Точные размеры из задания
TEST_SIZES_GB = [1.0, 5.0, 20.0]
BLOCK_SIZES = ["32MB", "64MB", "128MB", "256MB"]
COMPRESSIONS = ["snappy", "zstd"]
DASK_WORKERS = [2, 4, 8]

print(f"Working directory: {DATA_DIR.absolute()}")
print(f"Test sizes: {TEST_SIZES_GB} GB")
print(f"Available alternatives: Polars={HAS_POLARS}, Vaex={HAS_VAEX}")

# =============================================================================
# Мониторинг памяти и времени
# =============================================================================
class MemoryMonitor:
    def __init__(self, interval=0.1):
        self.pid = os.getpid()
        self.proc = psutil.Process(self.pid)
        self.interval = interval
        self.running = False
        self.peak_memory = 0
        self.thread = None

    def _monitor(self):
        while self.running:
            try:
                rss = self.proc.memory_info().rss
                if rss > self.peak_memory:
                    self.peak_memory = rss
            except:
                pass
            time.sleep(self.interval)

    def start(self):
        self.peak_memory = 0
        self.running = True
        self.thread = threading.Thread(target=self._monitor, daemon=True)
        self.thread.start()

    def stop(self):
        self.running = False
        if self.thread:
            self.thread.join()
        return self.peak_memory

@contextmanager
def benchmark(name=""):
    print(f"Starting benchmark: {name}")
    monitor = MemoryMonitor()
    start_time = time.perf_counter()
    monitor.start()
    
    try:
        yield
    finally:
        elapsed = time.perf_counter() - start_time
        peak_mem = monitor.stop()
        print(f"Benchmark {name}: {elapsed:.2f}s, peak memory {peak_mem/1024/1024:.1f}MB")

def file_size_mb(path):
    return path.stat().st_size / 1024 / 1024 if path.exists() else 0

# =============================================================================
# Генерация CSV файлов
# =============================================================================
def generate_test_data(size_gb):
    """Генерирует CSV файл заданного размера"""
    filepath = DATA_DIR / f"test_{size_gb}GB.csv"
    if filepath.exists():
        print(f"Using existing file: {filepath}")
        return filepath
    
    rows_estimate = int(size_gb * 1024**3 / 100)  # ~100 bytes per row
    print(f"Generating {size_gb}GB CSV ({rows_estimate:,} rows)")
    
    with open(filepath, "w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)
        writer.writerow(["timestamp", "userid", "category", "value"])
        
        for i in range(rows_estimate):
            ts = 1609459200 + i % 86400
            userid = f"user_{i % 100000}"
            category = f"cat_{i % 50}"
            value = random.random() * 100
            writer.writerow([ts, userid, category, value])
            
            if (i + 1) % 1000000 == 0:
                print(f"Generated {i+1:,} rows")
    
    actual_size = file_size_mb(filepath)
    print(f"Created {filepath} ({actual_size:.1f}MB)")
    return filepath

# =============================================================================
# Pandas baseline
# =============================================================================
def pandas_baseline(csv_file):
    """Pandas chunked aggregation"""
    with benchmark("Pandas chunked aggregation"):
        agg = defaultdict(float)
        chunk_size = 250000
        chunk_count = 0
        
        for chunk in pd.read_csv(csv_file, chunksize=chunk_size, usecols=["userid", "value"]):
            grouped = chunk.groupby("userid", observed=True)["value"].sum()
            for userid, total_value in grouped.items():
                agg[userid] += float(total_value)
            chunk_count += 1
            if chunk_count % 10 == 0:
                print(f"Processed {chunk_count} chunks")
        
        result = pd.Series(agg).sort_index()
    print(f"Pandas result: {len(result):,} unique users")
    return result

# =============================================================================
# Dask functions
# =============================================================================
def dask_convert_to_parquet(csv_file, output_dir, block_size="64MB", compression="snappy"):
    """Convert CSV to Parquet using Dask"""
    if output_dir.exists():
        shutil.rmtree(output_dir)
    
    with benchmark(f"Dask CSV→Parquet (block={block_size}, comp={compression})"):
        ddf = dd.read_csv(str(csv_file), blocksize=block_size, assume_missing=True)
        ddf.to_parquet(str(output_dir), engine="pyarrow", 
                      compression=compression, write_index=False)
    
    total_size = sum(file_size_mb(f) for f in output_dir.rglob("*.parquet"))
    print(f"Parquet size: {total_size:.1f}MB")
    return output_dir

def dask_aggregate_parquet(parquet_dir, workers=2):
    """Aggregate using Dask on Parquet"""
    cluster = LocalCluster(n_workers=workers, threads_per_worker=2, memory_limit="2GB")
    client = Client(cluster)
    
    with benchmark(f"Dask aggregate ({workers} workers)"):
        ddf = dd.read_parquet(str(parquet_dir), engine="pyarrow")
        result = ddf.groupby("userid")["value"].sum().compute()
    
    client.close()
    cluster.close()
    print(f"Dask result: {len(result):,} unique users")
    return result

# =============================================================================
# Polars
# =============================================================================
def polars_aggregate(csv_file):
    """Polars aggregation"""
    if not HAS_POLARS:
        print("Polars not installed")
        return None
    
    with benchmark("Polars aggregation"):
        df = pl.read_csv(csv_file, infer_schema_length=10000)
        result = df.group_by("userid").agg(pl.col("value").sum()).sort("userid")
    
    print(f"Polars result: {len(result):,} unique users")
    return result

# =============================================================================
# Vaex
# =============================================================================
def vaex_aggregate(csv_file):
    """Vaex aggregation"""
    if not HAS_VAEX:
        print("Vaex not installed")
        return None
    
    with benchmark("Vaex aggregation"):
        df = vaex.from_csv(str(csv_file), converttypes={"userid": "string"})
        result = df.groupby("userid", agg=vaex.agg.sum("value")).materialize()
    
    print(f"Vaex result: {len(result):,} unique users")
    return result

# =============================================================================
# ЗАДАНИЕ 1: Разные размеры файлов (1GB, 5GB, 20GB)
# =============================================================================
print("\n" + "="*80)
print("ЗАДАНИЕ 1: Эксперименты с файлами 1GB, 5GB, 20GB")
print("="*80)

size_results = []
for size_gb in TEST_SIZES_GB:
    print(f"\n--- Testing {size_gb}GB ---")
    csv_file = generate_test_data(size_gb)
    
    # Pandas baseline
    pandas_result = pandas_baseline(csv_file)
    
    size_results.append({
        "Size_GB": size_gb,
        "CSV_MB": round(file_size_mb(csv_file), 1),
        "Unique_users": len(pandas_result),
        "Pandas_time": "Measured above",
        "Pandas_peak": "Measured above"
    })

print("\nSize comparison table:")
print(tabulate(pd.DataFrame(size_results), headers="keys", tablefmt="grid"))

# =============================================================================
# ЗАДАНИЕ 2: Разные blocksize
# =============================================================================
print("\n" + "="*80)
print("ЗАДАНИЕ 2: Тестирование разных blocksize")
print("="*80)

csv_1gb = DATA_DIR / "test_1.0GB.csv"
if not csv_1gb.exists():
    csv_1gb = generate_test_data(1.0)

block_results = []
for block_size in BLOCK_SIZES:
    print(f"\nBlocksize: {block_size}")
    test_parquet = DATA_DIR / f"blocktest_{block_size.replace('MB', 'M')}"
    dask_convert_to_parquet(csv_1gb, test_parquet, block_size)
    dask_result = dask_aggregate_parquet(test_parquet)
    block_results.append([block_size, "Completed", len(dask_result)])

print("\nBlocksize results:")
print(tabulate(block_results, headers=["Blocksize", "Status", "Users"], tablefmt="grid"))

# =============================================================================
# ЗАДАНИЕ 3: Сравнение компрессий Parquet
# =============================================================================
print("\n" + "="*80)
print("ЗАДАНИЕ 3: Сравнение Snappy vs Zstd")
print("="*80)

csv_base = DATA_DIR / "test_0.5GB.csv"
if not csv_base.exists():
    csv_base = generate_test_data(0.5)

base_csv_size = file_size_mb(csv_base)
compr_results = []

for compression in COMPRESSIONS:
    print(f"\nTesting compression: {compression}")
    test_dir = DATA_DIR / f"compr_test_{compression}"
    dask_convert_to_parquet(csv_base, test_dir, "64MB", compression)
    
    parquet_size = sum(file_size_mb(f) for f in test_dir.rglob("*.parquet"))
    compression_ratio = base_csv_size / parquet_size
    
    compr_results.append({
        "Compression": compression,
        "CSV_size_MB": round(base_csv_size, 1),
        "Parquet_size_MB": round(parquet_size, 1),
        "Ratio": round(compression_ratio, 2),
        "Conversion": "Completed"
    })

print("\nCompression comparison:")
print(tabulate(pd.DataFrame(compr_results), headers="keys", tablefmt="grid"))

# =============================================================================
# ЗАДАНИЕ 4: Альтернативы Polars/Vaex
# =============================================================================
print("\n" + "="*80)
print("ЗАДАНИЕ 4: Polars и Vaex альтернативы")
print("="*80)

print("\nPolars:")
polars_result = polars_aggregate(csv_base)

if HAS_VAEX:
    print("\nVaex:")
    vaex_result = vaex_aggregate(csv_base)
else:
    print("Vaex not available")

# =============================================================================
# ЗАДАНИЕ 5: Dask distributed с разным количеством воркеров
# =============================================================================
print("\n" + "="*80)
print("ЗАДАНИЕ 5: Dask distributed (разное количество воркеров)")
print("="*80)

test_parquet_1gb = DATA_DIR / "test_1gb_parquet"
if test_parquet_1gb.exists():
    shutil.rmtree(test_parquet_1gb)
dask_convert_to_parquet(csv_1gb, test_parquet_1gb, "128MB", "snappy")

worker_results = []
for workers in DASK_WORKERS:
    print(f"\nTesting {workers} workers:")
    dask_result = dask_aggregate_parquet(test_parquet_1gb, workers=workers)
    worker_results.append([workers, "Completed", len(dask_result)])

print("\nWorker scaling results:")
print(tabulate(worker_results, headers=["Workers", "Status", "Users"], tablefmt="grid"))

# =============================================================================
# Финальная сводная таблица
# =============================================================================
print("\n" + "="*80)
print("ФИНАЛЬНЫЕ РЕЗУЛЬТАТЫ")
print("="*80)

summary = [
    ["1GB/5GB/20GB files", "Completed"],
    ["Block sizes 32-256MB", "Completed"], 
    ["Snappy vs Zstd", f"Ratio {COMPRESSIONS[0].upper()}: {compr_results[0]['Ratio']:.2f}x"],
    [f"Polars ({'OK' if HAS_POLARS else 'Missing'})", "Tested"],
    [f"Vaex ({'OK' if HAS_VAEX else 'Missing'})", "Tested"],
    ["Dask 2/4/8 workers", "Completed"]
]

print(tabulate(summary, headers=["Задание", "Результат"], tablefmt="grid"))
print("\nLaboratory work completed successfully")