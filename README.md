# Mini Data Platform

An end-to-end data engineering portfolio project for e-commerce analytics. It ingests product, user and cart data from the Fake Store API, normalizes it with Python, and provides three paths for analytics: SQLite with FastAPI and Redis, BigQuery with dbt, and local PySpark jobs with Parquet output.

The project demonstrates batch processing, data quality, dimensional modelling, orchestration, infrastructure as code, cloud IAM and automated CI/CD. It is designed for local development and the BigQuery Sandbox rather than a production cloud deployment.

[![Python CI](https://github.com/marysedighi/mini-data-platform/actions/workflows/python-ci.yml/badge.svg)](https://github.com/marysedighi/mini-data-platform/actions/workflows/python-ci.yml)

## Architecture

```mermaid
flowchart TD
    API[Fake Store API] --> ETL[Python ETL: extract, clean, normalize]
    FALLBACK[Local product JSON fallback] --> ETL
    subgraph LOCAL[Local processing and serving]
        ETL --> JSON[Cleaned JSON files]
        ETL --> SQL[(SQLite)]
        SQL --> DQ[Data quality checks]
        SQL --> REST[FastAPI analytics endpoints]
        REST <--> CACHE[(Redis cache)]
        JSON --> SPARK[Local PySpark jobs]
        SPARK --> PARQUET[(Parquet analytics outputs)]
    end
    JSON --> LOAD[BigQuery staging load]
    DQ -. Airflow quality gate .-> LOAD
    subgraph GCP[Google Cloud / BigQuery Sandbox]
        LOAD --> STG[Staging tables]
        STG -->|MERGE - billing required| RAW[(BigQuery raw tables)]
        RAW --> DBT[dbt staging views]
        DBT --> MARTS[Reporting marts and dimensional models]
    end
    AIRFLOW[Airflow DAG] -. orchestrates .-> ETL
    AIRFLOW -. orchestrates .-> DQ
    AIRFLOW -. orchestrates .-> LOAD
    AIRFLOW --- PG[(PostgreSQL metadata)]
    IAM[Airflow service account impersonation] -. authenticates .-> LOAD
    TF[Terraform: dataset, tables and IAM] -. manages .-> RAW
    TF -. manages .-> IAM
```

The Airflow DAG orchestrates the Python ETL, SQLite-based data quality checks and BigQuery load. The dbt and PySpark workflows are run separately. The API reads SQLite, not BigQuery or Parquet.

## Key features

| Area | Implementation |
| --- | --- |
| Ingestion and ETL | REST API ingestion with request timeouts, JSON normalization, product fallback and flattened cart items |
| Local storage | SQLite tables with primary keys and upsert-style `INSERT OR REPLACE` writes |
| Data quality | Null checks, duplicate checks, order reference validation and row-count reporting |
| Serving | FastAPI analytics endpoints, Redis response caching (60-second TTL for the summary endpoint) |
| Orchestration | Daily Airflow DAG, task dependencies, retries and success/failure logging |
| Data warehouse | BigQuery staging loads and key-based `MERGE` implementation |
| Transformations | dbt staging views, reporting marts, fact and dimension models, schema tests |
| Batch analytics | Local PySpark DataFrames, explicit schemas, validation, joins, aggregations and Parquet output |
| Infrastructure | Terraform-managed BigQuery dataset, raw tables, service account and IAM bindings |
| Authentication | Local Application Default Credentials (ADC) and keyless service account impersonation |
| CI/CD | Python tests, Docker builds, Terraform validation and commit-versioned image publishing to GHCR |

## Repository structure

```text
mini-data-platform/
├── .github/workflows/python-ci.yml   # CI/CD pipeline
├── airflow/
│   ├── Dockerfile                  # Airflow + BigQuery client
│   └── dags/                       # ETL orchestration
├── bigquery/schemas/                # Initial SQL schema scripts
├── data/                            # Sample and generated local data
├── dbt/
│   ├── dbt_project.yml
│   └── models/
│       ├── staging/                # Source definitions and staging views
│       └── marts/                  # Facts, dimensions and reporting models
├── spark/
│   ├── jobs/                       # Product and order analytics
│   └── schemas/                    # Explicit Spark schemas
├── src/                             # ETL, database, API, cache and BigQuery code
├── terraform/                       # GCP infrastructure, IAM and provider lock file
├── tests/                           # Python and Spark tests
├── Dockerfile                       # API image
├── compose.yaml                     # Local container services
├── requirements.txt
└── README.md
```

## Local setup

Prerequisites: Python 3.12, Docker with Compose, and a Java runtime compatible with the installed PySpark version (Java 21 is the development environment used for this project). Google Cloud CLI and Terraform are needed only for cloud-related steps.

From the repository root:

```bash
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
```

Run the Python pipeline and SQL analytics:

```bash
python -m src.main
```

Run the test suite:

```bash
python -m pytest
```

The current SQLite tests use the project database and some tests delete and recreate its contents. Run tests against a disposable checkout or back up any data you want to keep. This is a local development limitation, not a production testing pattern.

### Docker Compose

```bash
docker compose up -d --build
docker compose exec api python -m src.main
docker compose ps
```

| Service | Purpose | Host port |
| --- | --- | --- |
| `api` | FastAPI / Uvicorn | 8000 |
| `redis` | Analytics cache | Internal only |
| `airflow-db` | Airflow PostgreSQL metadata | Internal only |
| `airflow-init` | Metadata migrations | None |
| `airflow` | Local Airflow standalone | 8081 |

- API documentation: <http://localhost:8000/docs>
- Airflow UI: <http://localhost:8081>

Find the local Airflow login password in its logs:

```bash
docker compose logs airflow | grep -i password
```

Stop the services:

```bash
docker compose down
```

Compose mounts local source and data files. Airflow additionally mounts its DAG directory and local Google Cloud credentials. The images are intended for this development arrangement, not as self-contained production deployments.

## Python ETL and API serving

The product, user and cart endpoints of the Fake Store API provide the source data. The Python pipelines normalize records, write cleaned JSON files and populate SQLite. Orders are represented at order-item grain, with `(order_id, product_id)` as the composite key.

The product endpoint has a local JSON fallback. The current user and cart fetchers log request failures and return an empty list; this behavior requires further hardening for production reliability.

Airflow evaluates data quality after writing SQLite and before loading BigQuery. Nulls, duplicate product/user IDs and invalid order references can fail the DAG. Row counts are logged. The standalone `src.main` script reports quality results but does not enforce the same failure gate.

### API endpoints

| Method | Path | Purpose |
| --- | --- | --- |
| GET | `/health` | API status and Redis connectivity |
| GET | `/analytics/summary` | Product count and revenue per category, with caching |
| GET | `/analytics/top-users` | Top users by order count |
| GET | `/top_rated_products` | Highest-rated products |
| GET | `/products/{product_id}` | Product lookup |

## Airflow orchestration and monitoring

The `etl_pipeline` DAG in `airflow/dags/etl_pipeline_dag.py` is scheduled daily with catchup disabled.

```mermaid
flowchart LR
    P[Process products] --> O[Process orders]
    U[Process users] --> O
    O --> Q[Run data quality checks]
    Q --> B[Load to BigQuery]
```

Products and users are independent upstream tasks. Orders wait for both, and BigQuery loading waits for successful data quality checks.

The DAG configures two retries with a two-minute delay, logs quality results and row counts, and has success/failure callbacks. The BigQuery loader logs exceptions and propagates failures to Airflow. Service account identity is logged without printing access tokens.

## BigQuery: incremental loading

The configured GCP project is `mini-data-platform-507211`, the dataset is `mini_data_platform`, and the region is `europe-west4`. These identifiers are not secrets. A different GCP project requires adapting the current project/dataset configuration in Python, Terraform, Compose and dbt.

The loader in `src/bigquery_loader.py`:

1. Reads cleaned JSON and adds a UTC `loaded_at` timestamp.
2. Loads each batch into a staging table using `WRITE_TRUNCATE`.
3. Executes a key-based `MERGE`: update matching rows and insert new rows.
4. Deletes the staging table after a successful merge.

| Target table | Merge key |
| --- | --- |
| `products` | `product_id` |
| `users` | `user_id` |
| `orders` | `order_id`, `product_id` |

This is incremental loading at the target-table level (upsert), not change-data capture or incremental extraction from the source API. The merge is designed to avoid duplicate keys on reruns, assuming unique input keys and no overlapping staging loads. Existing rows preserve their original `loaded_at` value.

**Sandbox limitation:** BigQuery staging loads and service account authentication have been exercised, but the `MERGE` query fails with `billingNotEnabled`. End-to-end upsert and rerun behavior cannot be confirmed while billing remains disabled. The staging table may remain after a failed merge. The Sandbox also imposes a 60-day expiration on tables/partitions, which affects retention of historical order data.

## Terraform and GCP authentication

Terraform is the primary infrastructure definition. It manages the dataset, three raw tables, Airflow service account and IAM memberships. Dataset and table deletion protection is configured. The older `bigquery/schemas/` scripts and `src/bigquery_setup.py` are initial setup alternatives; do not manage the same resources independently with both approaches.

The existing resources were imported into local Terraform state. State files, plan files and variable files are not tracked in Git. For the existing environment, run infrastructure checks locally:

```bash
cd terraform
terraform fmt -check -recursive
terraform init -backend=false -input=false
terraform validate
cd ..
```

Actual plans or applies must use the correct existing Terraform state and an authorized developer identity. Do not apply a fresh local state blindly against the already-managed dataset or tables. The `developer_email` input is supplied locally, for example via `TF_VAR_developer_email` or an ignored `.tfvars` file.

### Local keyless authentication

```mermaid
flowchart LR
    ADC[Developer ADC] --> IAM[IAM Credentials: temporary access token]
    IAM --> SA[Airflow service account]
    SA --> BQ[BigQuery]
```

The local Airflow container uses developer ADC as its source credential and impersonates `airflow-etl`. The Python client requests temporary credentials with a one-hour lifetime; no persistent service account private key is required. Local Python code without `GCP_SERVICE_ACCOUNT` uses ordinary ADC.

| Role | Scope |
| --- | --- |
| `roles/bigquery.jobUser` | GCP project: Airflow can submit jobs |
| `roles/bigquery.dataEditor` | Target dataset: Airflow can read and modify tables/data |
| `roles/iam.serviceAccountTokenCreator` | Airflow service account: authorized developer can impersonate it |

Authenticate locally with an authorized account before running BigQuery operations:

```bash
gcloud auth application-default login
```

After the service account, IAM binding and credentials are configured, test read access from Airflow:

```bash
docker compose exec airflow python -c \
  "from src.bigquery_client import get_bigquery_client; print([t.table_id for t in get_bigquery_client().list_tables('mini_data_platform')])"
```

A production workload should use an attached workload identity or federation rather than a developer's personal ADC. The local Compose password and network bindings are development settings, not production security controls.

## dbt: dimensional modelling

The dbt project transforms BigQuery raw tables into staging views and analytics-ready models.

| Layer | Models |
| --- | --- |
| Staging | `stg_products`, `stg_users`, `stg_orders` |
| Dimensions | `dim_products`, `dim_users` |
| Fact | `fact_orders` |
| Reporting | `revenue_per_category`, `top_products`, `top_users` |

Most models are materialized as views. `fact_orders` is a table at order-item grain, partitioned daily by `order_date` and clustered by `user_id` and `product_id`. Its monetary metrics use the current product price, not historical transaction pricing. The dbt tests cover not-null, uniqueness and relationship constraints defined in the schema files.

With the `mini_data_platform` dbt profile configured in `~/.dbt/profiles.yml` and accessible BigQuery source tables:

```bash
cd dbt
dbt debug
dbt run
dbt test
cd ..
```

These transformations are run separately from Airflow. Results depend on available source data and Sandbox retention. See [dbt documentation](dbt/README.md).

## PySpark analytics

The Spark jobs run locally, independently of Airflow and BigQuery. They read cleaned JSON data and generate Parquet outputs in `data/spark/`.

```bash
python -m spark.jobs.product_analysis
python -m spark.jobs.order_analysis
```

The product job computes product counts and average prices by category. The order job applies explicit schemas, validates records and references, enriches orders through joins and calculates category revenue, top users by spending and top products by revenue. Spark tests exercise validation and an order-analysis integration scenario.

## CI/CD with GitHub Actions

The workflow at `.github/workflows/python-ci.yml` runs tests and builds on pushes and pull requests targeting `main`.

```mermaid
flowchart LR
    TEST[Python tests and ETL] --> BUILD[Build API and Airflow images]
    BUILD --> TF[Terraform format, init and validate]
    TF -->|Push to main only| PUB[Publish images to GHCR]
```

The final job uses the temporary `GITHUB_TOKEN` with package-write permission and publishes commit-SHA-tagged images to GitHub Container Registry:

- `ghcr.io/marysedighi/mini-data-platform-api:<commit-sha>`
- `ghcr.io/marysedighi/mini-data-platform-airflow:<commit-sha>`

The publish job rebuilds the images on a separate runner. The workflow does not run Terraform plan/apply, deploy cloud resources or use GCP credentials. Package access depends on GHCR visibility and permissions.

This is continuous integration and container artifact delivery; automated cloud deployment is intentionally outside the current scope.

## Verification and limitations

| Component | Status |
| --- | --- |
| Python and Spark tests | Passing in GitHub Actions |
| API and Airflow image builds | Passing in GitHub Actions |
| Terraform format, initialization and validation | Passing in GitHub Actions |
| GHCR publishing | Both images published successfully |
| Airflow service account impersonation | Verified through a local BigQuery access test and task logs |
| BigQuery merge and end-to-end warehouse load | Implemented; blocked by disabled billing |
| Production deployment | Not implemented |

The project demonstrates engineering concepts using a small example dataset. It does not claim production-scale performance, complete security hardening or verified end-to-end BigQuery upserts. GCP billing is deliberately disabled.
