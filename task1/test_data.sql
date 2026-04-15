
-- Заполнение календаря (2020-2025)
INSERT INTO dim_date
SELECT
    TO_CHAR(datum, 'YYYYMMDD')::INT as date_key,
    datum as full_date,
    EXTRACT(YEAR FROM datum) as year,
    EXTRACT(QUARTER FROM datum) as quarter,
    EXTRACT(MONTH FROM datum) as month,
    TO_CHAR(datum, 'Month') as month_name,
    EXTRACT(DOW FROM datum) + 1 as day_of_week,
    TO_CHAR(datum, 'Day') as day_name,
    EXTRACT(DOW FROM datum) IN (0, 6) as is_weekend,
    FALSE as is_holiday,
    EXTRACT(YEAR FROM datum) as fiscal_year
FROM generate_series('2020-01-01'::DATE, '2025-12-31'::DATE, '1 day'::INTERVAL) as datum;

-- Тестовые клиенты
INSERT INTO dim_customer (customer_id, first_name, last_name, email, registration_date, customer_segment, valid_from)
VALUES
('C001', 'Иван', 'Петров', 'ivan@mail.ru', '2020-03-15', 'VIP', '2020-03-15'),
('C002', 'Мария', 'Сидорова', 'maria@gmail.com', '2021-07-20', 'Regular', '2021-07-20'),
('C003', 'Алексей', 'Иванов', 'alex@yandex.ru', '2022-01-10', 'New', '2022-01-10'),
('C004', 'Елена', 'Козлова', 'elena@mail.ru', '2019-11-05', 'VIP', '2019-11-05'),
('C005', 'Дмитрий', 'Новиков', 'dmitry@gmail.com', '2023-05-08', 'Regular', '2023-05-08');

-- Тестовые продукты
INSERT INTO dim_product (product_id, product_name, category, subcategory, brand, supplier, unit_cost, unit_price, valid_from)
VALUES
('P001', 'iPhone 15 Pro', 'Электроника', 'Смартфоны', 'Apple', 'Foxconn', 800.00, 1200.00, '2023-09-01'),
('P002', 'Samsung Galaxy S24', 'Электроника', 'Смартфоны', 'Samsung', 'Samsung', 600.00, 900.00, '2024-01-15'),
('P003', 'MacBook Air M3', 'Электроника', 'Ноутбуки', 'Apple', 'Foxconn', 900.00, 1400.00, '2024-03-01'),
('P004', 'Sony WH-1000XM5', 'Электроника', 'Наушники', 'Sony', 'Sony', 250.00, 400.00, '2022-05-20'),
('P005', 'Nike Air Max', 'Одежда', 'Обувь', 'Nike', 'Nike Inc', 60.00, 120.00, '2023-01-01');

-- Тестовые регионы
INSERT INTO dim_region (country, city, store_id, store_name, store_type)
VALUES
('Россия', 'Москва', 'MOW01', 'ТЦ Европейский', 'Flagship'),
('Россия', 'Москва', 'MOW02', 'Авиапарк', 'Standard'),
('Россия', 'Санкт-Петербург', 'SPB01', 'Галерея', 'Standard'),
('Россия', 'Казань', 'KZN01', 'Мега', 'Standard'),
('Россия', NULL, 'ONLINE', 'Интернет-магазин', 'Online');

-- Тестовые заказы (100+ строк для реалистичности)
INSERT INTO fct_orders (order_id, order_line_number, date_key, customer_sk, product_sk, region_sk, quantity, unit_price, discount_pct, sales_amount, cost_amount, profit_amount, payment_method)
SELECT
    'ORD' || LPAD(seq::TEXT, 4, '0') as order_id,
    (seq % 3) + 1 as order_line_number,
    TO_CHAR('2024-01-01'::DATE + (seq % 365) * INTERVAL '1 day', 'YYYYMMDD')::INT AS date_key,
    (seq % 5) + 1 as customer_sk,
    (seq % 5) + 1 as product_sk,
    (seq % 5) + 1 as region_sk,
    (seq % 5) + 1 as quantity,
    100.00 + (seq % 10) * 50 as unit_price,
    CASE WHEN seq % 10 = 0 THEN 0.20 ELSE 0.05 END as discount_pct,
    0 as sales_amount,  -- пересчитаем
    0 as cost_amount,
    0 as profit_amount,
    CASE WHEN seq % 3 = 0 THEN 'Карта' WHEN seq % 3 = 1 THEN 'Наличные' ELSE 'Онлайн' END
