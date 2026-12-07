-- Лабораторна робота №2. Створення складних SQL-запитів
-- Виконав: Чусов Дмитро, група ІПЗ-31
-- СУБД: PostgreSQL (Supabase), навчальна база Technomart
--
-- Перед запуском перевірте структуру таблиць у Supabase.
-- Скрипт спирається на назви таблиць і полів, наведені в методичних матеріалах:
-- products, categories, suppliers, customers, orders, order_items,
-- regions, employees.
-- Запускайте запити окремими блоками, особливо DDL-команди нижче.

-- ============================================================
-- РІВЕНЬ 1. JOIN, агрегатні функції та підзапити
-- ============================================================

-- 1.1. INNER JOIN: товари разом із категоріями та постачальниками.
SELECT p.product_name, c.category_name, s.company_name, p.unit_price
FROM products p
INNER JOIN categories c ON p.category_id = c.category_id
INNER JOIN suppliers s ON p.supplier_id = s.supplier_id
ORDER BY c.category_name, p.product_name;

-- 1.2. LEFT JOIN: усі клієнти, у тому числі без замовлень.
SELECT c.contact_name, c.customer_type, r.region_name,
       COUNT(o.order_id) AS order_count
FROM customers c
LEFT JOIN orders o ON c.customer_id = o.customer_id
LEFT JOIN regions r ON c.region_id = r.region_id
GROUP BY c.customer_id, c.contact_name, c.customer_type, r.region_name
ORDER BY order_count DESC, c.contact_name;

-- 1.3. Множинне з'єднання: замовлення, клієнти, позиції та товари.
SELECT o.order_id, o.order_date, c.contact_name,
       p.product_name, oi.quantity, oi.unit_price, oi.discount,
       oi.quantity * oi.unit_price * (1 - COALESCE(oi.discount, 0)) AS line_total
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id
JOIN order_items oi ON oi.order_id = o.order_id
JOIN products p ON p.product_id = oi.product_id
ORDER BY o.order_date DESC, o.order_id, p.product_name;

-- 1.4. Статистика товарів за категоріями: COUNT, AVG, MIN, MAX.
SELECT c.category_name,
       COUNT(p.product_id) AS product_count,
       ROUND(AVG(p.unit_price), 2) AS avg_price,
       MIN(p.unit_price) AS min_price,
       MAX(p.unit_price) AS max_price
FROM categories c
LEFT JOIN products p ON p.category_id = c.category_id
GROUP BY c.category_id, c.category_name
ORDER BY product_count DESC, c.category_name;

-- 1.5. Загальні продажі за регіонами. HAVING залишає регіони
-- з сумою продажів понад нуль.
SELECT r.region_name,
       SUM(oi.quantity * oi.unit_price * (1 - COALESCE(oi.discount, 0))) AS total_sales
FROM regions r
JOIN customers c ON c.region_id = r.region_id
JOIN orders o ON o.customer_id = c.customer_id
JOIN order_items oi ON oi.order_id = o.order_id
GROUP BY r.region_id, r.region_name
HAVING SUM(oi.quantity * oi.unit_price * (1 - COALESCE(oi.discount, 0))) > 0
ORDER BY total_sales DESC;

-- 1.6. Постачальники, у яких більше двох товарів.
SELECT s.supplier_id, s.company_name, COUNT(p.product_id) AS products_count
FROM suppliers s
LEFT JOIN products p ON p.supplier_id = s.supplier_id
GROUP BY s.supplier_id, s.company_name
HAVING COUNT(p.product_id) > 2
ORDER BY products_count DESC, s.company_name;

-- 1.7. Корельований підзапит: товари дорожчі за середню ціну своєї категорії.
SELECT p.product_name, p.unit_price, c.category_name
FROM products p
JOIN categories c ON c.category_id = p.category_id
WHERE p.unit_price > (
    SELECT AVG(p2.unit_price)
    FROM products p2
    WHERE p2.category_id = p.category_id
)
ORDER BY c.category_name, p.unit_price DESC;

-- 1.8. IN: клієнти, які мали замовлення у 2024 році.
SELECT c.customer_id, c.contact_name, c.customer_type
FROM customers c
WHERE c.customer_id IN (
    SELECT o.customer_id
    FROM orders o
    WHERE o.order_date >= DATE '2024-01-01'
      AND o.order_date < DATE '2025-01-01'
)
ORDER BY c.contact_name;

-- 1.9. Підзапит у SELECT: кількість проданих одиниць кожного товару.
SELECT p.product_id, p.product_name, p.unit_price,
       (
           SELECT COALESCE(SUM(oi.quantity), 0)
           FROM order_items oi
           WHERE oi.product_id = p.product_id
       ) AS units_sold
