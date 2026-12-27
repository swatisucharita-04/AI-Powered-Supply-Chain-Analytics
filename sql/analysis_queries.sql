-- ---------------------------------------------------------------------
-- SECTION 1 - DATA PROFILING AND INTEGRITY
-- Run these first: they establish grain, scale and trust in the facts.
-- ---------------------------------------------------------------------

-- 01 - Data profiling: row counts, grain and date coverage for every table
--      used downstream. Confirms fact_aggregate is 1 row per order and
--      fixes the reporting window before any KPI is calculated.
SELECT 'fact_aggregate' AS tbl, COUNT(*) AS n_rows, COUNT(DISTINCT order_id) AS n_orders, COUNT(DISTINCT customer_id) AS n_customers, MIN(order_placement_date) AS min_dt, MAX(order_placement_date) AS max_dt FROM public.fact_aggregate
UNION ALL
SELECT 'fact_order_line', COUNT(*), COUNT(DISTINCT order_id), COUNT(DISTINCT customer_id), MIN(order_placement_date), MAX(order_placement_date) FROM public.fact_order_line
UNION ALL
SELECT 'dim_customers', COUNT(*), NULL, COUNT(DISTINCT customer_id), NULL, NULL FROM public.dim_customers
UNION ALL
SELECT 'dim_products', COUNT(*), NULL, NULL, NULL, NULL FROM public.dim_products
UNION ALL
SELECT 'dim_targets_orders', COUNT(*), NULL, COUNT(DISTINCT customer_id), NULL, NULL FROM public.dim_targets_orders;


-- 02 - Target scale check: min / max / average of the three target columns
--      and a count of nulls. Proves the targets are on a 0-100 scale
--      (not 0-1 fractions) so gaps in query 10 are true percentage points.
SELECT
  COUNT(*) AS n_customers_with_targets,
  MIN(ontime_target) AS min_ontime, MAX(ontime_target) AS max_ontime, ROUND(AVG(ontime_target),4) AS avg_ontime,
  MIN(infull_target) AS min_infull, MAX(infull_target) AS max_infull, ROUND(AVG(infull_target),4) AS avg_infull,
  MIN(otif_target) AS min_otif, MAX(otif_target) AS max_otif, ROUND(AVG(otif_target),4) AS avg_otif,
  COUNT(*) FILTER (WHERE ontime_target IS NULL) AS null_ontime,
  COUNT(*) FILTER (WHERE otif_target IS NULL) AS null_otif
FROM public.dim_targets_orders;


-- 03 - Currency as country proxy: customers, cities and order volume per
--      currency. Establishes the India (INR) vs USA (USD) split used in
--      query 08, and shows the proxy is not one-city-per-currency.
SELECT c.currency, COUNT(DISTINCT c.customer_id) AS n_customers, COUNT(DISTINCT c.city) AS n_cities,
       COUNT(f.order_id) AS n_orders
FROM public.dim_customers c
LEFT JOIN public.fact_aggregate f ON f.customer_id = c.customer_id
GROUP BY c.currency
ORDER BY n_orders DESC;


-- 04 - Overall KPIs: headline order-level OT %, IF % and OTIF % with the
--      underlying order counts, so every rate is auditable and additive.
SELECT
  COUNT(*) AS total_orders,
  COUNT(DISTINCT customer_id) AS active_customers,
  SUM(on_time) AS orders_on_time,
  SUM(in_full) AS orders_in_full,
  SUM(otif) AS orders_otif,
  ROUND(100.0 * SUM(on_time) / COUNT(*), 2) AS ot_pct,
  ROUND(100.0 * SUM(in_full) / COUNT(*), 2) AS if_pct,
  ROUND(100.0 * SUM(otif) / COUNT(*), 2) AS otif_pct
FROM public.fact_aggregate;


