# patrimon

SAP S/4HANA-style Asset Accounting (FI-AA) sub-ledger written in ABAP / ABAP Objects.

Covers the full fixed-asset lifecycle:

* Asset master data (main asset / sub-numbers, group assets, classification)
* Acquisition postings (vendor, in-house, with/without AuC settlement)
* Depreciation calculation engine
  * Straight-line (LINR / LINK)
  * Declining-balance with automatic switch to straight-line (DG10, DG20, DG25, DG30, DG40, DG50)
  * Sum-of-the-years'-digits (SOYD)
  * Units-of-production (UoP)
  * Group depreciation
* Period control methods (pro-rata, half-month, half-year, mid-quarter, next-month)
* Multiple parallel depreciation areas (IFRS / local GAAP / tax / cost-accounting / group)
* Revaluation, impairment & write-up
* Retirement (full, partial, with/without revenue, scrapping, mass)
* Transfers (intra-company, inter-company, account-determination changes)
* Period-end depreciation run (RAPOST2000-style) with restart, locking & GL hand-off
* Year-end close & balance carry-forward
* Asset-history sheet, depreciation forecast (RABEST_ALV01 / RAHAFA_ALV01 style)
* Audit log of all postings

## Architecture

```
src/
  ddic/         Data-dictionary structures & tables (TADIR-equivalent)
  cds/          Core Data Services views (analytical & transactional)
  interfaces/   ZIF_* interfaces
  classes/      ZCL_* implementation classes
  includes/     Reusable INCLUDE programs (constants, types, forms)
  fugr/         Function groups (RFC-enabled APIs, ENQUEUE objects)
  programs/     Executable reports & posting drivers
  tests/        ABAP Unit fixtures
```

The depreciation engine (`ZCL_PATRIMON_DEPR_ENGINE`) is the heart of the
package: it loads the configuration of an asset's depreciation areas
(`T090*` style customizing), applies the correct period-control rules
for the fiscal year variant, and produces a planned-vs-posted ledger
that the period-end run consumes.

## Conventions

* All monetary amounts use `CURR(15,2)` and rounding follows commercial
  rounding (half-away-from-zero) unless an area is explicitly flagged
  as banker's-rounded in customizing.
* All dates use the SAP internal `DATS` format (`YYYYMMDD`).
* Day count for prorated depreciation defaults to actual/actual; the
  365-fixed and 360-fixed variants are configurable per area.
* All RFC-enabled function modules are `RFC pass-by-value` and validate
  the caller through `AUTHORITY-CHECK` on object `A_S_ANLKL`.

## Running the period-end depreciation run

```abap
DATA(lo_run) = NEW zcl_patrimon_depr_run(
  iv_bukrs   = 'BP01'
  iv_gjahr   = '2026'
  iv_period  = '04'
  iv_test    = abap_false ).

lo_run->execute( ).
```

The run is restartable: a checkpoint is written every 1,000 assets to
table `ZTPATRI_RUN_CKPT`. On restart, only assets not yet flagged as
`POSTED = 'X'` for the (BUKRS, GJAHR, PERIOD) tuple are re-processed.

## Testing

ABAP Unit suites are under `src/tests/`. The depreciation engine has
property-based tests that compare against a Python reference oracle for
30 years of monthly depreciation across 11 area combinations.
