CLASS zcl_patrimon_dm_uop DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

* Units-of-production depreciation.
*
*   per_charge = depreciable_base * (qty_actual / qty_planned)
*
* qty_planned is the lifetime expected production; qty_actual is the
* output recorded for the current period (NOT cumulative).

  PUBLIC SECTION.
    INTERFACES zif_patrimon_depr_method.

ENDCLASS.

CLASS zcl_patrimon_dm_uop IMPLEMENTATION.

  METHOD zif_patrimon_depr_method~supports_changeover.
    rv_yes = abap_false.
  ENDMETHOD.

  METHOD zif_patrimon_depr_method~calculate_period.
    DATA lv_base TYPE curr15.
    DATA lv_per  TYPE curr15.

    IF is_input-qty_planned <= 0.
      RAISE EXCEPTION TYPE zcx_patrimon
        EXPORTING textid = zcx_patrimon=>arithmetic_overflow.
    ENDIF.

    lv_base = is_input-apc_gross - is_input-scrap_value.
    lv_per  = lv_base * is_input-qty_actual / is_input-qty_planned.

    " cap at remaining depreciable base
    DATA(lv_rem) = lv_base - is_input-acc_depr_open.
    IF lv_per > lv_rem.
      lv_per = lv_rem.
      rs_output-end_of_life = abap_true.
    ENDIF.

    rs_output-depreciation = zcl_patrimon_util=>round_commercial(
                               iv_amount   = lv_per
                               iv_decimals = 2 ).
  ENDMETHOD.

ENDCLASS.
