# E-commerce dbt Warehouse

I built this to show how I take raw exports from two systems (an online store and a payment provider) and turn them into a tested, documented star schema that analysts can query without knowing how messy the source is. The store wants to answer simple questions: how much did we sell each month, which categories make money, which customers come back, and does the money we received match what we billed. The answers are only useful if the numbers reconcile, so most of the work here is in the tests and the mapping docs, not the final queries.

The data is synthetic. It comes from a deterministic generator (`scripts/generate_data.py`, seed 42), so everyone who runs the project gets the same rows and the same numbers. It is a personal portfolio project and is not based on any company's data.

## Architecture

```mermaid
flowchart LR
    subgraph sources[Raw sources]
        A[raw_customers.csv]
        B[raw_products.csv]
        C[raw_orders.csv]
        D[raw_order_items.csv]
        E[raw_payments.csv]
        S[(seed: country_codes)]
    end

    subgraph staging[staging: views]
        SA[stg_shop__customers]
        SB[stg_shop__products]
        SC[stg_shop__orders]
        SD[stg_shop__order_items]
        SE[stg_payments__payments]
    end

    subgraph intermediate[intermediate: views]
        I1[int_order_items_enriched]
        I2[int_order_payments]
        I3[int_orders_enriched]
        I4[int_customer_order_history]
    end

    subgraph core[marts/core: tables]
        F1[fct_orders]
        F2[fct_order_items]
        D1[dim_customers]
        D2[dim_products]
        D3[dim_date]
    end

    subgraph reporting[marts/reporting: tables]
        R1[rpt_monthly_revenue]
        R2[rpt_customer_cohorts]
    end

    A --> SA
    B --> SB
    C --> SC
    D --> SD
    E --> SE
    SD --> I1
    SB --> I1
    SE --> I2
    SC --> I3
    I1 --> I3
    I2 --> I3
    I3 --> I4
    I3 --> F1
    I1 --> F2
    I3 --> F2
    SA --> D1
    S --> D1
    I4 --> D1
    SB --> D2
    F1 --> R1
    D3 --> R1
    F1 --> R2
    D3 --> R2
    R1 --> M[metrics/*.sql<br/>reports/metrics_summary.md]
    R2 --> M
```

## Star schema

```mermaid
erDiagram
    dim_customers ||--o{ fct_orders : "customer_key"
    dim_date ||--o{ fct_orders : "order_date_key = date_key"
    fct_orders ||--|{ fct_order_items : "order_key"
    dim_products ||--o{ fct_order_items : "product_key"
    dim_customers ||--o{ fct_order_items : "customer_key"
    dim_date ||--o{ fct_order_items : "order_date_key = date_key"

    fct_orders {
        varchar order_key PK
        int order_id
        varchar customer_key FK
        int order_date_key FK
        varchar order_status
        boolean is_revenue_order
        int customer_order_number
        decimal order_total
        decimal margin_amount
        decimal amount_paid
        decimal amount_refunded
    }
    fct_order_items {
        varchar order_item_key PK
        varchar order_key FK
        varchar product_key FK
        varchar customer_key FK
        int order_date_key FK
        int quantity
        decimal net_amount
        decimal margin_amount
    }
    dim_customers {
        varchar customer_key PK
        int customer_id
        varchar country_name
        varchar region
        varchar acquisition_channel
        date signup_date
        decimal lifetime_revenue
        varchar customer_segment
    }
    dim_products {
        varchar product_key PK
        int product_id
        varchar sku
        varchar category
        decimal unit_price
        decimal unit_cost
    }
    dim_date {
        int date_key PK
        date date_day
        int year
        int quarter
        date month_start
        boolean is_weekend
    }
```

## How to run

You need Python 3.11 or newer. Nothing else: the warehouse is a local DuckDB file.

```bash
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
make all        # generate data, dbt build (models + tests), write the metrics report
make docs       # optional: dbt docs site on http://localhost:8080
```

Without `make`, the same steps are:

```bash
python scripts/generate_data.py --out data/raw --seed 42
dbt build --profiles-dir .
python scripts/metrics_summary.py --db warehouse.duckdb
```

## What each layer does

**Sources.** Two source definitions, `shop` and `payments`, because in real life they would be two different systems with two different owners. dbt-duckdb reads the CSV files in place through `external_location`, so there is no separate load step. `raw_orders` has a freshness rule on `_loaded_at`.

**Staging** (`models/staging`, views). One model per source table. Only renaming, casting and cleaning: trim and lowercase emails and statuses, turn empty categories into `Uncategorized`, convert payment cents to EUR, and remove the duplicated order exports by keeping the latest `_loaded_at`. No joins.

**Intermediate** (`models/intermediate`, views). The joins and roll ups that more than one mart needs: order lines with product cost, payments rolled up per order (split payments, refunds, main payment method), orders with their totals and `customer_order_number`, and order history per customer.

**Core marts** (`models/marts/core`, tables). A Kimball style star schema. Two facts at clearly stated grains (`fct_orders` one row per order, `fct_order_items` one row per order line) and three conformed dimensions (`dim_customers`, `dim_products`, `dim_date`). Facts carry surrogate keys built with a small `surrogate_key` macro.

**Reporting marts** (`models/marts/reporting`, tables). Two aggregated tables built only from the star schema: monthly revenue and a cohort retention table.

**Metrics** (`metrics/*.sql` and `scripts/metrics_summary.py`). Plain SQL on top of the marts, the queries I would put behind a dashboard. The script runs them and writes `reports/metrics_summary.md`.

## Tests and documentation

Every model and every column has a description in a `_*__models.yml` file, so `dbt docs generate` gives a full catalog with lineage.