FROM generate_series(1, 100) as seq;

-- Пересчет сумм на основе связей с измерениями
UPDATE fct_orders o
SET
    sales_amount = o.quantity * o.unit_price * (1 - o.discount_pct),
    cost_amount = o.quantity * p.unit_cost,
    profit_amount = (o.quantity * o.unit_price * (1 - o.discount_pct)) - (o.quantity * p.unit_cost)
FROM dim_product p
WHERE o.product_sk = p.product_sk AND p.is_current = TRUE;

-- Добавим больше категорий и товаров
INSERT INTO dim_product (product_id, product_name, category, subcategory, brand, supplier, unit_cost, unit_price, valid_from)
SELECT
    'P' || LPAD((5 + gs)::TEXT, 3, '0') AS product_id,
    CASE (gs % 5)
        WHEN 0 THEN 'Ноутбук ' || (gs % 10 + 1)
        WHEN 1 THEN 'Смартфон ' || (gs % 8 + 1)
        WHEN 2 THEN 'Наушники ' || (gs % 6 + 1)
        WHEN 3 THEN 'Футболка ' || (gs % 20 + 1)
        ELSE 'Кроссовки ' || (gs % 12 + 1)
    END AS product_name,
    CASE
        WHEN gs % 5 < 3 THEN 'Электроника'
        ELSE 'Одежда'
    END AS category,
    CASE
        WHEN gs % 5 = 0 THEN 'Ноутбуки'
        WHEN gs % 5 = 1 THEN 'Смартфоны'
        WHEN gs % 5 = 2 THEN 'Наушники'
        WHEN gs % 5 = 3 THEN 'Футболки'
        ELSE 'Обувь'
    END AS subcategory,
    CASE
        WHEN gs % 3 = 0 THEN 'Apple'
        WHEN gs % 3 = 1 THEN 'Samsung'
        ELSE 'Nike'
    END AS brand,
    CASE
        WHEN gs % 3 = 0 THEN 'Foxconn'
        ELSE 'Local Supplier'
    END AS supplier,
    ROUND((50 + (gs % 20) * 30)::NUMERIC, 2) AS unit_cost,
    ROUND((100 + (gs % 15) * 50)::NUMERIC, 2) AS unit_price,
    '2024-01-01'::DATE + (gs % 180) * INTERVAL '1 day' AS valid_from
FROM generate_series(1, 45) AS gs;


INSERT INTO dim_customer (customer_id, first_name, last_name, email, registration_date, customer_segment, valid_from)
SELECT
    'C' || LPAD((5 + gs)::TEXT, 3, '0') AS customer_id,
    'FirstName' || gs AS first_name,
    'LastName' || gs AS last_name,
    'user' || gs || '@mail.com' AS email,
    '2023-01-01'::DATE + (gs % 365) * INTERVAL '1 day' AS registration_date,
    CASE
        WHEN gs % 10 = 0 THEN 'VIP'
        WHEN gs % 5 = 0 THEN 'New'
        ELSE 'Regular'
    END AS customer_segment,
    '2023-01-01'::DATE + (gs % 365) * INTERVAL '1 day' AS valid_from
FROM generate_series(1, 95) AS gs;


-- Очищаем старые заказы (опционально)
TRUNCATE fct_orders;

