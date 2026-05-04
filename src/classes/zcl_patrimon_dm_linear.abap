CLASS zcl_patrimon_dm_linear DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

* Straight-line (LINR) depreciation method.
*
*   periodic charge = (APC - scrap) / total_useful_life_periods
*
* Pro-rata adjustment is applied for partial-period acquisitions and
* retirements via the day_count_factor passed in by the engine.

  PUBLIC SECTION.
    INTERFACES zif_patrimon_depr_method.

ENDCLASS.

CLASS zcl_patrimon_dm_linear IMPLEMENTATION.

  METHOD zif_patrimon_depr_method~supports_changeover.
    rv_yes = abap_false.
  ENDMETHOD.

  METHOD zif_patrimon_depr_method~calculate_period.
    DATA lv_base       TYPE curr15.
    DATA lv_per_charge TYPE curr15.
    DATA lv_remaining  TYPE curr15.
    DATA lv_lp         TYPE i.

    " depreciable base = APC less scrap
    lv_base = is_input-apc_gross - is_input-scrap_value.

    lv_lp = is_input-useful_life_per.
    IF lv_lp = 0.
      RAISE EXCEPTION TYPE zcx_patrimon
        EXPORTING textid = zcx_patrimon=>arithmetic_overflow.
    ENDIF.

    " unrounded periodic charge
    lv_per_charge = lv_base / lv_lp.

    " pro-rata (partial period at acquisition / retirement)
    IF is_input-day_count_factor > 0 AND is_input-day_count_factor < 1.
      lv_per_charge = lv_per_charge * is_input-day_count_factor.
    ENDIF.

    " do not depreciate below the scrap value
    lv_remaining = lv_base - is_input-acc_depr_open.
    IF lv_per_charge > lv_remaining.
      lv_per_charge = lv_remaining.
      rs_output-end_of_life = abap_true.
    ENDIF.

    rs_output-depreciation = zcl_patrimon_util=>round_commercial(
                               iv_amount   = lv_per_charge
                               iv_decimals = 2 ).
  ENDMETHOD.

ENDCLASS.