-- 05 - Flag integrity: tests that all three flags are strictly 0/1, that
--      none are null, and that otif is always the product of on_time and
--      in_full. Also quantifies the two single-dimension failure groups
--      (on time but short, and complete but late).
SELECT
  COUNT(*) FILTER (WHERE on_time NOT IN (0,1)) AS bad_on_time_vals,
  COUNT(*) FILTER (WHERE in_full NOT IN (0,1)) AS bad_in_full_vals,
  COUNT(*) FILTER (WHERE otif NOT IN (0,1)) AS bad_otif_vals,
  COUNT(*) FILTER (WHERE on_time IS NULL OR in_full IS NULL OR otif IS NULL) AS any_null_flag,
  COUNT(*) FILTER (WHERE otif <> on_time * in_full) AS otif_not_equal_ot_x_if,
  COUNT(*) FILTER (WHERE on_time = 1 AND in_full = 0) AS on_time_but_not_in_full,
  COUNT(*) FILTER (WHERE on_time = 0 AND in_full = 1) AS in_full_but_not_on_time
FROM public.fact_aggregate;


-- ---------------------------------------------------------------------
-- SECTION 2 - CORE PERFORMANCE VIEWS
-- ---------------------------------------------------------------------

-- 06 - Customer performance league table: orders, OT / IF / OTIF counts
--      and rates per customer, ranked best to worst by OTIF. Grouped by
--      name + city because customer_name repeats across cities.
SELECT c.customer_name, c.city, c.currency,
       COUNT(f.order_id) AS total_orders,
       SUM(f.on_time) AS orders_ot,
       SUM(f.in_full) AS orders_if,
       SUM(f.otif) AS orders_otif,
       ROUND(100.0 * SUM(f.on_time) / COUNT(f.order_id), 2) AS ot_pct,
       ROUND(100.0 * SUM(f.in_full) / COUNT(f.order_id), 2) AS if_pct,
       ROUND(100.0 * SUM(f.otif) / COUNT(f.order_id), 2) AS otif_pct
FROM public.dim_customers c
JOIN public.fact_aggregate f ON f.customer_id = c.customer_id
GROUP BY c.customer_name, c.city, c.currency
ORDER BY otif_pct DESC, total_orders DESC;


-- 07 - Monthly delivery trend: OT / IF / OTIF per calendar month with the
--      first and last order date in each month. The date range exposes
--      partial months (May 2025 ends on the 17th in this dataset).
SELECT TO_CHAR(DATE_TRUNC('month', order_placement_date), 'YYYY-MM') AS month,
       COUNT(*) AS total_orders,
       SUM(on_time) AS orders_ot,
       SUM(in_full) AS orders_if,
       SUM(otif) AS orders_otif,
       ROUND(100.0 * SUM(on_time) / COUNT(*), 2) AS ot_pct,
       ROUND(100.0 * SUM(in_full) / COUNT(*), 2) AS if_pct,
       ROUND(100.0 * SUM(otif) / COUNT(*), 2) AS otif_pct,
       MIN(order_placement_date) AS first_day,
       MAX(order_placement_date) AS last_day
FROM public.fact_aggregate
GROUP BY DATE_TRUNC('month', order_placement_date)
ORDER BY 1;


-- 08 - Country comparison using currency as the proxy: customer count,
--      order share, OT / IF / OTIF and the missed-OTIF order count per
--      market. Window SUM gives each market's share of total orders.
SELECT CASE c.currency WHEN 'INR' THEN 'India' WHEN 'USD' THEN 'USA' ELSE c.currency END AS country_proxy,
       c.currency,
       COUNT(DISTINCT c.customer_id) AS n_customers,
       COUNT(f.order_id) AS total_orders,
       ROUND(100.0 * COUNT(f.order_id) / SUM(COUNT(f.order_id)) OVER (), 2) AS order_share_pct,
       ROUND(100.0 * SUM(f.on_time) / COUNT(f.order_id), 2) AS ot_pct,
       ROUND(100.0 * SUM(f.in_full) / COUNT(f.order_id), 2) AS if_pct,
       ROUND(100.0 * SUM(f.otif) / COUNT(f.order_id), 2) AS otif_pct,
       SUM(f.otif) AS orders_otif,
       COUNT(f.order_id) - SUM(f.otif) AS orders_missed_otif