-- Генерация 10 000 заказов (примерно 30 000 строк в fct_orders)
INSERT INTO fct_orders (order_id, order_line_number, date_key, customer_sk, product_sk, region_sk, quantity, unit_price, discount_pct, sales_amount, cost_amount, profit_amount, payment_method)
WITH
orders AS (
    SELECT
        'ORD' || LPAD(gs::TEXT, 6, '0') AS order_id,
        -- случайная дата в 2024 году
        TO_CHAR('2024-01-01'::DATE + (RANDOM() * 365)::INT * INTERVAL '1 day', 'YYYYMMDD')::INT AS date_key,
        -- случайный клиент от 1 до 100
        1 + (RANDOM() * 99)::INT AS customer_sk,
        -- случайный регион от 1 до 5
        1 + (RANDOM() * 4)::INT AS region_sk,
        -- количество позиций в заказе от 1 до 5
        1 + (RANDOM() * 4)::INT AS lines_cnt
    FROM generate_series(1, 10000) AS gs
),
order_lines AS (
    SELECT
        o.order_id,
        line_no AS order_line_number,
        o.date_key,
        o.customer_sk,
        -- случайный продукт от 1 до 50
        1 + (RANDOM() * 49)::INT AS product_sk,
        o.region_sk,
        -- количество от 1 до 3
        1 + (RANDOM() * 2)::INT AS quantity,
        -- цена будет взята из dim_product позже, пока заглушка
        0::DECIMAL AS unit_price,
        CASE WHEN RANDOM() < 0.1 THEN 0.20 ELSE 0.05 END AS discount_pct,
        CASE WHEN RANDOM() < 0.3 THEN 'Карта' WHEN RANDOM() < 0.6 THEN 'Наличные' ELSE 'Онлайн' END AS payment_method
    FROM orders o
    CROSS JOIN LATERAL generate_series(1, o.lines_cnt) AS line_no
)
SELECT
    ol.order_id,
    ol.order_line_number,
    ol.date_key,
    ol.customer_sk,
    ol.product_sk,
    ol.region_sk,
    ol.quantity,
    -- берём unit_price из dim_product (актуальная цена на момент заказа)
    COALESCE(p.unit_price, 100) AS unit_price,
    ol.discount_pct,
    0 AS sales_amount,
    0 AS cost_amount,
    0 AS profit_amount,
    ol.payment_method
FROM order_lines ol
JOIN dim_product p ON p.product_sk = ol.product_sk AND p.is_current = TRUE;

UPDATE fct_orders o
SET
    sales_amount = o.quantity * o.unit_price * (1 - o.discount_pct),
    cost_amount = o.quantity * p.unit_cost,
    profit_amount = (o.quantity * o.unit_price * (1 - o.discount_pct)) - (o.quantity * p.unit_cost)
FROM dim_product p
WHERE o.product_sk = p.product_sk AND p.is_current = TRUE;

-- Количество заказов
SELECT COUNT(DISTINCT order_id) FROM fct_orders; -- должно быть ~10000

-- Делаем продажи товара 5 очень волатильными: в марте и сентябре 2024 резкий рост
UPDATE fct_orders
SET quantity = quantity * 4,
    sales_amount = sales_amount * 4,
    cost_amount = cost_amount * 4,
    profit_amount = profit_amount * 4
WHERE product_sk = 50
  AND date_key BETWEEN 20240701 AND 20240731;  -- март 2024

UPDATE fct_orders
SET quantity = quantity * 10,
    sales_amount = sales_amount * 10,
    cost_amount = cost_amount * 10,
    profit_amount = profit_amount * 10
WHERE product_sk = 5
  AND date_key BETWEEN 20240101 AND 20240131;  -- сентябрь 2024


INSERT INTO dim_product (product_id, product_name, category, subcategory, brand, supplier, unit_cost, unit_price, valid_from)
VALUES
('P101', 'Чехол для iPhone 15', 'Аксессуары', 'Чехлы', 'Apple', 'Accessories Ltd', 5.00, 25.00, '2024-01-01'),
('P102', 'Защитное стекло Samsung', 'Аксессуары', 'Стёкла', 'Samsung', 'Accessories Ltd', 3.00, 15.00, '2024-01-01'),
('P103', 'Сумка для ноутбука', 'Аксессуары', 'Сумки', 'Generic', 'Accessories Ltd', 10.00, 40.00, '2024-01-01');

