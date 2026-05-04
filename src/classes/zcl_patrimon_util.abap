CLASS zcl_patrimon_util DEFINITION
  PUBLIC
  FINAL
  CREATE PRIVATE.

* Generic numeric / date / currency helpers used throughout patrimon.

  PUBLIC SECTION.

    INCLUDE TYPE zpatrimon_types.

    CLASS-METHODS round_commercial
      IMPORTING iv_amount   TYPE curr15
                iv_decimals TYPE i DEFAULT 2
      RETURNING VALUE(rv)   TYPE curr15.

    CLASS-METHODS round_bankers
      IMPORTING iv_amount   TYPE curr15
                iv_decimals TYPE i DEFAULT 2
      RETURNING VALUE(rv)   TYPE curr15.

    CLASS-METHODS days_between
      IMPORTING iv_from        TYPE dats
                iv_to          TYPE dats
                iv_basis       TYPE c LENGTH 1 DEFAULT 'A'   " A=actual, '3'=30/360, '6'=360, '5'=365
      RETURNING VALUE(rv_days) TYPE i.

    CLASS-METHODS is_leap_year
      IMPORTING iv_year       TYPE i
      RETURNING VALUE(rv_yes) TYPE abap_bool.

    CLASS-METHODS days_in_year
      IMPORTING iv_year      TYPE i
      RETURNING VALUE(rv_d)  TYPE i.

    CLASS-METHODS period_of_date
      IMPORTING iv_date  TYPE dats
                iv_fyv   TYPE c LENGTH 2 DEFAULT 'K4'   " K4 = calendar year
      RETURNING VALUE(rv_per) TYPE peraf.

    CLASS-METHODS first_day_of_period
      IMPORTING iv_gjahr TYPE gjahr
                iv_per   TYPE peraf
                iv_fyv   TYPE c LENGTH 2 DEFAULT 'K4'
      RETURNING VALUE(rv_d) TYPE dats.

    CLASS-METHODS last_day_of_period
      IMPORTING iv_gjahr TYPE gjahr
                iv_per   TYPE peraf
                iv_fyv   TYPE c LENGTH 2 DEFAULT 'K4'
      RETURNING VALUE(rv_d) TYPE dats.

  PRIVATE SECTION.
    CLASS-METHODS pow10
      IMPORTING iv_n TYPE i
      RETURNING VALUE(rv) TYPE p LENGTH 8 DECIMALS 0.

ENDCLASS.

CLASS zcl_patrimon_util IMPLEMENTATION.

  METHOD pow10.
    rv = 1.
    DO iv_n TIMES.
      rv = rv * 10.
    ENDDO.
  ENDMETHOD.

  METHOD round_commercial.
* Commercial rounding = half away from zero (ISO 80000-1).
* Implemented via the ABAP kernel ROUND( ... mode = round_half_up ),
* which rounds to the nearest representable value using half-up.
    rv = round( val = iv_amount dec = iv_decimals mode = cl_abap_math=>round_half_up ).
  ENDMETHOD.

  METHOD round_bankers.
* "Banker's rounding" (round half to even). Used by depreciation
* areas configured with XBANK = 'X' in customizing.
    rv = round( val = iv_amount dec = iv_decimals mode = cl_abap_math=>round_half_even ).
  ENDMETHOD.

  METHOD is_leap_year.
* Gregorian leap rule: divisible by 4, except centuries not divisible by 400.
    IF ( iv_year MOD 4 ) = 0 AND ( iv_year MOD 100 ) <> 0.
      rv_yes = abap_true.
    ELSEIF ( iv_year MOD 400 ) = 0.
      rv_yes = abap_true.
    ELSE.
      rv_yes = abap_false.
    ENDIF.
  ENDMETHOD.

  METHOD days_in_year.
    rv_d = COND #( WHEN is_leap_year( iv_year ) = abap_true THEN 366 ELSE 365 ).
  ENDMETHOD.

  METHOD days_between.
* Returns the number of days strictly between iv_from and iv_to,
* applying the requested day-count basis.
*
*   A : actual/actual           (real Gregorian days)
*   5 : actual/365 fixed
*   6 : actual/360
*   3 : 30/360 (German / US 30E/360 mixed)
    DATA: lv_dy_from TYPE i,
          lv_dm_from TYPE i,
          lv_dy_to   TYPE i,
          lv_dm_to   TYPE i,
          lv_y_from  TYPE i,
          lv_y_to    TYPE i,
          lv_m_from  TYPE i,
          lv_m_to    TYPE i.

    CASE iv_basis.
      WHEN 'A' OR '5' OR '6'.
        rv_days = iv_to - iv_from.
      WHEN '3'.
        lv_y_from = iv_from(4).
        lv_m_from = iv_from+4(2).
        lv_dm_from = iv_from+6(2).
        lv_y_to = iv_to(4).
        lv_m_to = iv_to+4(2).
        lv_dm_to = iv_to+6(2).
* 30/360: clamp end-of-month dates to 30
        IF lv_dm_from = 31. lv_dm_from = 30. ENDIF.
        IF lv_dm_to   = 31. lv_dm_to   = 30. ENDIF.
        rv_days = ( lv_y_to - lv_y_from ) * 360
                + ( lv_m_to - lv_m_from ) * 30
                + ( lv_dm_to - lv_dm_from ).
    ENDCASE.
  ENDMETHOD.

  METHOD period_of_date.
* For fiscal year variant K4 (= calendar year) the period is simply
* the calendar month of the date.
* Other variants delegate to FM FIMA_DATE_CONVERT.
    IF iv_fyv = 'K4'.
      rv_per = iv_date+4(2).
      RETURN.
    ENDIF.

    CALL FUNCTION 'FIMA_DATE_CONVERT'
      EXPORTING
        i_datum      = iv_date
        i_periv      = iv_fyv
      IMPORTING
        e_buper      = rv_per
      EXCEPTIONS
        OTHERS       = 1.
  ENDMETHOD.

  METHOD first_day_of_period.
    DATA(lv_year_c) = CONV string( iv_gjahr ).
    DATA(lv_per_c)  = CONV string( iv_per ).
    " For K4: period N starts on the 1st of month N
    rv_d = |{ lv_year_c }{ iv_per+1(2) }01|.
  ENDMETHOD.

  METHOD last_day_of_period.
* Last calendar day of the given period (K4 fiscal-year variant).
    DATA lv_first TYPE dats.
    DATA lv_next  TYPE dats.
    lv_first = first_day_of_period( iv_gjahr = iv_gjahr iv_per = iv_per ).
    lv_next  = lv_first.
    lv_next+6(2) = '01'.
* Add one month
    DATA(lv_m) = CONV i( lv_next+4(2) ).
    DATA(lv_y) = CONV i( lv_next(4) ).
    lv_m = lv_m + 1.
    IF lv_m > 12.
      lv_m = 1.
      lv_y = lv_y + 1.
    ENDIF.
    lv_next(4)  = lv_y.
    lv_next+4(2) = lv_m.
    rv_d = lv_next - 1.
  ENDMETHOD.

ENDCLASS.