FROM public.dim_customers c
JOIN public.fact_aggregate f ON f.customer_id = c.customer_id
GROUP BY c.currency
ORDER BY total_orders DESC;


-- 09 - City / currency map: validates the country proxy by showing which
--      cities sit under each currency and how many customers each holds.
SELECT currency, city, COUNT(*) AS n_customers
FROM public.dim_customers
GROUP BY currency, city
ORDER BY currency, city;


-- ---------------------------------------------------------------------
-- SECTION 3 - ACTUAL VERSUS TARGET
-- ---------------------------------------------------------------------

-- 10 - Target gap analysis: per-customer actual OT / IF / OTIF against
--      that customer's own targets, with the gap in percentage points and
--      a Meets/Misses flag. Targets were verified as 0-100 in query 02,
--      so subtracting the raw percentages is dimensionally correct.
WITH actuals AS (
  SELECT f.customer_id,
         COUNT(*) AS total_orders,
         ROUND(100.0 * SUM(f.on_time) / COUNT(*), 2) AS actual_ot,
         ROUND(100.0 * SUM(f.in_full) / COUNT(*), 2) AS actual_if,
         ROUND(100.0 * SUM(f.otif) / COUNT(*), 2) AS actual_otif
  FROM public.fact_aggregate f
  GROUP BY f.customer_id
)
SELECT c.customer_name, c.currency, a.total_orders,
       a.actual_ot, t.ontime_target, ROUND(a.actual_ot - t.ontime_target, 2) AS ot_gap,
       a.actual_if, t.infull_target, ROUND(a.actual_if - t.infull_target, 2) AS if_gap,
       a.actual_otif, t.otif_target, ROUND(a.actual_otif - t.otif_target, 2) AS otif_gap,
       CASE WHEN a.actual_otif >= t.otif_target THEN 'Meets' ELSE 'Misses' END AS otif_target_status
FROM actuals a
JOIN public.dim_customers c ON c.customer_id = a.customer_id
JOIN public.dim_targets_orders t ON t.customer_id = a.customer_id
ORDER BY otif_gap ASC;


-- ---------------------------------------------------------------------
-- SECTION 4 - PRODUCT AND SHORTAGE ANALYSIS (order-line grain)
-- ---------------------------------------------------------------------

-- 11 - Product shortage ranking: units ordered vs delivered vs short per
--      SKU, plus the shortage rate and line-level IF / OT / OTIF rates.
--      COALESCE protects against null delivery quantities.
SELECT p.product_name, p.category,
       COUNT(*) AS n_order_lines,
       SUM(l.order_qty) AS ordered_qty,
       SUM(COALESCE(l.delivery_qty,0)) AS delivered_qty,
       SUM(l.order_qty - COALESCE(l.delivery_qty,0)) AS shortage_qty,
       ROUND(100.0 * SUM(l.order_qty - COALESCE(l.delivery_qty,0)) / NULLIF(SUM(l.order_qty),0), 2) AS shortage_rate_pct,
       ROUND(100.0 * SUM(l.in_full) / COUNT(*), 2) AS line_in_full_pct,
       ROUND(100.0 * SUM(l.on_time) / COUNT(*), 2) AS line_on_time_pct,
       ROUND(100.0 * SUM(l.otif) / COUNT(*), 2) AS line_otif_pct
FROM public.fact_order_line l
JOIN public.dim_products p ON p.product_id = l.product_id
GROUP BY p.product_name, p.category
ORDER BY shortage_qty DESC;


-- 12 - Lateness severity: buckets every line by days between actual and
--      agreed delivery date. Separates "a day or two late" from true
--      disruption, and sizes each bucket as a share of all dated lines.
WITH l AS (
  SELECT (actual_delivery_date - agreed_delivery_date) AS days_late
  FROM public.fact_order_line
  WHERE agreed_delivery_date IS NOT NULL AND actual_delivery_date IS NOT NULL
)
SELECT CASE WHEN days_late <= 0 THEN '0 or early'
            WHEN days_late BETWEEN 1 AND 3 THEN '1-3 days late'
            WHEN days_late BETWEEN 4 AND 7 THEN '4-7 days late'
            WHEN days_late BETWEEN 8 AND 14 THEN '8-14 days late'
            ELSE '15+ days late' END AS delay_bucket,
       COUNT(*) AS n_lines,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_lines