| Kind | Count | Examples |
| --- | --- | --- |
| Generic tests (built in) | 94 | unique, not_null (also on the raw sources), relationships on every fact foreign key, accepted_values on statuses, payment methods, segments |
| Custom generic tests | 12 | `non_negative` on amounts, `row_count_matches` that checks the deduplicated orders against `count(distinct order_id)` in the raw source |
| Singular tests | 4 | payments reconcile to order totals, order lines sum to order headers, reporting revenue equals fact revenue, no order before signup |
| Unit test | 1 | `int_order_payments` logic for split and refunded payments, with mocked input rows |
| Source freshness | 1 | `raw_orders._loaded_at`, warn after 2 days |

The reconciliation test earned its place while I was building this. The first run failed on one order where the store total and the payment total were 1 cent apart. The generator was summing floats in Python while the warehouse rounds decimals, so I changed the generator to round money the same way. That is exactly the kind of mismatch the test is there to catch.

Other docs:

* `docs/source_to_target_mapping.md`: every core column mapped to its source column and rule.
* `docs/source_profile.md`: profile of the raw files (nulls, distinct counts, min and max, key uniqueness), made with `scripts/profile_sources.py`. I looked at this before writing staging models. It is what showed the 181 duplicated order rows.

## Build output

Output of `dbt build --profiles-dir .` on my machine (dbt-core 1.12.7, dbt-duckdb 1.11.1):

```
Finished running 1 exposure, 1 seed, 7 table models, 110 data tests, 1 unit test, 9 view models in 0 hours 0 minutes and 6.59 seconds (6.59s).
Done. PASS=128 WARN=0 ERROR=0 SKIP=0 NO-OP=1 REUSED=0 TOTAL=129
```

(The one NO-OP is the exposure, which dbt lists but does not run.)

`dbt source freshness` returns WARN for `raw_orders`. That is expected: the synthetic data ends on 2026-06-30, so it is older than the 2 day threshold.

Row counts after the build:

| Model | Rows |
| --- | --- |
| raw_orders (source) | 9,057 |
| stg_shop__orders (after dedup) | 8,876 |
| fct_orders | 8,876 |
| fct_order_items | 17,853 |
| dim_customers | 3,000 |
| dim_products | 150 |
| dim_date | 730 |
| rpt_monthly_revenue | 18 |
| rpt_customer_cohorts | 171 |

## Key results

From `reports/metrics_summary.md` (synthetic data, January 2025 to June 2026):

* 7,707 completed or shipped orders from 2,575 customers, 1.80M EUR revenue, average order value 233 EUR, gross margin rate 41.4%.
* Revenue is concentrated: the 788 "loyal" customers (4 or more orders) bring 63% of revenue, while 961 one time buyers bring 11.5%.
* Customers who came through email have the highest average revenue (695 EUR) and repeat rate (63.5%). Social is the weakest (529 EUR, 46.2%).
* For 2025 cohorts, about 14% to 15% of customers order again in any given later month, and that share stays flat over the first six months.
* Electronics is almost half of net sales. The `Uncategorized` products have the lowest margin rate (29%), which is a data quality issue worth fixing at the source, since those products can not be managed by category.

## Design decisions

* **DuckDB for local runs.** Anyone can clone and run the whole thing in under a minute with no credentials. The SQL is close to what I would write on BigQuery (see below).
* **Two fact tables instead of one.** Order level questions (AOV, payment method, first order) and line level questions (category, product margin) have different grains. Mixing them in one table leads to double counting shipping or order counts.
* **`is_revenue_order` flag instead of filtering cancelled orders out.** The fact keeps all orders so cancellation and return rates can still be measured. Revenue queries filter on the flag.
* **SCD type 1 dimensions.** The source has no history of price or customer changes, so I overwrite. If the store started sending changes, `dim_products` would be the first candidate for a dbt snapshot (type 2), because margin on old orders currently uses today's cost. I wrote this limitation into the column docs.
* **Surrogate keys.** md5 of the natural key. It keeps the facts independent of source ids if a second store system is added later.
* **No packages.** I wrote the two small helpers I needed (`surrogate_key`, `row_count_matches`) instead of pulling dbt_utils, so the project runs offline. On a team project I would use dbt_utils and dbt_expectations.
* **Custom schema names.** `generate_schema_name` is overridden so tables land in `staging`, `core`, `reporting` instead of `main_staging`.

## Running on BigQuery

`profiles.yml` has a commented BigQuery target. To switch:

1. Load the CSV files into a BigQuery dataset (for example with `bq load`) and remove the `external_location` meta from the two source files.
2. Change these DuckDB functions: `range()` in `dim_date` to `GENERATE_DATE_ARRAY`, `strftime` to `FORMAT_DATE`, `datediff('month', ...)` to `DATE_DIFF(..., MONTH)`, `count(*) filter (where ...)` to `COUNTIF(...)`, `bool_or` to `LOGICAL_OR`, and `md5(...)` to `TO_HEX(MD5(...))`.
3. Partition `fct_orders` and `fct_order_items` by order date and cluster by `customer_key`.

`qualify`, window functions and the rest of the SQL work on BigQuery as written.

## Project layout

```
models/
  staging/shop, staging/payments    sources, staging models, docs
  intermediate/                     joins and roll ups
  marts/core/                       facts and dimensions
  marts/reporting/                  monthly revenue, cohorts, exposure
macros/                             surrogate_key, cents_to_amount, schema naming
tests/                              singular tests
tests/generic/                      custom generic tests
seeds/                              country_codes lookup
metrics/                            SQL behind the metrics report
scripts/                            data generator, profiler, metrics report
docs/                               source to target mapping, source profile
reports/                            generated metrics summary
```

## License

MIT, see `LICENSE`.
