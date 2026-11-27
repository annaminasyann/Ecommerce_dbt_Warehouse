# Shortcuts for the full local workflow. Everything runs on DuckDB, no cloud account needed.
DBT = dbt --no-use-colors
DBT_FLAGS = --profiles-dir .
PYTHON ?= python

.PHONY: install data build freshness docs metrics all clean

install:
	$(PYTHON) -m pip install -r requirements.txt

data:
	$(PYTHON) scripts/generate_data.py --out data/raw --seed 42

build:
	$(DBT) build $(DBT_FLAGS)

freshness:
	$(DBT) source freshness $(DBT_FLAGS)

docs:
	$(DBT) docs generate $(DBT_FLAGS)
	$(DBT) docs serve $(DBT_FLAGS) --port 8080

metrics:
	$(PYTHON) scripts/metrics_summary.py --db warehouse.duckdb

all: data build metrics

clean:
	$(DBT) clean $(DBT_FLAGS)
	rm -f warehouse.duckdb warehouse.duckdb.wal
	rm -rf data/raw
