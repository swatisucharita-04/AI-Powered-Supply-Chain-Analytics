-- 1. Customer dimension table
CREATE TABLE public.dim_customers (
    customer_id INTEGER PRIMARY KEY,
    customer_name TEXT NOT NULL,
    city TEXT,
    currency VARCHAR(3)
);

-- 2. Product dimension table
CREATE TABLE public.dim_products (
    product_id INTEGER PRIMARY KEY,
    product_name TEXT NOT NULL,
    category TEXT,
    price_inr NUMERIC(12,2),
    price_usd NUMERIC(12,2)
);

-- 3. Customer performance targets
CREATE TABLE public.dim_targets_orders (
    customer_id INTEGER PRIMARY KEY
        REFERENCES public.dim_customers(customer_id),
    ontime_target NUMERIC(5,2),
    infull_target NUMERIC(5,2),
    otif_target NUMERIC(5,2)
);

-- 4. Order-level fact table
CREATE TABLE public.fact_aggregate (
    order_id TEXT PRIMARY KEY,
    customer_id INTEGER NOT NULL
        REFERENCES public.dim_customers(customer_id),
    order_placement_date DATE NOT NULL,
    on_time INTEGER CHECK (on_time IN (0,1)),
    in_full INTEGER CHECK (in_full IN (0,1)),
    otif INTEGER CHECK (otif IN (0,1))
);

-- 5. Order-line-level fact table
CREATE TABLE public.fact_order_line (
    order_id TEXT NOT NULL,
    order_placement_date DATE NOT NULL,
    customer_id INTEGER NOT NULL
        REFERENCES public.dim_customers(customer_id),
    product_id INTEGER NOT NULL
        REFERENCES public.dim_products(product_id),
    order_qty INTEGER CHECK (order_qty >= 0),
    agreed_delivery_date DATE,
    actual_delivery_date DATE,
    delivery_qty INTEGER CHECK (delivery_qty >= 0),
    in_full INTEGER CHECK (in_full IN (0,1)),
    on_time INTEGER CHECK (on_time IN (0,1)),
    otif INTEGER CHECK (otif IN (0,1)),
    PRIMARY KEY (order_id, product_id)
);

-- Enable row-level security
ALTER TABLE public.dim_customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.dim_products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.dim_targets_orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fact_aggregate ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fact_order_line ENABLE ROW LEVEL SECURITY;