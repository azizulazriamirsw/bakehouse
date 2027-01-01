# Bakehouse Sales Medallion Pipeline

An end-to-end Databricks medallion pipeline for the `samples.bakehouse` dataset, with **dbt** as the transformation layer for Silver and Gold, orchestrated by **Databricks Lakeflow Jobs**.

## Architecture

```
samples.bakehouse.sales_transactions / sales_franchises
        |
        v
+-----------------+
| Bronze (raw)    |  Lakeflow notebook task -- ingestion + _ingested_at / _source metadata
| workspace.bronze.transactions
| workspace.bronze.franchises
+--------+--------+
         |  dbt sources
         v
+-----------------+
| Silver (clean)  |  dbt staging models -- dedup, cast, filter
| workspace.silver.stg_transactions   (view)
| workspace.silver.stg_franchises     (view)
+--------+--------+
         |  ref()
         v
+-----------------+
| Gold (marts)    |  dbt mart models -- final grain, joins, date spine
| workspace.gold.fct_sales            (table, 3,333 rows)
| workspace.gold.dim_franchise        (table, 48 rows)
| workspace.gold.dim_date             (table, 17 rows, 2024-05-01 -> 2024-05-17)
+-----------------+
```


## dbt project structure

```
bakehouse/                       <- dbt project root
|-- dbt_project.yml              # materialization + schema routing per layer
|-- macros/
|   `-- generate_schema_name.sql # overrides dbt default schema concatenation
`-- models/
    |-- sources.yml              # points at workspace.bronze
    |-- staging/
    |   |-- _stg_bakehouse.yml   # 7 tests
    |   |-- stg_transactions.sql # dedup on transactionID, cast dateTime -> date,
    |   |                        # quantity > 0, totalPrice >= 0
    |   `-- stg_franchises.sql   # dedup on franchiseID, non-null filter
    `-- marts/
        |-- _marts_bakehouse.yml # 7 tests
        |-- fct_sales.sql        # transaction-grain fact
        |-- dim_franchise.sql    # franchise dimension
        `-- dim_date.sql         # date spine via SEQUENCE + EXPLODE
```


## Layering decisions

| dbt layer | Materialization | Target schema | Maps to |
|---|---|---|---|
| staging | view | `workspace.silver` | Silver |
| marts | table | `workspace.gold` | Gold |

- **staging = view**: 1:1 cleaning only (dedup, cast, filter). No need to persist; views keep it cheap and always fresh.
- **marts = table**: fact and dimensions are queried downstream; materializing avoids recomputing joins and the date spine on every read.
- **`generate_schema_name.sql`**: dbt's default behaviour concatenates `target.schema` + custom schema (e.g. `silver_silver`). The macro overrides this so `+schema: silver` lands in `silver`, not `silver_silver`.

## Tests

14 data tests, all `unique` / `not_null`:

| Model | Tests |
|---|---|
| `stg_transactions` | `transactionID` unique + not_null; `franchiseID`, `quantity`, `totalPrice` not_null |
| `stg_franchises` | `franchiseID` unique + not_null |
| `fct_sales` | `transactionID` unique + not_null; `franchiseID` not_null |
| `dim_franchise` | `franchiseID` unique + not_null |
| `dim_date` | `date_key` unique + not_null |

## Running locally
````markdown
```bash
python -m venv ~/venvs/bakehouse
source ~/venvs/bakehouse/bin/activate      # Windows: & $HOME\venvs\bakehouse\Scripts\Activate.ps1
pip install dbt-core dbt-databricks

export DBT_DATABRICKS_TOKEN="dapi..."      # Windows: $env:DBT_DATABRICKS_TOKEN = "dapi..."

dbt debug     # connection check
dbt run       # build 5 models
dbt test      # run 14 tests
```

## Running in Databricks (Lakeflow Job)

The dbt project runs as a native **dbt task** in a Databricks Job:

| Setting | Value |
|---|---|
| Task type | dbt |
| Source | Workspace |
| Project directory | `/Workspace/Users/<your-email>/bakehouse/bakehouse` |
| dbt commands | `dbt deps` -> `dbt run` -> `dbt test` |
| SQL warehouse | Serverless Starter Warehouse (2XS) |
| Warehouse catalog | `workspace` |
| Warehouse schema | `silver` |

The dbt task authenticates via the Job run-as identity -- it does not read the local `profiles.yml`. The run-as principal needs `CAN USE` on the SQL warehouse and `SELECT`/`MODIFY` on `bronze` / `silver` / `gold`.

**Job chain**: Bronze notebook task -> dbt task. The original hand-written Silver/Gold notebooks were replaced by the dbt task.

## Results

- `dbt run`: 5 models built -- `silver.stg_transactions`, `silver.stg_franchises` (views); `gold.fct_sales`, `gold.dim_franchise`, `gold.dim_date` (tables)
- `dbt test`: 14/14 PASS
- Row counts match the original Gold layer: `fct_sales` = 3,333; `dim_franchise` = 48; `dim_date` = 17
- Job outcome: `SUCCESS`

## Not covered (deliberate scope)

Incremental models, snapshots, schema evolution, `packages.yml` / external packages, source freshness, exposures. The project is scoped to demonstrate the dbt transformation layer + Job integration.

## Proof of Execution

**Lakeflow Job — Bronze → dbt task, outcome: SUCCESS**

![Lakeflow Job run — Run_bronze → dbt_silver_gold, both succeeded]
(docs/screenshots/job_run.png)

**dbt run — 5 models built (2 silver views, 3 gold tables), PASS=5**

![dbt run output]
(docs/screenshots/job_run_models.png)

**dbt test — 14 data tests, PASS=14**

![dbt test output](https://raw.githubusercontent.com/azizulazriamirsw/bakehouse/main/docs/screenshots/job_run_datatests.png)
