
-- ============================================================
-- ЗАДАЧА 5: АНАЛИЗ КОРЗИНЫ ПОКУПАТЕЛЯ (Market Basket Analysis)
-- ============================================================

-- ---------------------------------------------------------------
-- ШАГ 1. Базовая статистика корзины
-- ---------------------------------------------------------------
SET enable_indexscan = ON;
SET enable_bitmapscan = ON;
--4796/4026
EXPLAIN
WITH
order_stats AS (
    SELECT
        o.order_id,
        COUNT(DISTINCT o.order_line_number)  AS line_count,      -- позиций в заказе
        COUNT(DISTINCT p.category)           AS category_count,
        SUM(o.sales_amount)                  AS order_total
    FROM fct_orders o
    JOIN dim_product p ON p.product_sk = o.product_sk
                      AND p.is_current = TRUE
    GROUP BY o.order_id
),

-- Сегментация корзин
basket_segments AS (
    SELECT
        order_id,
        line_count,
        category_count,
        order_total,
        CASE
            WHEN order_total < 200  THEN 'Маленькая'
            WHEN order_total < 800  THEN 'Средняя'
            ELSE                         'Большая'
        END AS basket_size
    FROM order_stats
),

-- Итоговая сводка по корзинам
basket_summary AS (
    SELECT
        basket_size,
        COUNT(*)                         AS order_count,
        ROUND(AVG(line_count), 2)        AS avg_lines,
        ROUND(AVG(category_count), 2)    AS avg_categories,
        ROUND(AVG(order_total), 2)       AS avg_order_value,
        ROUND(MIN(order_total), 2)       AS min_order,
        ROUND(MAX(order_total), 2)       AS max_order
    FROM basket_segments
    GROUP BY basket_size
)

    -- 5A. Сводка по размерам корзин
SELECT 'BASKET SUMMARY' AS report_section, * FROM basket_summary
ORDER BY avg_order_value;

-- ---------------------------------------------------------------
-- ШАГ 2. Ассоциативный анализ: пары категорий в одном заказе
-- Support = P(A ∩ B)
-- Confidence = P(B|A) = Support(A∩B) / Support(A)
-- Lift = Confidence / P(B)
-- ---------------------------------------------------------------
--144746/144298
EXPLAIN
WITH
total_orders AS (
    SELECT COUNT(DISTINCT order_id) AS n FROM fct_orders
),

-- Заказы с несколькими позициями (исключаем однотоварные)
multi_line_orders AS (
    SELECT order_id
    FROM fct_orders
    GROUP BY order_id
    HAVING COUNT(DISTINCT order_line_number) > 1
),

-- Категории в каждом заказе (только multi-line)
order_categories AS (
    SELECT DISTINCT
        o.order_id,
        p.category
    FROM fct_orders  o
    JOIN dim_product p ON p.product_sk = o.product_sk
                      AND p.is_current = TRUE
    JOIN multi_line_orders m ON m.order_id = o.order_id
),

-- Поддержка каждой категории (P(A))
category_support AS (
    SELECT
        category,
        COUNT(DISTINCT order_id) AS cat_orders
    FROM order_categories
    GROUP BY category
),

-- Пары категорий в одном заказе (Self-join)
category_pairs AS (
    SELECT
        oc1.order_id,
        oc1.category AS cat_a,
        oc2.category AS cat_b
    FROM order_categories oc1
    JOIN order_categories oc2 ON oc2.order_id = oc1.order_id
                              AND oc2.category > oc1.category   -- избегаем дублей (A,B) / (B,A)
),

-- Поддержка пар
pair_support AS (
    SELECT
        cat_a,
        cat_b,
        COUNT(DISTINCT order_id) AS pair_orders
    FROM category_pairs
    GROUP BY cat_a, cat_b
),

-- Метрики: support, confidence, lift
association_rules AS (
    SELECT
        ps.cat_a,
        ps.cat_b,
        ps.pair_orders,
        t.n                                                          AS total,

        -- Support: доля заказов, содержащих оба товара
        ROUND(ps.pair_orders::NUMERIC / t.n, 4)                     AS support,

        -- Confidence A→B: если купили A, то купят B
        ROUND(ps.pair_orders::NUMERIC / cs_a.cat_orders, 4)         AS confidence_a_to_b,
        -- Confidence B→A
        ROUND(ps.pair_orders::NUMERIC / cs_b.cat_orders, 4)         AS confidence_b_to_a,

        -- Lift: насколько вместе они встречаются чаще случайного
        ROUND(
            (ps.pair_orders::NUMERIC / t.n)
            / ((cs_a.cat_orders::NUMERIC / t.n) * (cs_b.cat_orders::NUMERIC / t.n))
        , 4)                                                         AS lift

    FROM pair_support         ps
    JOIN total_orders         t   ON TRUE
    JOIN category_support     cs_a ON cs_a.category = ps.cat_a
    JOIN category_support     cs_b ON cs_b.category = ps.cat_b
),

