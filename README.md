# AI-Powered Supply Chain Analytics

An end-to-end supply chain analytics project that automates data ingestion, transformation, database storage, KPI analysis and executive reporting using AI-assisted tools.

## Business Objective

Monitor supply chain delivery performance, identify operational inefficiencies, evaluate customer service levels and generate actionable business recommendations.

## Technology Stack

- **Gmail:** Incoming CSV data source
- **n8n:** Workflow automation and ETL
- **Supabase PostgreSQL:** Relational database
- **SQL:** Data validation, transformation and analysis
- **Quadratic AI:** AI-assisted analytics and visualization
- **GitHub:** Version control and documentation

## System Architecture

Gmail → n8n → CSV Extraction → Data Cleaning → Validation → PostgreSQL → SQL Analysis → Quadratic AI → Executive Dashboard

## Key Features

- Email-based CSV ingestion
- Automated data cleaning and validation
- Dataset identification and routing
- Duplicate prevention through database upserts
- Invalid record handling
- Relational database management
- AI-assisted business analysis
- Executive dashboard and KPI monitoring

## Dataset Overview

| Metric | Count |
|---|---:|
| Orders | 13,652 |
| Order lines | 24,530 |
| Customers | 35 |
| Products | 18 |
| Database tables | 5 |
| Total database records | 38,270 |
| Analytical SQL queries | 25 |

## Key Performance Indicators

| KPI | Actual | Target |
|---|---:|---:|
| On-Time Delivery | 59.22% | 85.26% |
| In-Full Delivery | 52.62% | 76.32% |
| On-Time In-Full (OTIF) | 28.74% | 65.13% |

## Database Schema

- `dim_customers`
- `dim_products`
- `dim_targets_orders`
- `fact_aggregate`
- `fact_order_line`

## Key Business Findings

- Overall OTIF performance is significantly below target.
- All 35 customers miss their delivery performance targets.
- Monthly OTIF remains approximately 28.7%.
- India and USA show similar delivery performance using currency as a geographic proxy.
- Product-level OTIF ranges from approximately 45% to 50%.
- The observed performance patterns suggest broader operational issues requiring further investigation.

## Business Recommendations

- Implement daily delivery exception reporting.
- Prioritize underperforming high-volume customer accounts.
- Improve order fulfillment and inventory allocation.
- Establish measurable customer recovery milestones.
- Expand the data model to support root-cause analysis.

## Dashboard Visualizations

The executive dashboard includes:

- Delivery performance trends
- Actual versus target comparison
- Country-level performance
- Customer performance
- Product-level analysis
- Business insights and recommended actions

## Analytical Limitations

- May 2025 contains partial-month data.
- Currency is used as a proxy for country.
- Estimated improvement scenarios are not confirmed business outcomes.
- Operational root causes require additional data and investigation.

## Project Status

Core ETL pipeline, database, analytical queries and executive dashboard implemented. Published workflow automatic execution verification is pending.

## Author

**Swati**
