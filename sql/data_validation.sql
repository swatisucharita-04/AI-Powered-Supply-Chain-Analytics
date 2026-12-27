-- AI-Powered Supply Chain Analytics
-- Data Quality and Validation Checks

-- 1. Verify record counts
SELECT 'dim_customers' AS table_name, COUNT(*) AS total_records
FROM public.dim_customers
UNION ALL
SELECT 'dim_products', COUNT(*) FROM public.dim_products
UNION ALL
SELECT 'dim_targets_orders', COUNT(*) FROM public.dim_targets_orders
UNION ALL
SELECT 'fact_aggregate', COUNT(*) FROM public.fact_aggregate
UNION ALL
SELECT 'fact_order_line', COUNT(*) FROM public.fact_order_line;


-- 2. Check duplicate orders
SELECT order_id, COUNT(*) AS duplicate_count
FROM public.fact_aggregate
GROUP BY order_id
HAVING COUNT(*) > 1;


-- 3. Check duplicate order lines
SELECT order_id, product_id, COUNT(*) AS duplicate_count
FROM public.fact_order_line
GROUP BY order_id, product_id
HAVING COUNT(*) > 1;


-- 4. Check missing delivery dates
SELECT *
FROM public.fact_order_line
WHERE agreed_delivery_date IS NULL
   OR actual_delivery_date IS NULL;


-- 5. Validate order-level OTIF consistency
SELECT *
FROM public.fact_aggregate
WHERE otif IS DISTINCT FROM (on_time * in_full);


-- 6. Validate order-line OTIF consistency
SELECT *
FROM public.fact_order_line
WHERE otif IS DISTINCT FROM (on_time * in_full);


-- 7. Check invalid or missing quantities
SELECT *
FROM public.fact_order_line
WHERE order_qty < 0
   OR delivery_qty < 0
   OR order_qty IS NULL
   OR delivery_qty IS NULL;


-- 8. Check invalid or missing customer targets
SELECT *
FROM public.dim_targets_orders
WHERE ontime_target NOT BETWEEN 0 AND 100
   OR infull_target NOT BETWEEN 0 AND 100
   OR otif_target NOT BETWEEN 0 AND 100
   OR ontime_target IS NULL
   OR infull_target IS NULL
   OR otif_target IS NULL;


-- 9. Check missing customer targets
SELECT c.customer_id, c.customer_name
FROM public.dim_customers c
LEFT JOIN public.dim_targets_orders t
    ON c.customer_id = t.customer_id
WHERE t.customer_id IS NULL;


-- 10. Check order lines without matching orders
SELECT l.order_id, l.product_id
FROM public.fact_order_line l
LEFT JOIN public.fact_aggregate a
    ON l.order_id = a.order_id
WHERE a.order_id IS NULL;