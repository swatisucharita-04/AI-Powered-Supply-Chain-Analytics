# AI-Powered Supply Chain Analytics

An end-to-end supply chain analytics project integrating automated ETL, PostgreSQL, SQL analytics and AI-assisted business intelligence.

## Business Objective

Monitor delivery performance, identify operational inefficiencies and generate actionable business recommendations.

## Technology Stack

- Gmail — Data ingestion
- n8n — ETL and workflow automation
- Supabase PostgreSQL — Database management
- SQL — Data validation and analysis
- Quadratic AI — Analytics and visualization
- GitHub — Version control

## System Architecture

Gmail → n8n → Data Cleaning → Validation → PostgreSQL → SQL Analysis → Quadratic AI → Executive Dashboard

![Workflow Architecture](screenshots/n8n_workflow.png)

## Project Scale

| Metric | Value |
|---|---:|
| Total database records | 38,270 |
| Orders | 13,652 |
| Order lines | 24,530 |
| Customers | 35 |
| Products | 18 |
| Database tables | 5 |
| Analytical SQL queries | 25 |

## Key Performance Indicators

| KPI | Actual | Target |
|---|---:|---:|
| On-Time Delivery | 59.22% | 85.26% |
| In-Full Delivery | 52.62% | 76.32% |
| OTIF | 28.74% | 65.13% |

## Executive Dashboard

![Delivery Performance](screenshots/delivery_performance.png)

![Customer Performance](screenshots/customer_performance.png)

![Product Performance](screenshots/product_performance.png)

## Key Business Insights

- Overall OTIF is 36.39 percentage points below target.
- All 35 customers miss their delivery performance targets.
- Monthly OTIF remains approximately 28.7%.
- India and USA demonstrate similar delivery performance using currency as a geographic proxy.
- Product-level OTIF ranges between approximately 45% and 50%.

## Business Recommendations

![Recommended Actions](screenshots/recommended_actions.png)

## Repository Structure

- `n8n/` — Workflow automation
- `sql/` — Database schema, validation and analytical queries
- `dashboard/` — Dashboard documentation
- `screenshots/` — Project visualizations
- `data/` — Local datasets, excluded pending sharing permission

## Documentation

- [Executive Dashboard](dashboard/dashboard_overview.md)
- [Database Schema](sql/schema.sql)
- [Data Validation](sql/data_validation.sql)
- [Analysis Queries](sql/analysis_queries.sql)

## Limitations

- May 2025 contains partial-month data.
- Currency is used as a country proxy.
- Modelled improvements are scenarios, not observed outcomes.
- Operational root causes require further investigation.

## Project Status

Core ETL, database, analytics and dashboard implemented. Automatic production-trigger verification is pending.

## Author

**Swatisucharita Apatta**
