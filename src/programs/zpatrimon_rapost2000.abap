REPORT zpatrimon_rapost2000.

*&---------------------------------------------------------------------*
*& ZPATRIMON_RAPOST2000
*& Period-end depreciation posting run (foreground / background).
*&---------------------------------------------------------------------*

PARAMETERS:
  p_bukrs TYPE bukrs    OBLIGATORY,
  p_gjahr TYPE gjahr_d  OBLIGATORY,
  p_perio TYPE peraf_d  OBLIGATORY,
  p_test  AS CHECKBOX DEFAULT 'X',
  p_runid TYPE c LENGTH 20.

START-OF-SELECTION.

  TRY.
      DATA(lo_run) = NEW zcl_patrimon_depr_run(
        iv_bukrs  = p_bukrs
        iv_gjahr  = p_gjahr
        iv_period = p_perio
        iv_test   = p_test
        iv_run_id = p_runid ).

      lo_run->execute( ).

      DATA(lt_results) = lo_run->get_results( ).

      WRITE: / 'Patrimon depreciation run', p_bukrs, p_gjahr, p_perio.
      WRITE: / |  Assets posted: { lines( lt_results ) }|.
      DATA lv_total TYPE p LENGTH 15 DECIMALS 2.
      LOOP AT lt_results ASSIGNING FIELD-SYMBOL(<r>).
        lv_total = lv_total + <r>-charge.
      ENDLOOP.
      WRITE: / |  Total depreciation posted: { lv_total } { sy-uname }|.

      zcl_patrimon_audit=>log(
        iv_object = 'DEPR_RUN'
        iv_action = COND #( WHEN p_test = 'X' THEN 'PLAN' ELSE 'POST' )
        iv_key    = |{ p_bukrs }/{ p_gjahr }/{ p_perio }|
        iv_reason = |Total = { lv_total }| ).

    CATCH zcx_patrimon INTO DATA(lx).
      MESSAGE lx TYPE 'E'.
  ENDTRY.