FROM l
GROUP BY 1
ORDER BY MIN(days_late);


-- 13 - Shortage mechanics: classifies every line as zero-delivered,
--      part-shipped, complete or over-delivered, counts missing dates,
--      and measures the volume shortfall (units) rather than line counts.
SELECT
  COUNT(*) AS n_lines,
  COUNT(*) FILTER (WHERE delivery_qty = 0) AS lines_zero_delivered,
  COUNT(*) FILTER (WHERE delivery_qty > 0 AND delivery_qty < order_qty) AS lines_partial,
  COUNT(*) FILTER (WHERE delivery_qty >= order_qty) AS lines_complete,
  COUNT(*) FILTER (WHERE delivery_qty > order_qty) AS lines_over_delivered,
  COUNT(*) FILTER (WHERE actual_delivery_date IS NULL) AS lines_no_actual_date,
  COUNT(*) FILTER (WHERE agreed_delivery_date IS NULL) AS lines_no_agreed_date,
  ROUND(100.0 * SUM(order_qty - COALESCE(delivery_qty,0)) / SUM(order_qty), 2) AS volume_shortfall_pct,
  SUM(order_qty) AS total_ordered_units,
  SUM(COALESCE(delivery_qty,0)) AS total_delivered_units
FROM public.fact_order_line;


-- 14 - Category performance: the same shortage and service measures rolled
--      up to product category, to test whether any category behaves
--      differently from the portfolio.
SELECT p.category,
       COUNT(*) AS n_lines,
       SUM(l.order_qty) AS ordered_qty,
       SUM(l.order_qty - COALESCE(l.delivery_qty,0)) AS shortage_qty,
       ROUND(100.0 * SUM(l.order_qty - COALESCE(l.delivery_qty,0)) / NULLIF(SUM(l.order_qty),0), 2) AS shortage_rate_pct,
       ROUND(100.0 * SUM(l.in_full) / COUNT(*), 2) AS line_in_full_pct,
       ROUND(100.0 * SUM(l.on_time) / COUNT(*), 2) AS line_on_time_pct,
       ROUND(100.0 * SUM(l.otif) / COUNT(*), 2) AS line_otif_pct
FROM public.fact_order_line l
JOIN public.dim_products p ON p.product_id = l.product_id
GROUP BY p.category
ORDER BY shortage_qty DESC;


-- 15 - Shortage concentration: the 15 customer / product pairs carrying
--      the largest unit shortfalls. HAVING keeps only pairs with an
--      actual shortage so the ranking is not diluted by full deliveries.
SELECT c.customer_name, c.city, p.product_name,
       COUNT(*) AS n_lines,
       SUM(l.order_qty - COALESCE(l.delivery_qty,0)) AS shortage_qty,
       ROUND(100.0 * SUM(l.order_qty - COALESCE(l.delivery_qty,0)) / NULLIF(SUM(l.order_qty),0), 2) AS shortage_rate_pct,
       ROUND(100.0 * SUM(l.in_full) / COUNT(*), 2) AS line_in_full_pct
FROM public.fact_order_line l
JOIN public.dim_customers c ON c.customer_id = l.customer_id
JOIN public.dim_products p ON p.product_id = l.product_id
GROUP BY c.customer_name, c.city, p.product_name
HAVING SUM(l.order_qty - COALESCE(l.delivery_qty,0)) > 0
ORDER BY shortage_qty DESC
LIMIT 15;


-- ---------------------------------------------------------------------
-- SECTION 5 - OPERATIONAL MECHANICS AND SEGMENTATION
-- ---------------------------------------------------------------------