FROM products p
ORDER BY units_sold DESC, p.product_name;

-- 1.10. EXISTS: клієнти, для яких існує хоча б одне замовлення.
SELECT c.customer_id, c.contact_name
FROM customers c
WHERE EXISTS (
    SELECT 1
    FROM orders o
    WHERE o.customer_id = c.customer_id
)
ORDER BY c.contact_name;

-- ============================================================
-- РІВЕНЬ 2. Складні JOIN та віконні функції
-- ============================================================

-- 2.1. RIGHT JOIN: усі категорії, навіть якщо в них немає товарів.
SELECT c.category_name,
       COUNT(p.product_id) AS products_count,
       COALESCE(ROUND(AVG(p.unit_price), 2), 0) AS avg_price
FROM products p
RIGHT JOIN categories c ON p.category_id = c.category_id
GROUP BY c.category_id, c.category_name
ORDER BY products_count DESC, c.category_name;

-- 2.2. FULL OUTER JOIN: повний перелік категорій і товарів,
-- включно з рядками без відповідної пари.
SELECT c.category_name, p.product_name, p.unit_price
FROM categories c
FULL OUTER JOIN products p ON p.category_id = c.category_id
ORDER BY c.category_name NULLS LAST, p.product_name NULLS LAST;

-- 2.3. Self-join: працівники та їхні безпосередні керівники.
SELECT e1.first_name || ' ' || e1.last_name AS employee,
       e1.title AS employee_title,
       e2.first_name || ' ' || e2.last_name AS manager,
       e2.title AS manager_title
FROM employees e1
LEFT JOIN employees e2 ON e1.reports_to = e2.employee_id
ORDER BY manager, employee;

-- 2.4. Умовне з'єднання: кількість замовлень кожного клієнта
-- за 2024 рік; умова дати міститься безпосередньо в ON.
SELECT c.customer_id, c.contact_name, COUNT(o.order_id) AS orders_2024
FROM customers c
LEFT JOIN orders o
  ON o.customer_id = c.customer_id
 AND o.order_date >= DATE '2024-01-01'
 AND o.order_date < DATE '2025-01-01'
GROUP BY c.customer_id, c.contact_name
ORDER BY orders_2024 DESC, c.contact_name;

-- 2.5. ROW_NUMBER, RANK і DENSE_RANK: рейтинг цін у кожній категорії.
SELECT p.product_name, c.category_name, p.unit_price,
       ROW_NUMBER() OVER (
           PARTITION BY c.category_id
           ORDER BY p.unit_price DESC, p.product_name
       ) AS row_num,
       RANK() OVER (
           PARTITION BY c.category_id ORDER BY p.unit_price DESC
       ) AS price_rank,
       DENSE_RANK() OVER (
           PARTITION BY c.category_id ORDER BY p.unit_price DESC
       ) AS price_dense_rank
FROM products p
JOIN categories c ON c.category_id = p.category_id
ORDER BY c.category_name, p.unit_price DESC;

-- 2.6. LAG і LEAD: попереднє та наступне замовлення кожного клієнта.
SELECT o.customer_id, c.contact_name, o.order_id, o.order_date,
       LAG(o.order_date) OVER (
           PARTITION BY o.customer_id ORDER BY o.order_date, o.order_id
       ) AS previous_order_date,
       LEAD(o.order_date) OVER (
           PARTITION BY o.customer_id ORDER BY o.order_date, o.order_id
       ) AS next_order_date
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id
ORDER BY c.contact_name, o.order_date, o.order_id;

-- ============================================================
-- РІВЕНЬ 3. Матеріалізоване представлення, рекурсія,
-- параметризована аналітика та оптимізація
-- ============================================================

-- 3.1. Матеріалізоване представлення місячних продажів
-- у розрізі категорій і регіонів.
-- Якщо об'єкт уже існує, спочатку видаліть його або змініть назву.
CREATE MATERIALIZED VIEW mv_monthly_sales AS
SELECT EXTRACT(YEAR FROM o.order_date)::int AS sales_year,
       EXTRACT(MONTH FROM o.order_date)::int AS sales_month,
       c.category_name,
       r.region_name,
       SUM(oi.quantity * oi.unit_price *
           (1 - COALESCE(oi.discount, 0))) AS total_revenue,
       COUNT(DISTINCT o.order_id) AS orders_count,
       AVG(oi.quantity * oi.unit_price *
           (1 - COALESCE(oi.discount, 0))) AS avg_line_value
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
JOIN products p ON p.product_id = oi.product_id
JOIN categories c ON c.category_id = p.category_id
JOIN customers cu ON cu.customer_id = o.customer_id
LEFT JOIN regions r ON r.region_id = cu.region_id
WHERE o.order_status = 'delivered'
GROUP BY EXTRACT(YEAR FROM o.order_date),
         EXTRACT(MONTH FROM o.order_date),
         c.category_name, r.region_name;