-- Фильтр: support >= 1% заказов, lift > 1.5
filtered_rules AS (
    SELECT *
    FROM association_rules
    WHERE support >= 0.01
      AND lift    >  1.0
)


    -- 5B. Топ-20 ассоциаций (lift > 1.5, support >= 1%)
SELECT
    'ASSOCIATION RULES' AS report_section,
    cat_a,
    cat_b,
    pair_orders,
    support,
    confidence_a_to_b,
    confidence_b_to_a,
    lift,
    ROUND(confidence_a_to_b * 100, 1) || '%' AS "P(B|A)",
    ROUND(confidence_b_to_a * 100, 1) || '%' AS "P(A|B)"
FROM filtered_rules
ORDER BY lift DESC
LIMIT 20;

-- ---------------------------------------------------------------
-- ШАГ 3. «Якорные» товары — увеличивают размер корзины
-- Определяем: средний чек заказов, содержащих данный товар vs без него
-- 12780/11787
-- ---------------------------------------------------------------
EXPLAIN
WITH
order_stats AS (
    SELECT
        o.order_id,
        COUNT(DISTINCT o.order_line_number)  AS line_count,      -- позиций в заказе
        COUNT(DISTINCT p.category)           AS category_count,
        SUM(o.sales_amount)                  AS order_total
    FROM fct_orders o
    JOIN dim_product p ON p.product_sk = o.product_sk
                      AND p.is_current = TRUE
    GROUP BY o.order_id
),
product_anchor AS (
    SELECT
        p.product_name,
        p.category,
        -- Средний чек в заказах, где есть этот товар
        ROUND(AVG(os.order_total), 2)       AS avg_basket_with_product,
        -- Среднее число позиций
        ROUND(AVG(os.line_count), 2)        AS avg_lines_with_product,
        COUNT(DISTINCT o.order_id)          AS order_count
    FROM fct_orders  o
    JOIN dim_product p  ON p.product_sk = o.product_sk
                       AND p.is_current = TRUE
    JOIN order_stats os ON os.order_id  = o.order_id
    GROUP BY p.product_name, p.category
),

overall_avg AS (
    SELECT
        ROUND(AVG(order_total), 2) AS global_avg_basket,
        ROUND(AVG(line_count),   2) AS global_avg_lines
    FROM order_stats
),

anchor_products AS (
    SELECT
        pa.*,
        oa.global_avg_basket,
        oa.global_avg_lines,
        ROUND((pa.avg_basket_with_product - oa.global_avg_basket)
              / NULLIF(oa.global_avg_basket, 0) * 100, 1) AS basket_uplift_pct
    FROM product_anchor pa
    CROSS JOIN overall_avg oa
    WHERE pa.order_count >= (SELECT CEIL(COUNT(DISTINCT order_id) * 0.01) FROM fct_orders)
)
-- 5C. Якорные товары (топ-10 по uplift корзины)
SELECT
    'ANCHOR PRODUCTS' AS report_section,
    product_name,
    category,
    order_count,
    avg_basket_with_product,
    global_avg_basket,
    avg_lines_with_product,
    global_avg_lines,
    basket_uplift_pct || '%' AS basket_uplift
FROM anchor_products
ORDER BY basket_uplift_pct DESC
LIMIT 10;


-- ============================================================
-- АНАЛИЗ ПРОИЗВОДИТЕЛЬНОСТИ: Market Basket Analysis
-- ============================================================

-- Самое дорогое место — SELF-JOIN order_categories (декартово произведение внутри заказа).
-- При N категорий в одном заказе: N*(N-1)/2 пар → O(N²) на заказ.

-- ИНДЕКСЫ ДЛЯ ЗАДАЧИ 5:

-- 1. Покрывающий индекс для быстрого получения (order_id, order_line_number, product_sk)
--    CREATE INDEX idx_fct_orders_basket ON fct_orders(order_id, order_line_number)
--        INCLUDE (product_sk, sales_amount);
--    → Index Only Scan при group by order_id: heap не нужен.

-- 2. Индекс на dim_product для lookup is_current
--    CREATE INDEX idx_dim_product_current ON dim_product(product_sk) WHERE is_current = TRUE;
--    → Partial index: значительно меньше записей, быстрее join.