-- 16 - Daily service volatility: the ten worst order-placement dates by
--      OTIF, with order volume. Tests whether failures cluster into
--      specific event days or are spread across the calendar.
SELECT order_placement_date::date AS order_date,
       COUNT(*) AS orders,
       ROUND(100.0 * SUM(otif) / COUNT(*), 2) AS otif_pct,
       ROUND(100.0 * SUM(on_time) / COUNT(*), 2) AS ot_pct,
       ROUND(100.0 * SUM(in_full) / COUNT(*), 2) AS if_pct
FROM public.fact_aggregate
GROUP BY order_placement_date
ORDER BY otif_pct ASC
LIMIT 10;


-- 17 - Order size versus performance: buckets orders by their number of
--      order lines and measures OT / IF / OTIF in each bucket, exposing
--      how order structure trades on-time performance against fill rate.
WITH line_counts AS (
  SELECT order_id, COUNT(*) AS n_lines FROM public.fact_order_line GROUP BY order_id
)
SELECT CASE WHEN n_lines = 1 THEN '1 line'
            WHEN n_lines = 2 THEN '2 lines'
            WHEN n_lines BETWEEN 3 AND 4 THEN '3-4 lines'
            ELSE '5+ lines' END AS order_size,
       COUNT(*) AS n_orders,
       ROUND(100.0 * SUM(a.on_time) / COUNT(*), 2) AS ot_pct,
       ROUND(100.0 * SUM(a.in_full) / COUNT(*), 2) AS if_pct,
       ROUND(100.0 * SUM(a.otif) / COUNT(*), 2) AS otif_pct
FROM public.fact_aggregate a
JOIN line_counts lc ON lc.order_id = a.order_id
GROUP BY 1
ORDER BY MIN(n_lines);


-- 18 - Line vs order reconciliation: rebuilds order-level flags from the
--      line table (MIN = "all lines must pass") and compares them with
--      fact_aggregate. Zero mismatches proves the order table is a valid
--      roll-up of the line table.
WITH roll AS (
  SELECT order_id,
         MIN(on_time) AS order_on_time_from_lines,
         MIN(in_full) AS order_in_full_from_lines,
         MIN(otif) AS order_otif_from_lines
  FROM public.fact_order_line
  GROUP BY order_id
)
SELECT COUNT(*) AS orders_reconciled,
       COUNT(*) FILTER (WHERE a.on_time <> r.order_on_time_from_lines) AS ot_mismatch,
       COUNT(*) FILTER (WHERE a.in_full <> r.order_in_full_from_lines) AS if_mismatch,
       COUNT(*) FILTER (WHERE a.otif <> r.order_otif_from_lines) AS otif_mismatch,
       ROUND(100.0 * SUM(r.order_on_time_from_lines) / COUNT(*), 2) AS ot_pct_from_lines,
       ROUND(100.0 * SUM(r.order_in_full_from_lines) / COUNT(*), 2) AS if_pct_from_lines,
       ROUND(100.0 * SUM(r.order_otif_from_lines) / COUNT(*), 2) AS otif_pct_from_lines,
       ROUND(100.0 * SUM(a.otif) / COUNT(*), 2) AS otif_pct_from_aggregate
FROM public.fact_aggregate a
JOIN roll r ON r.order_id = a.order_id;


-- 19 - Weekday performance: OT / IF / OTIF by day of week of order
--      placement, to detect capacity or scheduling patterns.
SELECT TO_CHAR(order_placement_date, 'Dy') AS weekday,
       EXTRACT(ISODOW FROM order_placement_date) AS dow,
       COUNT(*) AS orders,
       ROUND(100.0 * SUM(on_time) / COUNT(*), 2) AS ot_pct,
       ROUND(100.0 * SUM(in_full) / COUNT(*), 2) AS if_pct,
       ROUND(100.0 * SUM(otif) / COUNT(*), 2) AS otif_pct
FROM public.fact_aggregate
GROUP BY 1, 2
ORDER BY 2;


