CLASS zcl_patrimon_dm_soyd DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

* Sum-of-the-years'-digits depreciation.
*
*   denom = n * (n + 1) / 2
*   year-k charge = (n - k + 1) / denom * depreciable_base
*
* where n is the useful life in *years* and k is the (1-based) year
* of the asset's life (k=1 is the first full year).

  PUBLIC SECTION.
    INTERFACES zif_patrimon_depr_method.

ENDCLASS.

CLASS zcl_patrimon_dm_soyd IMPLEMENTATION.

  METHOD zif_patrimon_depr_method~supports_changeover.
    rv_yes = abap_false.
  ENDMETHOD.

  METHOD zif_patrimon_depr_method~calculate_period.
    DATA lv_n            TYPE i.
    DATA lv_k            TYPE i.
    DATA lv_denom        TYPE i.
    DATA lv_base         TYPE curr15.
    DATA lv_year_charge  TYPE curr15.
    DATA lv_per_charge   TYPE curr15.

    " convert periods -> years (round up partial)
    lv_n = is_input-useful_life_per / is_input-periods_in_year.
    lv_k = is_input-expired_life_per / is_input-periods_in_year + 1.

    IF lv_k > lv_n.
      rs_output-end_of_life = abap_true.
      RETURN.
    ENDIF.

    lv_denom = lv_n * ( lv_n + 1 ) / 2.
    lv_base  = is_input-apc_gross - is_input-scrap_value.

    lv_year_charge = lv_base * ( lv_n - lv_k + 1 ) / lv_denom.

    " allocate evenly across the periods of the year
    lv_per_charge = lv_year_charge / is_input-periods_in_year.

    IF is_input-day_count_factor > 0 AND is_input-day_count_factor < 1.
      lv_per_charge = lv_per_charge * is_input-day_count_factor.
    ENDIF.

    rs_output-depreciation = zcl_patrimon_util=>round_commercial(
                               iv_amount   = lv_per_charge
                               iv_decimals = 2 ).
  ENDMETHOD.

ENDCLASS.
