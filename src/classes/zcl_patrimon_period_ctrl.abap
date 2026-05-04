CLASS zcl_patrimon_period_ctrl DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

* Period control rules: given an asset value date and a posting period,
* return the day-count factor that the depreciation engine uses to
* prorate the periodic charge.
*
* Rules implemented:
*   01 PRO_RATA       day-exact (actual/actual)
*   02 HALF_MONTH     half-month convention (US-GAAP for buildings)
*   03 FIRST_OF_PER   first day of acquisition period -> full period
*   04 FIRST_OF_YEAR  first day of fiscal year       -> full year
*   05 MID_YEAR       half-year convention (MACRS personal property)
*   06 MID_QUARTER    mid-quarter (when >40% of Q4 acquisitions trigger)
*   07 NEXT_MONTH     start in the month following acquisition

  PUBLIC SECTION.
    INCLUDE TYPE zpatrimon_types.

    CLASS-METHODS factor
      IMPORTING iv_rule       TYPE te_period_ctrl
                iv_value_date TYPE dats
                iv_gjahr      TYPE gjahr
                iv_period     TYPE peraf
                iv_basis      TYPE c LENGTH 1 DEFAULT 'A'
      RETURNING VALUE(rv_f)   TYPE pct5
      RAISING   zcx_patrimon.

  PRIVATE SECTION.
    CLASS-METHODS half_month_factor
      IMPORTING iv_value_date TYPE dats
                iv_gjahr      TYPE gjahr
                iv_period     TYPE peraf
      RETURNING VALUE(rv_f)   TYPE pct5.
ENDCLASS.

CLASS zcl_patrimon_period_ctrl IMPLEMENTATION.

  METHOD factor.
    DATA lv_first TYPE dats.
    DATA lv_last  TYPE dats.
    DATA lv_days  TYPE i.
    DATA lv_pdays TYPE i.

    lv_first = zcl_patrimon_util=>first_day_of_period( iv_gjahr = iv_gjahr iv_per = iv_period ).
    lv_last  = zcl_patrimon_util=>last_day_of_period(  iv_gjahr = iv_gjahr iv_per = iv_period ).

    CASE iv_rule.
      WHEN pc_pro_rata.
        " Days from value-date (or period start, whichever is later) to
        " end of period, divided by total days in the period.
        IF iv_value_date <= lv_first.
          rv_f = 1.
        ELSEIF iv_value_date > lv_last.
          rv_f = 0.
        ELSE.
          lv_days  = lv_last - iv_value_date.
          lv_pdays = lv_last - lv_first + 1.
          rv_f = lv_days / lv_pdays.
        ENDIF.

      WHEN pc_half_month.
        rv_f = half_month_factor( iv_value_date = iv_value_date
                                  iv_gjahr      = iv_gjahr
                                  iv_period     = iv_period ).

      WHEN pc_first_of_period.
        " Acquisition is treated as if it happened on day 1 of its period.
        IF iv_value_date <= lv_last.
          rv_f = 1.
        ELSE.
          rv_f = 0.
        ENDIF.

      WHEN pc_first_of_year.
        " Treat any acquisition during the year as if it happened on Jan 1.
        rv_f = 1.

      WHEN pc_mid_year.
        " Half-year convention: acquisitions in any period of the year
        " yield 1/2 of a year's depreciation in the year of acquisition,
        " spread across the periods from acquisition through year-end.
        DATA(lv_acq_per) = CONV peraf( iv_value_date+4(2) ).
        IF iv_period < lv_acq_per.
          rv_f = 0.
        ELSE.
          " 6 months of depreciation across (12 - acq_per + 1) periods
          rv_f = '6.0' / ( 13 - lv_acq_per ).
        ENDIF.

      WHEN pc_mid_quarter.
        " Mid-quarter applies when >40% of the year's acquisitions (by
        " basis) occurred in Q4.  When triggered, every asset acquired
        " during the year is treated as if acquired at the midpoint of
        " its quarter.
        DATA(lv_q) = ( CONV i( iv_value_date+4(2) ) - 1 ) DIV 3 + 1.
        DATA(lv_q_first_per) = ( lv_q - 1 ) * 3 + 1.
        DATA(lv_q_last_per)  = lv_q * 3.
        IF iv_period < lv_q_first_per OR iv_period > 12.
          rv_f = 0.
        ELSEIF iv_period = lv_q_first_per.
          rv_f = '0.5'.       " half of first month of the quarter
        ELSE.
          rv_f = 1.
        ENDIF.

      WHEN pc_next_month.
        DATA(lv_acq_p) = CONV peraf( iv_value_date+4(2) ).
        IF iv_period <= lv_acq_p.
          rv_f = 0.
        ELSE.
          rv_f = 1.
        ENDIF.

      WHEN OTHERS.
        RAISE EXCEPTION TYPE zcx_patrimon
          EXPORTING textid = zcx_patrimon=>customizing_missing.
    ENDCASE.
  ENDMETHOD.

  METHOD half_month_factor.
* US half-month: an asset placed in service on or before the 15th of
* the month is treated as in service the 1st of that month; on or
* after the 16th, in service the 1st of the following month.
    DATA lv_acq_per TYPE peraf.
    DATA(lv_day) = CONV i( iv_value_date+6(2) ).
    lv_acq_per = iv_value_date+4(2).
    IF lv_day > 15.
      lv_acq_per = lv_acq_per + 1.
    ENDIF.
    IF iv_period < lv_acq_per.
      rv_f = 0.
    ELSE.
      rv_f = 1.
    ENDIF.
  ENDMETHOD.

ENDCLASS.