-- 20 - Order-volume cohorts: splits customers into a high-frequency group
--      (450+ orders) and a standard group, comparing service rates and
--      the best / worst customer inside each cohort.
WITH cust AS (
  SELECT f.customer_id, COUNT(*) AS total_orders,
         SUM(f.on_time)::numeric AS ot, SUM(f.in_full)::numeric AS inf, SUM(f.otif)::numeric AS otif
  FROM public.fact_aggregate f GROUP BY f.customer_id
)
SELECT CASE WHEN total_orders >= 450 THEN 'High-frequency (>=450 orders)' ELSE 'Standard (<=379 orders)' END AS cohort,
       COUNT(*) AS n_customers,
       MIN(total_orders) AS min_orders, MAX(total_orders) AS max_orders,
       ROUND(AVG(total_orders),0) AS avg_orders,
       ROUND(100.0 * SUM(ot) / SUM(total_orders), 2) AS ot_pct,
       ROUND(100.0 * SUM(inf) / SUM(total_orders), 2) AS if_pct,
       ROUND(100.0 * SUM(otif) / SUM(total_orders), 2) AS otif_pct,
       ROUND(MIN(100.0 * otif / total_orders), 2) AS worst_customer_otif,
       ROUND(MAX(100.0 * otif / total_orders), 2) AS best_customer_otif
FROM cust
GROUP BY 1 ORDER BY 1;


-- 21 - Failure-mode cohorts: classifies each customer by which dimension
--      collapses - on-time only, in-full only, both, or neither - so the
--      two failure mechanisms can be quantified separately.
WITH cust AS (
  SELECT c.customer_name, c.city, COUNT(*) AS total_orders,
         ROUND(100.0 * SUM(f.on_time) / COUNT(*), 2) AS ot_pct,
         ROUND(100.0 * SUM(f.in_full) / COUNT(*), 2) AS if_pct,
         ROUND(100.0 * SUM(f.otif) / COUNT(*), 2) AS otif_pct
  FROM public.dim_customers c JOIN public.fact_aggregate f ON f.customer_id = c.customer_id
  GROUP BY c.customer_name, c.city
)
SELECT CASE WHEN ot_pct < 40 AND if_pct > 60 THEN 'A: On-time collapse (OT<40, IF>60)'
            WHEN if_pct < 30 AND ot_pct > 60 THEN 'B: In-full collapse (IF<30, OT>60)'
            WHEN ot_pct < 40 AND if_pct < 30 THEN 'C: Both collapse (OT<40, IF<30)'
            ELSE 'D: Moderate (neither collapse)' END AS failure_mode,
       COUNT(*) AS n_customers,
       SUM(total_orders) AS orders,
       ROUND(AVG(ot_pct),2) AS avg_ot_pct, ROUND(AVG(if_pct),2) AS avg_if_pct, ROUND(AVG(otif_pct),2) AS avg_otif_pct
FROM cust GROUP BY 1 ORDER BY 1;


-- 22 - Shortfall value estimate: values the undelivered units at product
--      list price, using price_inr for INR customers and price_usd for USD
--      customers. Gives a currency-aware view of exposure per market.
SELECT c.currency,
       SUM(l.order_qty - COALESCE(l.delivery_qty,0)) AS shortage_units,
       ROUND(SUM((l.order_qty - COALESCE(l.delivery_qty,0)) *
             CASE WHEN c.currency = 'INR' THEN p.price_inr ELSE p.price_usd END)::numeric, 0) AS shortfall_value_local,
       ROUND(SUM(l.order_qty * CASE WHEN c.currency = 'INR' THEN p.price_inr ELSE p.price_usd END)::numeric, 0) AS ordered_value_local,
       COUNT(DISTINCT l.order_id) AS orders_affected
FROM public.fact_order_line l
JOIN public.dim_customers c ON c.customer_id = l.customer_id
JOIN public.dim_products p ON p.product_id = l.product_id
GROUP BY c.currency ORDER BY c.currency;


