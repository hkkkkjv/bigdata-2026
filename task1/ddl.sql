-- Измерение: Дата (Data Mart календарь)

CREATE TABLE dim_date (
    date_key INT PRIMARY KEY,           -- YYYYMMDD формат
    full_date DATE NOT NULL,
    year INT NOT NULL,
    quarter INT NOT NULL,               -- 1-4
    month INT NOT NULL,                 -- 1-12
    month_name VARCHAR(10) NOT NULL,
    day_of_week INT NOT NULL,           -- 1-7
    day_name VARCHAR(10) NOT NULL,
    is_weekend BOOLEAN NOT NULL,
    is_holiday BOOLEAN DEFAULT FALSE,
    fiscal_year INT
);

-- Измерение: Клиенты (SCD Type 2 - историчность)

CREATE TABLE dim_customer (
    customer_sk SERIAL PRIMARY KEY,     -- суррогатный ключ
    customer_id VARCHAR(50) NOT NULL,   -- натуральный ключ из источника
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    email VARCHAR(255),
    phone VARCHAR(20),
    registration_date DATE NOT NULL,
    customer_segment VARCHAR(50),         -- VIP, Regular, New
    valid_from DATE NOT NULL,
    valid_to DATE,                      -- NULL = актуальная запись
    is_current BOOLEAN DEFAULT TRUE,
    UNIQUE(customer_id, valid_from)
);

-- Измерение: Продукты (SCD Type 2)

CREATE TABLE dim_product (
    product_sk SERIAL PRIMARY KEY,
    product_id VARCHAR(50) NOT NULL,
    product_name VARCHAR(255) NOT NULL,
    category VARCHAR(100) NOT NULL,
    subcategory VARCHAR(100),
    brand VARCHAR(100),
    supplier VARCHAR(100),
    unit_cost DECIMAL(10,2),
    unit_price DECIMAL(10,2) NOT NULL,
    valid_from DATE NOT NULL,
    valid_to DATE,
    is_current BOOLEAN DEFAULT TRUE,
    UNIQUE(product_id, valid_from)
);

-- Измерение: Регионы (иерархия: страна -> город -> магазин)

CREATE TABLE dim_region (
    region_sk SERIAL PRIMARY KEY,
    country VARCHAR(100) NOT NULL,
    city VARCHAR(100) NOT NULL,
    store_id VARCHAR(50),
    store_name VARCHAR(255),
    store_type VARCHAR(50),             -- Flagship, Standard, Online
    latitude DECIMAL(9,6),
    longitude DECIMAL(9,6)
);

-- Таблица фактов: Заказы (зерно: одна строка = одна позиция заказа)

CREATE TABLE fct_orders (
    order_sk BIGSERIAL PRIMARY KEY,
    order_id VARCHAR(50) NOT NULL,
    order_line_number INT NOT NULL,     -- позиция в заказе

    -- Внешние ключи на измерения
    date_key INT NOT NULL REFERENCES dim_date(date_key),
    customer_sk INT NOT NULL REFERENCES dim_customer(customer_sk),
    product_sk INT NOT NULL REFERENCES dim_product(product_sk),
    region_sk INT NOT NULL REFERENCES dim_region(region_sk),

    -- Меры (факты)
    quantity INT NOT NULL,
    unit_price DECIMAL(10,2) NOT NULL,
    discount_pct DECIMAL(5,2) DEFAULT 0,  -- 0.15 = 15%
    sales_amount DECIMAL(12,2) NOT NULL, -- quantity * unit_price * (1 - discount)
    cost_amount DECIMAL(12,2) NOT NULL,  -- quantity * unit_cost
    profit_amount DECIMAL(12,2) NOT NULL, -- sales - cost

    -- Дополнительные атрибуты
    payment_method VARCHAR(50),
    shipping_cost DECIMAL(10,2),

    UNIQUE(order_id, order_line_number)
);

-- Индексы для производительности
CREATE INDEX idx_fct_orders_date ON fct_orders(date_key);
CREATE INDEX idx_fct_orders_customer ON fct_orders(customer_sk);
CREATE INDEX idx_fct_orders_product ON fct_orders(product_sk);

ALTER TABLE dim_region ALTER COLUMN city DROP NOT NULL;

-- Индекс для задачи 3 (покрывающий)
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_fct_orders_product_date
    ON fct_orders(product_sk, date_key)
    INCLUDE (sales_amount, quantity);

-- Индекс для задачи 5 (покрывающий)
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_fct_orders_basket
    ON fct_orders(order_id, order_line_number)
    INCLUDE (product_sk, sales_amount);

-- Частичный индекс для быстрого поиска актуальных товаров
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_dim_product_current
    ON dim_product(product_sk) WHERE is_current = TRUE;

-- Для задачи 3: ускоряет фильтрацию по дате и группировку по товару/месяцу
CREATE INDEX CONCURRENTLY idx_fct_orders_date_prod_rev
    ON fct_orders(date_key, product_sk)
    INCLUDE (sales_amount, quantity);

-- Для задачи 5: позволяет Index Only Scan при получении категории товара
CREATE INDEX CONCURRENTLY idx_dim_product_sk_cat
    ON dim_product(product_sk)
    INCLUDE (category)
    WHERE is_current = TRUE;


-- Базовые индексы (были созданы изначально)
DROP INDEX IF EXISTS idx_fct_orders_date;
DROP INDEX IF EXISTS idx_fct_orders_customer;
DROP INDEX IF EXISTS idx_fct_orders_product;

-- Покрывающий индекс для задачи 3
DROP INDEX IF EXISTS idx_fct_orders_product_date;

-- Покрывающий индекс для задачи 5
DROP INDEX IF EXISTS idx_fct_orders_basket;

-- Частичный индекс для актуальных товаров
DROP INDEX IF EXISTS idx_dim_product_current;