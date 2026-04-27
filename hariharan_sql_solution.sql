-- ============================================================
-- Author      : Hariharan S
-- College     : Vellore Institute of Technology, Chennai
-- Program     : Cognizant Ace Team – SQL Solution
-- Description : SQL scripts covering Customer Churn Analysis
--               and Retail Sales Forecasting projects
-- ============================================================


-- ============================================================
-- SECTION 1: SCHEMA CREATION
-- ============================================================

CREATE TABLE customers (
    customer_id     INT PRIMARY KEY,
    name            VARCHAR(100),
    age             INT,
    gender          VARCHAR(10),
    tenure_months   INT,
    contract_type   VARCHAR(20),   -- 'Monthly', 'Yearly'
    monthly_charges DECIMAL(10,2),
    total_charges   DECIMAL(10,2),
    support_calls   INT,
    churned         BOOLEAN        -- TRUE = churned, FALSE = retained
);

CREATE TABLE sales (
    sale_id     INT PRIMARY KEY,
    sale_date   DATE,
    region      VARCHAR(50),
    product     VARCHAR(100),
    category    VARCHAR(50),
    quantity    INT,
    unit_price  DECIMAL(10,2),
    revenue     DECIMAL(10,2)
);


-- ============================================================
-- SECTION 2: CUSTOMER CHURN ANALYSIS
-- ============================================================

