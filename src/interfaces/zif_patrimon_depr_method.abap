INTERFACE zif_patrimon_depr_method PUBLIC.

* All depreciation methods in patrimon implement this contract.
* The engine drives them per-period and never assumes that the
* implementation is stateless.

  TYPES:
    BEGIN OF ty_input,
      apc_gross         TYPE curr15,    " current APC, gross
      acc_depr_open     TYPE curr15,    " accumulated depr at start of FY
      scrap_value       TYPE curr15,
      useful_life_per   TYPE i,         " total useful life in periods
      expired_life_per  TYPE i,         " expired life at start of FY
      period_in_year    TYPE i,         " 1..12
      periods_in_year   TYPE i,         " 12 (or 13 for some calendars)
      day_count_factor  TYPE pct5,      " days-in-period / days-in-year
      qty_planned       TYPE qty13,     " UoP only
      qty_actual        TYPE qty13,     " UoP only
      curr              TYPE waers,
    END OF ty_input,

    BEGIN OF ty_output,
      depreciation      TYPE curr15,    " period charge (positive = expense)
      end_of_life       TYPE abap_bool, " 'X' if asset reaches scrap value
    END OF ty_output.

  METHODS calculate_period
    IMPORTING is_input  TYPE ty_input
    RETURNING VALUE(rs_output) TYPE ty_output
    RAISING   zcx_patrimon.

  METHODS supports_changeover
    RETURNING VALUE(rv_yes) TYPE abap_bool.

ENDINTERFACE.
