-- ============================================================
-- ЗАДАЧА 3: ABC/XYZ-АНАЛИЗ АССОРТИМЕНТА
-- ============================================================

-- ---------------------------------------------------------------
-- ШАГ 1. Базовая агрегация продаж по товарам за 12 месяцев
-- ---------------------------------------------------------------
-- Индексный совет: idx_fct_orders_product уже существует.
-- Для date_key добавьте составной индекс если нет:
--   CREATE INDEX idx_fct_orders_product_date ON fct_orders(product_sk, date_key);

SET enable_indexscan = ON;
SET enable_bitmapscan = ON;
--3586/3557
EXPLAIN
WITH
-- Определяем границу «последние 12 месяцев»
date_bounds AS (
    SELECT
        MAX(d.full_date)                            AS max_order_date,
        TO_CHAR(MAX(d.full_date) - INTERVAL '12 months',
                'YYYYMMDD')::INT                    AS cutoff_key,
        TO_CHAR(MAX(d.full_date) - INTERVAL '3 months',
                'YYYYMMDD')::INT                    AS new_item_cutoff
    FROM fct_orders o
    JOIN dim_date d ON d.date_key = o.date_key
),

-- Ежемесячные продажи каждого товара
monthly_sales AS (
    SELECT
        o.product_sk,
        d.year,
        d.month,
        SUM(o.sales_amount) AS monthly_revenue
    FROM fct_orders        o
    JOIN dim_date          d ON d.date_key = o.date_key
    JOIN date_bounds       b ON d.date_key >= b.cutoff_key
    GROUP BY o.product_sk, d.year, d.month
),

-- ---------------------------------------------------------------
-- ШАГ 2. Агрегаты для ABC: суммарная выручка по каждому товару
-- ---------------------------------------------------------------
product_revenue AS (
    SELECT
        product_sk,
        COUNT(DISTINCT year * 100 + month) AS months_active, -- кол-во активных месяцев
        SUM(monthly_revenue)               AS total_revenue,
        AVG(monthly_revenue)               AS avg_monthly_revenue,
        -- Для XYZ нужны stddev и cv
        STDDEV_POP(monthly_revenue)        AS stddev_revenue
    FROM monthly_sales
    GROUP BY product_sk
),

-- ---------------------------------------------------------------
-- ШАГ 3. ABC-классификация через нарастающий итог
-- ---------------------------------------------------------------
abc_ranking AS (
    SELECT
        pr.*,
        -- Нарастающий итог (нужен ORDER BY по убыванию выручки)
        SUM(pr.total_revenue) OVER (
            ORDER BY pr.total_revenue DESC
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        )                                                   AS running_total,
        SUM(pr.total_revenue) OVER ()                       AS grand_total
    FROM product_revenue pr
),

abc_classified AS (
    SELECT
        ar.*,
        ROUND(running_total / NULLIF(grand_total, 0) * 100, 2) AS cumulative_pct,
        CASE
            WHEN running_total / NULLIF(grand_total, 0) <= 0.80 THEN 'A'
            WHEN running_total / NULLIF(grand_total, 0) <= 0.95 THEN 'B'
            ELSE                                                      'C'
        END AS abc_class
    FROM abc_ranking ar
),

-- ---------------------------------------------------------------
-- ШАГ 4. XYZ-классификация: коэффициент вариации (CV = stddev/avg)
-- Новые товары (< 3 мес.) → отдельная категория «New»
-- ---------------------------------------------------------------
xyz_classified AS (
    SELECT
        ac.*,
        -- CV вычисляем только при avg > 0 и достаточном числе точек
        CASE
            WHEN ac.months_active < 3  THEN NULL   -- новый товар, CV не считаем
            WHEN ac.avg_monthly_revenue = 0 THEN 0
            ELSE ROUND(ac.stddev_revenue / ac.avg_monthly_revenue, 4)
        END AS cv,

        CASE
            WHEN ac.months_active < 3                                        THEN 'New'
            WHEN ac.avg_monthly_revenue = 0                                  THEN 'Z'
            WHEN ac.stddev_revenue / NULLIF(ac.avg_monthly_revenue, 0) < 0.5  THEN 'X'
            WHEN ac.stddev_revenue / NULLIF(ac.avg_monthly_revenue, 0) < 1.0  THEN 'Y'
            ELSE                                                              'Z'
        END AS xyz_class
    FROM abc_classified ac
),

