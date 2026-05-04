CLASS zcl_patrimon_dm_declbal DEFINITION
  PUBLIC
  CREATE PUBLIC.

* Declining-balance depreciation with automatic switchover to
* straight-line when the SL charge on the remaining net book value
* would yield a *higher* charge than continuing at the declining rate.
*
* The "DG factor" controls the multiplier applied to the SL rate:
*   DG10 -> 1.0   (degenerate, equals SL)
*   DG20 -> 2.0   (double-declining balance)
*   DG25 -> 2.5
*   DG30 -> 3.0
*   DG40 -> 4.0
*   DG50 -> 5.0
*
* All factors are bounded by db_max_pct in customizing (e.g. Germany
* historically capped DB at 25%/year).

  PUBLIC SECTION.
    INTERFACES zif_patrimon_depr_method.

    METHODS constructor
      IMPORTING iv_factor   TYPE pct5
                iv_max_pct  TYPE pct5 OPTIONAL
                iv_min_pct  TYPE pct5 OPTIONAL.

  PRIVATE SECTION.
    DATA mv_factor  TYPE pct5.
    DATA mv_max_pct TYPE pct5.
    DATA mv_min_pct TYPE pct5.

ENDCLASS.

CLASS zcl_patrimon_dm_declbal IMPLEMENTATION.

  METHOD constructor.
    mv_factor  = iv_factor.
    mv_max_pct = iv_max_pct.
    mv_min_pct = iv_min_pct.
  ENDMETHOD.

  METHOD zif_patrimon_depr_method~supports_changeover.
    rv_yes = abap_true.
  ENDMETHOD.

  METHOD zif_patrimon_depr_method~calculate_period.
    DATA lv_nbv         TYPE curr15.
    DATA lv_base        TYPE curr15.
    DATA lv_yr_rate     TYPE pct5.
    DATA lv_per_db      TYPE curr15.
    DATA lv_per_sl      TYPE curr15.
    DATA lv_per_charge  TYPE curr15.
    DATA lv_rem_life    TYPE i.
    DATA lv_lp          TYPE i.

    lv_lp = is_input-useful_life_per.
    IF lv_lp = 0.
      RAISE EXCEPTION TYPE zcx_patrimon
        EXPORTING textid = zcx_patrimon=>arithmetic_overflow.
    ENDIF.

    " net book value at the start of the FY (declining-balance basis)
    lv_nbv = is_input-apc_gross - is_input-acc_depr_open.

    " annual declining-balance rate = (1 / useful_life_years) * factor
    " useful_life_years = useful_life_per / periods_in_year
    lv_yr_rate = mv_factor * is_input-periods_in_year / lv_lp.

    " enforce customizing cap
    IF mv_max_pct > 0 AND lv_yr_rate > mv_max_pct.
      lv_yr_rate = mv_max_pct.
    ENDIF.

    " periodic DB charge
    lv_per_db = lv_nbv * lv_yr_rate / is_input-periods_in_year.

    " comparable straight-line charge over remaining life
    lv_rem_life = lv_lp - is_input-expired_life_per.
    IF lv_rem_life <= 0.
      rs_output-end_of_life = abap_true.
      rs_output-depreciation = 0.
      RETURN.
    ENDIF.
    lv_base   = lv_nbv - is_input-scrap_value.
    lv_per_sl = lv_base / lv_rem_life.

    " switchover: continue with whichever method produces the LARGER
    " periodic write-off, since DB charges decay every year and we
    " must clear the asset by end-of-life.
    IF lv_per_sl > lv_per_db.
      lv_per_charge = lv_per_db.
    ELSE.
      lv_per_charge = lv_per_sl.
    ENDIF.

    " pro-rata for partial period
    IF is_input-day_count_factor > 0 AND is_input-day_count_factor < 1.
      lv_per_charge = lv_per_charge * is_input-day_count_factor.
    ENDIF.

    " floor: do not push NBV below scrap
    IF ( lv_nbv - lv_per_charge ) < is_input-scrap_value.
      lv_per_charge = lv_nbv - is_input-scrap_value.
      rs_output-end_of_life = abap_true.
    ENDIF.

    rs_output-depreciation = zcl_patrimon_util=>round_commercial(
                               iv_amount   = lv_per_charge
                               iv_decimals = 2 ).
  ENDMETHOD.

ENDCLASS.
