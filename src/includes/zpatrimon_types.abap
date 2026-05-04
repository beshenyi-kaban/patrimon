*&---------------------------------------------------------------------*
*& Include          ZPATRIMON_TYPES
*& Common types and constants for the Asset Accounting sub-ledger.
*&---------------------------------------------------------------------*
*& Naming follows the SAP FI-AA conventions:
*&   ANLN1 / ANLN2 = main asset number / sub-number
*&   BUKRS         = company code
*&   AFABE         = depreciation area
*&   GJAHR         = fiscal year
*&   PERAF         = period (1..12, or 1..16 with special periods)
*&---------------------------------------------------------------------*

TYPES:
  bukrs   TYPE c LENGTH 4,
  anln1   TYPE c LENGTH 12,
  anln2   TYPE c LENGTH 4,
  afabe   TYPE n LENGTH 2,
  gjahr   TYPE n LENGTH 4,
  peraf   TYPE n LENGTH 3,
  waers   TYPE c LENGTH 5,
  belnr   TYPE c LENGTH 10,
  dats    TYPE d,
  curr15  TYPE p LENGTH 8 DECIMALS 2,        " amounts: 15 digits, 2 dec
  pct5    TYPE p LENGTH 3 DECIMALS 4,        " percentages, e.g. 0.1234
  qty13   TYPE p LENGTH 7 DECIMALS 3.

TYPES:
  BEGIN OF ty_asset_key,
    bukrs TYPE bukrs,
    anln1 TYPE anln1,
    anln2 TYPE anln2,
  END OF ty_asset_key,

  BEGIN OF ty_period_key,
    gjahr TYPE gjahr,
    peraf TYPE peraf,
  END OF ty_period_key.

" Depreciation method keys, mirroring T090NA
TYPES:
  BEGIN OF ENUM te_depr_method,
    depr_linr,                  " straight-line
    depr_link,                  " straight-line, capitalized at half period
    depr_dg10,                  " declining 1.0x switch SL
    depr_dg20,                  " declining 2.0x switch SL
    depr_dg25,                  " declining 2.5x switch SL
    depr_dg30,                  " declining 3.0x switch SL
    depr_dg40,                  " declining 4.0x switch SL  (rarely used)
    depr_dg50,                  " declining 5.0x switch SL  (Japan tax)
    depr_soyd,                  " sum-of-years'-digits
    depr_uop,                   " units of production
    depr_grup,                  " group depreciation
  END OF ENUM te_depr_method.

" Period control rules (ANLA-PERFY style)
TYPES:
  BEGIN OF ENUM te_period_ctrl,
    pc_pro_rata,                " 01: day-exact
    pc_half_month,              " 02: half-month convention
    pc_first_of_period,         " 03: first day of acquisition period
    pc_first_of_year,           " 04: first day of fiscal year
    pc_mid_year,                " 05: half-year (US-GAAP MACRS-style)
    pc_mid_quarter,             " 06: mid-quarter convention
    pc_next_month,              " 07: next month after acquisition
  END OF ENUM te_period_ctrl.

CONSTANTS:
  c_max_normal_period TYPE peraf VALUE 12,    " periods 1..12 are normal
  c_max_special_period TYPE peraf VALUE 16,   " 13..16 are special periods
  c_days_per_year_360 TYPE i VALUE 360,
  c_days_per_year_365 TYPE i VALUE 365.

" Tolerance for monetary equality checks (1 cent)
CONSTANTS c_money_eps TYPE curr15 VALUE '0.01'.