-- Індекс для швидкого відбору періоду в матеріалізованому представленні.
CREATE INDEX idx_mv_monthly_sales_period
ON mv_monthly_sales (sales_year, sales_month);

-- Перегляд підсумків.
SELECT *
FROM mv_monthly_sales
ORDER BY sales_year, sales_month, total_revenue DESC;

-- Оновлення даних у матеріалізованому представленні після зміни таблиць.
-- REFRESH MATERIALIZED VIEW mv_monthly_sales;

-- 3.2. Рекурсивний CTE: дерево підпорядкування працівників.
WITH RECURSIVE employee_hierarchy AS (
    SELECT employee_id, first_name, last_name, title, reports_to,
           0 AS hierarchy_level,
           (last_name || ' ' || first_name)::varchar(1000) AS hierarchy_path
    FROM employees
    WHERE reports_to IS NULL

    UNION ALL

    SELECT e.employee_id, e.first_name, e.last_name, e.title, e.reports_to,
           eh.hierarchy_level + 1,
           (eh.hierarchy_path || ' -> ' || e.last_name || ' ' || e.first_name)::varchar(1000)
    FROM employees e
    JOIN employee_hierarchy eh ON e.reports_to = eh.employee_id
    WHERE eh.hierarchy_level < 10
)
SELECT employee_id, first_name, last_name, title,
       hierarchy_level, hierarchy_path
FROM employee_hierarchy
ORDER BY hierarchy_path;

-- 3.3. Параметризована аналітика через функцію.
-- NULL для параметра означає, що відповідний фільтр не застосовується.
CREATE OR REPLACE FUNCTION get_products_by_filter(
    p_min_price numeric DEFAULT NULL,
    p_max_price numeric DEFAULT NULL,
    p_category_id integer DEFAULT NULL
)
RETURNS TABLE (
    product_id integer,
    product_name varchar,
    unit_price numeric,
    category_id integer
)
LANGUAGE sql
AS $$
    SELECT p.product_id, p.product_name, p.unit_price, p.category_id
    FROM products p
    WHERE (p_min_price IS NULL OR p.unit_price >= p_min_price)
      AND (p_max_price IS NULL OR p.unit_price <= p_max_price)
      AND (p_category_id IS NULL OR p.category_id = p_category_id)
    ORDER BY p.unit_price DESC, p.product_name;
$$;

-- Приклад виклику функції: товари в заданому діапазоні цін.
SELECT *
FROM get_products_by_filter(500, 5000, NULL);

-- ============================================================
-- АНАЛІЗ ПРОДУКТИВНОСТІ
-- ============================================================

-- 4.1. План виконання запиту з JOIN. У Supabase виконуйте окремо.
EXPLAIN (ANALYZE, BUFFERS)
SELECT p.product_name, c.category_name, s.company_name, p.unit_price
FROM products p
JOIN categories c ON c.category_id = p.category_id
JOIN suppliers s ON s.supplier_id = p.supplier_id
WHERE p.unit_price > 1000
ORDER BY p.unit_price DESC;

-- 4.2. План виконання підрахунку замовлень клієнтів.
EXPLAIN (ANALYZE, BUFFERS)
SELECT c.customer_id, c.contact_name, COUNT(o.order_id) AS order_count
FROM customers c
LEFT JOIN orders o ON o.customer_id = c.customer_id
GROUP BY c.customer_id, c.contact_name
ORDER BY order_count DESC;

-- 4.3. Індекси для полів, які використовуються у з'єднаннях і фільтрах.
-- Перед створенням перевірте, чи не існують аналогічні індекси.
CREATE INDEX IF NOT EXISTS idx_orders_customer_date
    ON orders (customer_id, order_date);
CREATE INDEX IF NOT EXISTS idx_order_items_order
    ON order_items (order_id);
CREATE INDEX IF NOT EXISTS idx_order_items_product
    ON order_items (product_id);
CREATE INDEX IF NOT EXISTS idx_products_category_price
    ON products (category_id, unit_price);

-- Після створення індексів повторіть EXPLAIN (ANALYZE, BUFFERS)
-- для порівняння фактичного часу та плану виконання.