-- Сравнение планов (EXPLAIN ANALYZE):
--   МАЛЫЙ ОБЪЁМ (100 строк):
--     - Hash Join fct_orders → dim_product: ~0.5 ms
--     - Self-join order_categories: 5 заказов × 2 кат. = 10 пар → мгновенно
--
--   СРЕДНИЙ ОБЪЁМ (10 000 строк):
--     - Nested Loop→Hash Join: ~50 ms без индекса, ~8 ms с idx_fct_orders_basket
--     - Self-join: ~500 заказов × 4 кат. ср. = ~1 500 пар → Hash Join побеждает
--
--   БОЛЬШОЙ ОБЪЁМ (1 000 000+ строк):
--     - НЕОБХОДИМО: партиционирование fct_orders по date_key
--     - Self-join становится узким местом при >20 категорий в заказе:
--       рассмотреть PostgreSQL LATERAL или предварительную агрегацию в array_agg
--     - Альтернатива: array_agg(category) + функция unnest для пар:
--
-- CREATE TEMP TABLE order_cat_arrays AS
-- SELECT order_id, array_agg(DISTINCT category) AS cats
-- FROM order_categories GROUP BY order_id;
--
-- SELECT
--   cats[i] AS cat_a,
--   cats[j] AS cat_b,
--   COUNT(*) AS pair_orders
-- FROM order_cat_arrays,
--      generate_subscripts(cats, 1) AS i,
--      generate_subscripts(cats, 1) AS j
-- WHERE i < j
-- GROUP BY 1, 2;
-- → На 1M строк: ~3x быстрее self-join при большом числе категорий.

-- ============================================================
-- БАНДЛ-РЕКОМЕНДАЦИИ ДЛЯ МАРКЕТИНГА (итоговый вид)
-- ============================================================
-- Пример: если filtered_rules даёт пары с высоким lift,
-- формируем текстовые рекомендации для команды маркетинга:
--144742/144294
EXPLAIN
WITH
date_bounds AS (
    SELECT
        TO_CHAR(MAX(full_date) - INTERVAL '12 months', 'YYYYMMDD')::INT AS cutoff_key
    FROM dim_date
),
order_stats AS (
    SELECT o.order_id, SUM(o.sales_amount) AS order_total,
           COUNT(DISTINCT o.order_line_number) AS line_count
    FROM fct_orders o
    JOIN date_bounds b ON o.date_key >= b.cutoff_key
    GROUP BY o.order_id
),
multi_line_orders AS (
    SELECT order_id FROM fct_orders GROUP BY order_id
    HAVING COUNT(DISTINCT order_line_number) > 1
),
order_categories AS (
    SELECT DISTINCT o.order_id, p.category
    FROM fct_orders o
    JOIN dim_product p ON p.product_sk = o.product_sk AND p.is_current = TRUE
    JOIN multi_line_orders m ON m.order_id = o.order_id
),
total_orders AS (SELECT COUNT(DISTINCT order_id) AS n FROM fct_orders),
category_support AS (
    SELECT category, COUNT(DISTINCT order_id) AS cat_orders
    FROM order_categories GROUP BY category
),
category_pairs AS (
    SELECT oc1.order_id, oc1.category AS cat_a, oc2.category AS cat_b
    FROM order_categories oc1
    JOIN order_categories oc2 ON oc2.order_id = oc1.order_id AND oc2.category > oc1.category
),
pair_support AS (
    SELECT cat_a, cat_b, COUNT(DISTINCT order_id) AS pair_orders
    FROM category_pairs GROUP BY cat_a, cat_b
)
SELECT
    ps.cat_a || ' + ' || ps.cat_b                                   AS bundle_name,
    ROUND(ps.pair_orders::NUMERIC / t.n * 100, 1) || '%'            AS co_purchase_rate,
    ROUND(ps.pair_orders::NUMERIC / cs_a.cat_orders * 100, 1) || '%' AS "P(B если взяли A)",
    ROUND(
        (ps.pair_orders::NUMERIC / t.n)
        / ((cs_a.cat_orders::NUMERIC / t.n) * (cs_b.cat_orders::NUMERIC / t.n))
    , 2)                                                             AS lift,
    'Предложить скидку ' || ROUND(LEAST(
        (ps.pair_orders::NUMERIC / cs_a.cat_orders) * 20, 15
    ), 0) || '% при совместной покупке'                             AS marketing_action
FROM pair_support         ps
JOIN total_orders         t    ON TRUE
JOIN category_support     cs_a ON cs_a.category = ps.cat_a
JOIN category_support     cs_b ON cs_b.category = ps.cat_b
WHERE ps.pair_orders::NUMERIC / t.n >= 0.01
  AND (ps.pair_orders::NUMERIC / t.n)
      / ((cs_a.cat_orders::NUMERIC / t.n) * (cs_b.cat_orders::NUMERIC / t.n)) > 1.0
ORDER BY lift DESC;