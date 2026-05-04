CLASS zcl_patrimon_depr_run DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

* Period-end depreciation run (RAPOST2000-style).
*
* Drives the depreciation engine across all assets of a company code
* for a given (fiscal year, period), updates ANLC, posts to FI through
* the GL hand-off and writes a checkpoint every CHECKPOINT_BATCH
* assets so the run can be safely restarted after an abort.

  PUBLIC SECTION.
    METHODS constructor
      IMPORTING iv_bukrs  TYPE bukrs
                iv_gjahr  TYPE gjahr
                iv_period TYPE peraf
                iv_test   TYPE abap_bool DEFAULT abap_false
                iv_run_id TYPE c LENGTH 20 OPTIONAL.

    METHODS execute
      RAISING zcx_patrimon.

    METHODS get_results
      RETURNING VALUE(rt) TYPE zcl_patrimon_depr_engine=>tt_plan_result.

  PRIVATE SECTION.
    CONSTANTS c_checkpoint_batch TYPE i VALUE 1000.

    DATA mv_bukrs   TYPE bukrs.
    DATA mv_gjahr   TYPE gjahr.
    DATA mv_period  TYPE peraf.
    DATA mv_test    TYPE abap_bool.
    DATA mv_run_id  TYPE c LENGTH 20.

    DATA mt_results TYPE zcl_patrimon_depr_engine=>tt_plan_result.

    METHODS write_checkpoint
      IMPORTING is_last  TYPE zcl_patrimon_depr_engine=>ty_plan_result
                iv_done  TYPE i
                iv_total TYPE i
                iv_err   TYPE i.

    METHODS already_processed
      IMPORTING iv_anln1 TYPE anln1
                iv_anln2 TYPE anln2
      RETURNING VALUE(rv) TYPE abap_bool.

ENDCLASS.

CLASS zcl_patrimon_depr_run IMPLEMENTATION.

  METHOD constructor.
    mv_bukrs  = iv_bukrs.
    mv_gjahr  = iv_gjahr.
    mv_period = iv_period.
    mv_test   = iv_test.
    mv_run_id = COND #( WHEN iv_run_id IS NOT INITIAL THEN iv_run_id
                        ELSE |R{ sy-datum }{ sy-uzeit }| ).
  ENDMETHOD.

  METHOD execute.
    DATA lo_engine TYPE REF TO zcl_patrimon_depr_engine.
    DATA lt_assets TYPE STANDARD TABLE OF ztpatri_anla.
    DATA lv_done  TYPE i VALUE 0.
    DATA lv_err   TYPE i VALUE 0.
    DATA lv_total TYPE i.
    DATA ls_res   TYPE zcl_patrimon_depr_engine=>ty_plan_result.

    " --- list active assets in this company code ---------------------
    SELECT * FROM ztpatri_anla
      WHERE bukrs = @mv_bukrs
        AND ( deakt = @space OR deakt > @sy-datum )
      INTO TABLE @lt_assets.

    lv_total = lines( lt_assets ).

    lo_engine = NEW zcl_patrimon_depr_engine( ).

    LOOP AT lt_assets ASSIGNING FIELD-SYMBOL(<asset>).
      " skip if already posted in a previous, partially-completed run
      IF already_processed( iv_anln1 = <asset>-anln1
                            iv_anln2 = <asset>-anln2 ) = abap_true.
        CONTINUE.
      ENDIF.

      " every depreciation area of the asset
      SELECT afabe FROM ztpatri_anlb
        WHERE bukrs = @<asset>-bukrs
          AND anln1 = @<asset>-anln1
          AND anln2 = @<asset>-anln2
          AND xafbe = 'X'
        INTO TABLE @DATA(lt_areas).

      LOOP AT lt_areas ASSIGNING FIELD-SYMBOL(<a>).
        TRY.
            ls_res = lo_engine->post_period(
                       is_key   = VALUE #( bukrs = <asset>-bukrs
                                           anln1 = <asset>-anln1
                                           anln2 = <asset>-anln2 )
                       iv_afabe = <a>-afabe
                       iv_gjahr = mv_gjahr
                       iv_peraf = mv_period
                       iv_test  = mv_test ).
            APPEND ls_res TO mt_results.
          CATCH zcx_patrimon.
            lv_err = lv_err + 1.
            " swallow & continue: the run must process the rest of the
            " population before reporting a partial-failure status.
        ENDTRY.
      ENDLOOP.

      lv_done = lv_done + 1.

      " checkpoint every CHECKPOINT_BATCH assets
      IF lv_done MOD c_checkpoint_batch = 0.
        write_checkpoint( is_last  = ls_res
                          iv_done  = lv_done
                          iv_total = lv_total
                          iv_err   = lv_err ).
        COMMIT WORK.
      ENDIF.
    ENDLOOP.

    " final checkpoint
    write_checkpoint( is_last  = ls_res
                      iv_done  = lv_done
                      iv_total = lv_total
                      iv_err   = lv_err ).
    COMMIT WORK.
  ENDMETHOD.

  METHOD get_results.
    rt = mt_results.
  ENDMETHOD.

  METHOD already_processed.
    SELECT COUNT(*) FROM ztpatri_anep
      WHERE bukrs = @mv_bukrs
        AND anln1 = @iv_anln1
        AND anln2 = @iv_anln2
        AND gjahr = @mv_gjahr
        AND bwasl = '640'
      INTO @DATA(lv_cnt).
    rv = COND #( WHEN lv_cnt > 0 THEN abap_true ELSE abap_false ).
  ENDMETHOD.

  METHOD write_checkpoint.
    DATA ls_ckpt TYPE ztpatri_run_ckpt.
    ls_ckpt-bukrs      = mv_bukrs.
    ls_ckpt-gjahr      = mv_gjahr.
    ls_ckpt-peraf      = mv_period.
    ls_ckpt-run_id     = mv_run_id.
    ls_ckpt-status     = COND #( WHEN iv_done = iv_total THEN 'C' ELSE 'R' ).
    ls_ckpt-last_anln1 = is_last-anln1.
    ls_ckpt-last_anln2 = is_last-anln2.
    ls_ckpt-cnt_total  = iv_total.
    ls_ckpt-cnt_done   = iv_done.
    ls_ckpt-cnt_error  = iv_err.
    ls_ckpt-end_ts     = utclong_current( ).
    ls_ckpt-user_id    = sy-uname.
    MODIFY ztpatri_run_ckpt FROM @ls_ckpt.
  ENDMETHOD.

ENDCLASS.