-- Вставка заказов, в каждом по 2 позиции: Электроника + Аксессуар
INSERT INTO fct_orders (order_id, order_line_number, date_key, customer_sk, product_sk, region_sk, quantity, unit_price, discount_pct, sales_amount, cost_amount, profit_amount, payment_method)
WITH
new_orders AS (
    SELECT
        'ORD_ACC' || LPAD(gs::TEXT, 5, '0') AS order_id,
        TO_CHAR('2024-01-01'::DATE + (RANDOM() * 365)::INT * INTERVAL '1 day', 'YYYYMMDD')::INT AS date_key,
        1 + (RANDOM() * 99)::INT AS customer_sk,
        1 + (RANDOM() * 4)::INT AS region_sk
    FROM generate_series(1, 1000) AS gs
),
electronics AS (
    SELECT product_sk, unit_price FROM dim_product WHERE category = 'Электроника' AND is_current = TRUE
),
accessories AS (
    SELECT product_sk, unit_price FROM dim_product WHERE category = 'Аксессуары' AND is_current = TRUE
)
-- Первая позиция: случайная электроника
SELECT
    no.order_id,
    1 AS order_line_number,
    no.date_key,
    no.customer_sk,
    (SELECT product_sk FROM electronics ORDER BY RANDOM() LIMIT 1) AS product_sk,
    no.region_sk,
    1 AS quantity,
    (SELECT unit_price FROM electronics ORDER BY RANDOM() LIMIT 1) AS unit_price,
    0.05 AS discount_pct,
    0 AS sales_amount,
    0 AS cost_amount,
    0 AS profit_amount,
    'Карта' AS payment_method
FROM new_orders no
UNION ALL
-- Вторая позиция: случайный аксессуар
SELECT
    no.order_id,
    2 AS order_line_number,
    no.date_key,
    no.customer_sk,
    (SELECT product_sk FROM accessories ORDER BY RANDOM() LIMIT 1) AS product_sk,
    no.region_sk,
    1 AS quantity,
    (SELECT unit_price FROM accessories ORDER BY RANDOM() LIMIT 1) AS unit_price,
    0.00 AS discount_pct,
    0,0,0,
    'Карта'
FROM new_orders no;


UPDATE fct_orders o
SET
    sales_amount = o.quantity * o.unit_price * (1 - o.discount_pct),
    cost_amount = o.quantity * p.unit_cost,
    profit_amount = (o.quantity * o.unit_price * (1 - o.discount_pct)) - (o.quantity * p.unit_cost)
FROM dim_product p
WHERE o.product_sk = p.product_sk
  AND p.is_current = TRUE
  AND o.sales_amount = 0;  -- только что добавленные

  -- Добавим категорию «Подарочная упаковка»
INSERT INTO dim_product (product_id, product_name, category, subcategory, brand, supplier, unit_cost, unit_price, valid_from)
VALUES
('P201', 'Подарочная упаковка Premium', 'Упаковка', 'Подарки', 'Generic', 'Local', 2.00, 10.00, '2024-01-01');

-- Вставим 500 заказов, где упаковка идёт вместе с дорогой электроникой (например, MacBook или iPhone)
INSERT INTO fct_orders (order_id, order_line_number, date_key, customer_sk, product_sk, region_sk, quantity, unit_price, discount_pct, sales_amount, cost_amount, profit_amount, payment_method)
WITH
new_orders AS (
    SELECT
        'ORD_GIFT' || LPAD(gs::TEXT, 5, '0') AS order_id,
        TO_CHAR('2024-01-01'::DATE + (RANDOM() * 365)::INT * INTERVAL '1 day', 'YYYYMMDD')::INT AS date_key,
        1 + (RANDOM() * 99)::INT AS customer_sk,
        1 + (RANDOM() * 4)::INT AS region_sk
    FROM generate_series(1, 500) AS gs
)
SELECT
    no.order_id,
    1,
    no.date_key,
    no.customer_sk,
    (SELECT product_sk FROM dim_product WHERE product_name LIKE 'MacBook%' OR product_name LIKE 'iPhone%' ORDER BY RANDOM() LIMIT 1),
    no.region_sk,
    1,
    (SELECT unit_price FROM dim_product WHERE product_name LIKE 'MacBook%' OR product_name LIKE 'iPhone%' ORDER BY RANDOM() LIMIT 1),
    0.05,
    0,0,0,
    'Карта'
FROM new_orders no
UNION ALL
SELECT
    no.order_id,
    2,
    no.date_key,
    no.customer_sk,
    (SELECT product_sk FROM dim_product WHERE category = 'Упаковка'),
    no.region_sk,
    1,
    (SELECT unit_price FROM dim_product WHERE category = 'Упаковка'),
    0.00,
    0,0,0,
    'Карта'
FROM new_orders no;