-- ---------------------------------------------------------------
-- ШАГ 5. Финальный результат: матрица 9 сегментов + рекомендации
-- ---------------------------------------------------------------
final_abc_xyz AS (
    SELECT
        xz.product_sk,
        p.product_name,
        p.category,
        p.subcategory,
        p.brand,
        ROUND(xz.total_revenue, 2)       AS total_revenue,
        ROUND(xz.avg_monthly_revenue, 2) AS avg_monthly_revenue,
        xz.months_active,
        xz.cumulative_pct,
        xz.abc_class,
        xz.xyz_class,
        CASE
            WHEN xz.xyz_class = 'New'  THEN 'New'
            ELSE xz.abc_class || xz.xyz_class
        END                              AS segment,
        xz.cv,

        -- Рекомендации по сегментам
        CASE xz.abc_class || xz.xyz_class
            WHEN 'AX' THEN 'Страховой запас, приоритет в поставках, автозаказ'
            WHEN 'AY' THEN 'Страховой запас, приоритет в поставках, мониторинг спроса'
            WHEN 'AZ' THEN 'Анализ причин вариативности, резервные поставщики'
            WHEN 'BX' THEN 'Умеренный страховой запас, плановые поставки'
            WHEN 'BY' THEN 'Умеренный запас, пересмотр периодичности заказов'
            WHEN 'BZ' THEN 'Выяснить причины скачков, рассмотреть JIT-поставки'
            WHEN 'CX' THEN 'Автоматизировать закупки, минимальный страховой запас'
            WHEN 'CY' THEN 'Автоматизировать закупки, редкие заказы'
            WHEN 'CZ' THEN 'Рассмотреть исключение из ассортимента'
            ELSE            'Новый товар — накопить историю (мин. 3 мес.)'
        END                              AS recommendation
    FROM xyz_classified xz
    JOIN dim_product    p  ON p.product_sk = xz.product_sk
                           AND p.is_current = TRUE
)

SELECT * FROM final_abc_xyz
ORDER BY total_revenue DESC;


-- ============================================================
-- АНАЛИЗ ПРОИЗВОДИТЕЛЬНОСТИ: ABC/XYZ
-- ============================================================

-- ПЛАН 1: базовый запрос БЕЗ составного индекса
-- EXPLAIN (ANALYZE, BUFFERS)
-- SELECT product_sk, date_key, sales_amount FROM fct_orders;
-- → Ожидаем Seq Scan на fct_orders: все строки, много буферных чтений.

-- ПЛАН 2: с составным индексом на (product_sk, date_key)
-- CREATE INDEX idx_fct_orders_product_date ON fct_orders(product_sk, date_key)
--     INCLUDE (sales_amount);
-- EXPLAIN (ANALYZE, BUFFERS)
-- SELECT product_sk, date_key, sales_amount
-- FROM fct_orders WHERE date_key >= 20240101;
-- → Index Only Scan: планировщик не трогает heap при включении sales_amount в INCLUDE.

-- ПЛАН 3: партиционирование по дате (PostgreSQL 10+) — для больших данных
-- CREATE TABLE fct_orders_2024 PARTITION OF fct_orders
--     FOR VALUES FROM (20240101) TO (20241231);
-- → Partition Pruning исключает все таблицы кроме нужного года.

-- Сравнение cost при разных объёмах:
--   100 строк   → Seq Scan быстрее (btree overhead > scan cost)
--   10 000 строк → индекс начинает выигрывать при selectivity < 20%
--   1 000 000+  → составной covering index критичен, партиционирование обязательно