-- 23 - Customer month stability: OTIF per customer for each month, used to
--      test whether poor performers dip in one month (event) or are
--      consistently poor (structural). FILTER scopes each month's flags.
SELECT c.customer_name || ' (' || c.city || ')' AS customer,
       ROUND(100.0 * SUM(f.otif) FILTER (WHERE f.order_placement_date < '2025-04-01') / NULLIF(COUNT(*) FILTER (WHERE f.order_placement_date < '2025-04-01'),0),1) AS mar_otif_pct,
       ROUND(100.0 * SUM(f.otif) FILTER (WHERE f.order_placement_date >= '2025-04-01' AND f.order_placement_date < '2025-05-01') / NULLIF(COUNT(*) FILTER (WHERE f.order_placement_date >= '2025-04-01' AND f.order_placement_date < '2025-05-01'),0),1) AS apr_otif_pct,
       ROUND(100.0 * SUM(f.otif) FILTER (WHERE f.order_placement_date >= '2025-05-01') / NULLIF(COUNT(*) FILTER (WHERE f.order_placement_date >= '2025-05-01'),0),1) AS may_otif_pct
FROM public.dim_customers c JOIN public.fact_aggregate f ON f.customer_id = c.customer_id
GROUP BY c.customer_name, c.city
ORDER BY apr_otif_pct;


-- 24 - Weighted target gap summary: how many of the 35 customers miss each
--      target, plus order-weighted targets (demand-weighted) and the
--      matching order-weighted actuals. This is the headline scorecard.
WITH a AS (
  SELECT f.customer_id, COUNT(*) AS n,
         ROUND(100.0*SUM(f.on_time)/COUNT(*),2) AS act_ot,
         ROUND(100.0*SUM(f.in_full)/COUNT(*),2) AS act_if,
         ROUND(100.0*SUM(f.otif)/COUNT(*),2) AS act_otif
  FROM public.fact_aggregate f GROUP BY f.customer_id
)
SELECT COUNT(*) AS customers,
       COUNT(*) FILTER (WHERE a.act_ot < t.ontime_target) AS miss_ot_target,
       COUNT(*) FILTER (WHERE a.act_if < t.infull_target) AS miss_if_target,
       COUNT(*) FILTER (WHERE a.act_otif < t.otif_target) AS miss_otif_target,
       ROUND(SUM(a.n*t.ontime_target)/SUM(a.n),2) AS wtd_ot_target,
       ROUND(SUM(a.n*t.infull_target)/SUM(a.n),2) AS wtd_if_target,
       ROUND(SUM(a.n*t.otif_target)/SUM(a.n),2) AS wtd_otif_target,
       ROUND(100.0*SUM(a.n*a.act_ot/100)/SUM(a.n),2) AS act_ot,
       ROUND(100.0*SUM(a.n*a.act_if/100)/SUM(a.n),2) AS act_if,
       ROUND(100.0*SUM(a.n*a.act_otif/100)/SUM(a.n),2) AS act_otif
FROM a JOIN public.dim_targets_orders t ON t.customer_id = a.customer_id;


-- 25 - Cohort failure contribution: how much of the total OTIF miss and
--      total lateness each order-volume cohort is responsible for,
--      expressed as a share of all missed and all late orders.
WITH cust AS (
  SELECT f.customer_id, COUNT(*) AS n, SUM(f.otif) AS otif, SUM(f.on_time) AS ot
  FROM public.fact_aggregate f GROUP BY f.customer_id
)
SELECT CASE WHEN n >= 450 THEN 'High-frequency (>=450)' ELSE 'Standard (<=379)' END AS cohort,
       COUNT(*) AS n_customers, SUM(n) AS orders,
       ROUND(100.0*SUM(n)/SUM(SUM(n)) OVER (),2) AS pct_of_orders,
       SUM(n) - SUM(otif) AS missed_otif_orders,
       ROUND(100.0*(SUM(n)-SUM(otif))/SUM(SUM(n)-SUM(otif)) OVER (),2) AS pct_of_all_missed,
       SUM(n) - SUM(ot) AS late_orders,
       ROUND(100.0*(SUM(n)-SUM(ot))/SUM(SUM(n)-SUM(ot)) OVER (),2) AS pct_of_all_late
FROM cust GROUP BY 1 ORDER BY 1;