-- 2.1 Overall Churn Rate
SELECT
    COUNT(*)                                              AS total_customers,
    SUM(CASE WHEN churned = TRUE THEN 1 ELSE 0 END)      AS churned_customers,
    ROUND(
        SUM(CASE WHEN churned = TRUE THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2
    )                                                     AS churn_rate_pct
FROM customers;


-- 2.2 Churn Rate by Contract Type
SELECT
    contract_type,
    COUNT(*)                                              AS total,
    SUM(CASE WHEN churned = TRUE THEN 1 ELSE 0 END)      AS churned,
    ROUND(
        SUM(CASE WHEN churned = TRUE THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2
    )                                                     AS churn_rate_pct
FROM customers
GROUP BY contract_type
ORDER BY churn_rate_pct DESC;


-- 2.3 Average Monthly Charges: Churned vs Retained
SELECT
    churned,
    ROUND(AVG(monthly_charges), 2)   AS avg_monthly_charges,
    ROUND(AVG(tenure_months), 1)     AS avg_tenure_months,
    ROUND(AVG(support_calls), 1)     AS avg_support_calls
FROM customers
GROUP BY churned;


-- 2.4 High-Risk Customers (likely to churn)
--     Criteria: Monthly contract + high charges + low tenure + multiple support calls
SELECT
    customer_id,
    name,
    tenure_months,
    monthly_charges,
    support_calls,
    contract_type
FROM customers
WHERE churned = FALSE
  AND contract_type = 'Monthly'
  AND monthly_charges > (SELECT AVG(monthly_charges) FROM customers)
  AND tenure_months < 12
  AND support_calls >= 3
ORDER BY monthly_charges DESC;


-- 2.5 Churn by Age Group
SELECT
    CASE
        WHEN age < 25 THEN 'Under 25'
        WHEN age BETWEEN 25 AND 40 THEN '25 – 40'
        WHEN age BETWEEN 41 AND 60 THEN '41 – 60'
        ELSE 'Above 60'
    END                                                   AS age_group,
    COUNT(*)                                              AS total,
    SUM(CASE WHEN churned = TRUE THEN 1 ELSE 0 END)      AS churned,
    ROUND(
        SUM(CASE WHEN churned = TRUE THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2
    )                                                     AS churn_rate_pct
FROM customers
GROUP BY age_group
ORDER BY churn_rate_pct DESC;


-- 2.6 Revenue Lost Due to Churn
SELECT
    ROUND(SUM(monthly_charges), 2)   AS monthly_revenue_lost,
    ROUND(SUM(total_charges), 2)     AS total_revenue_lost
FROM customers
WHERE churned = TRUE;


-- 2.7 Top 10 Customers by Revenue at Risk (not yet churned but high-risk)
SELECT
    customer_id,
    name,
    monthly_charges,
    tenure_months,
    support_calls
FROM customers
WHERE churned = FALSE
  AND support_calls >= 3
ORDER BY monthly_charges DESC
LIMIT 10;


-- ============================================================
-- SECTION 3: RETAIL SALES FORECASTING
-- ============================================================

-- 3.1 Total Revenue by Region
SELECT
    region,
    SUM(revenue)                     AS total_revenue,
    SUM(quantity)                    AS total_units_sold,
    ROUND(AVG(unit_price), 2)        AS avg_unit_price
FROM sales
GROUP BY region
ORDER BY total_revenue DESC;


-- 3.2 Monthly Revenue Trend (for forecasting baseline)
SELECT
    DATE_FORMAT(sale_date, '%Y-%m')  AS month,
    SUM(revenue)                     AS monthly_revenue,
    SUM(quantity)                    AS units_sold
FROM sales
GROUP BY month
ORDER BY month;


-- 3.3 Top 5 Best-Selling Products by Revenue
SELECT
    product,
    category,
    SUM(quantity)                    AS total_units,
    ROUND(SUM(revenue), 2)           AS total_revenue
FROM sales
GROUP BY product, category
ORDER BY total_revenue DESC
LIMIT 5;


-- 3.4 Moving Average (3-Month) for Revenue Smoothing
SELECT
    month,
    monthly_revenue,
    ROUND(
        AVG(monthly_revenue) OVER (
            ORDER BY month
            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
        ), 2
    ) AS moving_avg_3m
FROM (
    SELECT
        DATE_FORMAT(sale_date, '%Y-%m') AS month,
        SUM(revenue)                    AS monthly_revenue
    FROM sales
    GROUP BY month
) AS monthly_data
ORDER BY month;


-- 3.5 Revenue by Category per Region (Pivot-style)
SELECT
    region,
    SUM(CASE WHEN category = 'Electronics' THEN revenue ELSE 0 END)  AS electronics_revenue,
    SUM(CASE WHEN category = 'Clothing'    THEN revenue ELSE 0 END)  AS clothing_revenue,
    SUM(CASE WHEN category = 'Grocery'     THEN revenue ELSE 0 END)  AS grocery_revenue,
    SUM(CASE WHEN category = 'Furniture'   THEN revenue ELSE 0 END)  AS furniture_revenue,
    SUM(revenue)                                                      AS total_revenue
FROM sales
GROUP BY region
ORDER BY total_revenue DESC;


-- 3.6 Month-over-Month Revenue Growth
SELECT
    month,
    monthly_revenue,
    LAG(monthly_revenue) OVER (ORDER BY month)     AS prev_month_revenue,
    ROUND(
        (monthly_revenue - LAG(monthly_revenue) OVER (ORDER BY month))
        * 100.0
        / LAG(monthly_revenue) OVER (ORDER BY month),
        2
    )                                              AS mom_growth_pct
FROM (
    SELECT
        DATE_FORMAT(sale_date, '%Y-%m') AS month,
        SUM(revenue)                    AS monthly_revenue
    FROM sales
    GROUP BY month
) AS monthly_data
ORDER BY month;


-- 3.7 Inventory KPI: Low Stock Warning (units sold > threshold)
SELECT
    product,
    region,
    SUM(quantity) AS total_sold
FROM sales
WHERE sale_date >= DATE_SUB(CURDATE(), INTERVAL 30 DAY)
GROUP BY product, region
HAVING total_sold > 100
ORDER BY total_sold DESC;


-- ============================================================
-- SECTION 4: WINDOW FUNCTIONS & ADVANCED QUERIES
-- ============================================================

-- 4.1 Rank Regions by Revenue using RANK()
SELECT
    region,
    SUM(revenue)                                              AS total_revenue,
    RANK() OVER (ORDER BY SUM(revenue) DESC)                 AS revenue_rank
FROM sales
GROUP BY region;


-- 4.2 Cumulative Revenue Over Time
SELECT
    DATE_FORMAT(sale_date, '%Y-%m')                          AS month,
    SUM(revenue)                                             AS monthly_revenue,
    SUM(SUM(revenue)) OVER (ORDER BY DATE_FORMAT(sale_date, '%Y-%m')) AS cumulative_revenue
FROM sales
GROUP BY month
ORDER BY month;


-- 4.3 Customer Lifetime Value (CLV) Estimate
SELECT
    customer_id,
    name,
    tenure_months,
    monthly_charges,
    ROUND(monthly_charges * tenure_months, 2)                AS estimated_clv
FROM customers
WHERE churned = FALSE
ORDER BY estimated_clv DESC
LIMIT 10;

-- ============================================================
-- END OF SCRIPT
-- ============================================================
