CLASS zcl_patrimon_depr_engine DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

* The depreciation engine combines:
*   - asset master & area parameters (ANLA, ANLB, ANLC)
*   - depreciation key customizing (T090*)
*   - period control rule
*   - the depreciation method instance
*
* Public API:
*   plan_period   -> compute the planned charge (no DB update)
*   post_period   -> compute and persist (callers wrap this in COMMIT)
*   recalc_year   -> recompute and refresh ANLC.NAFAP for the whole FY

  PUBLIC SECTION.

    INCLUDE TYPE zpatrimon_types.

    TYPES: BEGIN OF ty_plan_result,
             bukrs   TYPE bukrs,
             anln1   TYPE anln1,
             anln2   TYPE anln2,
             afabe   TYPE afabe,
             gjahr   TYPE gjahr,
             peraf   TYPE peraf,
             charge  TYPE curr15,
             nbv     TYPE curr15,
             waers   TYPE waers,
             warning TYPE string,
           END OF ty_plan_result,
           tt_plan_result TYPE STANDARD TABLE OF ty_plan_result WITH DEFAULT KEY.

    METHODS plan_period
      IMPORTING is_key   TYPE ty_asset_key
                iv_afabe TYPE afabe
                iv_gjahr TYPE gjahr
                iv_peraf TYPE peraf
      RETURNING VALUE(rs_result) TYPE ty_plan_result
      RAISING   zcx_patrimon.

    METHODS post_period
      IMPORTING is_key   TYPE ty_asset_key
                iv_afabe TYPE afabe
                iv_gjahr TYPE gjahr
                iv_peraf TYPE peraf
                iv_test  TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(rs_result) TYPE ty_plan_result
      RAISING   zcx_patrimon.

    METHODS recalc_year
      IMPORTING is_key   TYPE ty_asset_key
                iv_afabe TYPE afabe
                iv_gjahr TYPE gjahr
      RETURNING VALUE(rt_results) TYPE tt_plan_result
      RAISING   zcx_patrimon.

  PRIVATE SECTION.

    METHODS load_method
      IMPORTING iv_afasl TYPE c
      RETURNING VALUE(ro_method) TYPE REF TO zif_patrimon_depr_method
      RAISING   zcx_patrimon.

    METHODS load_anla
      IMPORTING is_key TYPE ty_asset_key
      RETURNING VALUE(rs_anla) TYPE ztpatri_anla
      RAISING   zcx_patrimon.

    METHODS load_anlb
      IMPORTING is_key TYPE ty_asset_key
                iv_afabe TYPE afabe
      RETURNING VALUE(rs_anlb) TYPE ztpatri_anlb
      RAISING   zcx_patrimon.

    METHODS load_anlc
      IMPORTING is_key TYPE ty_asset_key
                iv_afabe TYPE afabe
                iv_gjahr TYPE gjahr
      RETURNING VALUE(rs_anlc) TYPE ztpatri_anlc.

    METHODS resolve_period_ctrl
      IMPORTING iv_afasl       TYPE c
      RETURNING VALUE(rv_rule) TYPE te_period_ctrl
      RAISING   zcx_patrimon.

    METHODS day_factor
      IMPORTING is_anla    TYPE ztpatri_anla
                is_anlb    TYPE ztpatri_anlb
                iv_afasl   TYPE c
                iv_gjahr   TYPE gjahr
                iv_peraf   TYPE peraf
      RETURNING VALUE(rv)  TYPE pct5
      RAISING   zcx_patrimon.

    METHODS sum_acquisitions_ytd
      IMPORTING is_key   TYPE ty_asset_key
                iv_afabe TYPE afabe
                iv_gjahr TYPE gjahr
                iv_peraf TYPE peraf
      RETURNING VALUE(rv_amt) TYPE curr15.

ENDCLASS.

CLASS zcl_patrimon_depr_engine IMPLEMENTATION.

  METHOD plan_period.
    DATA ls_anla   TYPE ztpatri_anla.
    DATA ls_anlb   TYPE ztpatri_anlb.
    DATA ls_anlc   TYPE ztpatri_anlc.
    DATA ls_input  TYPE zif_patrimon_depr_method=>ty_input.
    DATA ls_output TYPE zif_patrimon_depr_method=>ty_output.

    ls_anla = load_anla( is_key ).
    ls_anlb = load_anlb( is_key = is_key iv_afabe = iv_afabe ).

    IF ls_anlb-xafbe <> 'X'.
      RAISE EXCEPTION TYPE zcx_patrimon
        EXPORTING
          textid = zcx_patrimon=>area_inactive
          afabe  = iv_afabe.
    ENDIF.

    ls_anlc = load_anlc( is_key = is_key iv_afabe = iv_afabe iv_gjahr = iv_gjahr ).

    DATA(lo_method) = load_method( ls_anlb-afasl ).

    " --- assemble engine input ----------------------------------------
    ls_input-apc_gross        = ls_anlc-kansw + sum_acquisitions_ytd(
                                  is_key = is_key iv_afabe = iv_afabe
                                  iv_gjahr = iv_gjahr iv_peraf = iv_peraf ).
    ls_input-acc_depr_open    = ls_anlc-knafa.
    ls_input-scrap_value      = ls_anlb-schrw.
    ls_input-useful_life_per  = ls_anlb-ndjar * 12 + ls_anlb-ndper.
    ls_input-expired_life_per = ls_anlb-perfy * 12 + ls_anlb-perfp.
    ls_input-period_in_year   = iv_peraf.
    ls_input-periods_in_year  = 12.
    ls_input-day_count_factor = day_factor(
                                  is_anla = ls_anla
                                  is_anlb = ls_anlb
                                  iv_afasl = ls_anlb-afasl
                                  iv_gjahr = iv_gjahr
                                  iv_peraf = iv_peraf ).
    ls_input-curr             = ls_anlc-waers.

    ls_output = lo_method->calculate_period( ls_input ).

    rs_result-bukrs   = is_key-bukrs.
    rs_result-anln1   = is_key-anln1.
    rs_result-anln2   = is_key-anln2.
    rs_result-afabe   = iv_afabe.
    rs_result-gjahr   = iv_gjahr.
    rs_result-peraf   = iv_peraf.
    rs_result-charge  = ls_output-depreciation.
    rs_result-nbv     = ls_input-apc_gross - ls_input-acc_depr_open - ls_anlc-nafap - ls_output-depreciation.
    rs_result-waers   = ls_input-curr.
    IF ls_output-end_of_life = abap_true.
      rs_result-warning = 'EOL'.
    ENDIF.
  ENDMETHOD.

  METHOD post_period.
    DATA lv_msg TYPE string.

    rs_result = plan_period(
                  is_key   = is_key
                  iv_afabe = iv_afabe
                  iv_gjahr = iv_gjahr
                  iv_peraf = iv_peraf ).

    IF iv_test = abap_true.
      RETURN.
    ENDIF.

    " --- ENQUEUE --------------------------------------------------------
    CALL FUNCTION 'ENQUEUE_EZPATRIMON_ANLC'
      EXPORTING
        mode_ztpatri_anlc = 'E'
        bukrs             = is_key-bukrs
        anln1             = is_key-anln1
        anln2             = is_key-anln2
        afabe             = iv_afabe
        gjahr             = iv_gjahr
      EXCEPTIONS
        foreign_lock      = 1
        system_failure    = 2
        OTHERS            = 3.
    IF sy-subrc <> 0.
      RAISE EXCEPTION TYPE zcx_patrimon
        EXPORTING textid = zcx_patrimon=>posting_locked
                  bukrs  = is_key-bukrs
                  gjahr  = iv_gjahr
                  peraf  = iv_peraf.
    ENDIF.

    " --- update yearly cumulative -------------------------------------
    UPDATE ztpatri_anlc
       SET nafap = nafap + @rs_result-charge,
           nafag = nafag + @rs_result-charge
     WHERE bukrs = @is_key-bukrs
       AND anln1 = @is_key-anln1
       AND anln2 = @is_key-anln2
       AND afabe = @iv_afabe
       AND gjahr = @iv_gjahr.

    IF sy-subrc <> 0.
      lv_msg = |ANLC update failed for { is_key-anln1 }/{ is_key-anln2 }|.
      MESSAGE lv_msg TYPE 'E'.
    ENDIF.

    " --- write line item ----------------------------------------------
    DATA ls_anep TYPE ztpatri_anep.
    ls_anep-bukrs = is_key-bukrs.
    ls_anep-anln1 = is_key-anln1.
    ls_anep-anln2 = is_key-anln2.
    ls_anep-gjahr = iv_gjahr.
    ls_anep-afabe = iv_afabe.
    ls_anep-bzdat = zcl_patrimon_util=>last_day_of_period(
                      iv_gjahr = iv_gjahr iv_per = iv_peraf ).
    ls_anep-budat = ls_anep-bzdat.
    ls_anep-bldat = ls_anep-bzdat.
    ls_anep-bwasl = '640'.    " ordinary depreciation
    ls_anep-anbtr = rs_result-charge.
    ls_anep-waers = rs_result-waers.
    ls_anep-ernam = sy-uname.
    ls_anep-erdat = sy-datum.
    ls_anep-ertim = sy-uzeit.

    " line-item number = next per (asset, gjahr)
    SELECT MAX( lnran )
      FROM ztpatri_anep
      INTO @DATA(lv_max)
     WHERE bukrs = @is_key-bukrs
       AND anln1 = @is_key-anln1
       AND anln2 = @is_key-anln2
       AND gjahr = @iv_gjahr.
    ls_anep-lnran = lv_max + 1.

    INSERT ztpatri_anep FROM @ls_anep.

    " --- DEQUEUE ------------------------------------------------------
    CALL FUNCTION 'DEQUEUE_EZPATRIMON_ANLC'
      EXPORTING
        bukrs             = is_key-bukrs
        anln1             = is_key-anln1
        anln2             = is_key-anln2
        afabe             = iv_afabe
        gjahr             = iv_gjahr.
  ENDMETHOD.

  METHOD recalc_year.
    DATA ls_r TYPE ty_plan_result.
    DO 12 TIMES.
      DATA(lv_p) = CONV peraf( sy-index ).
      ls_r = plan_period(
               is_key   = is_key
               iv_afabe = iv_afabe
               iv_gjahr = iv_gjahr
               iv_peraf = lv_p ).
      APPEND ls_r TO rt_results.
    ENDDO.
  ENDMETHOD.

  METHOD load_method.
    DATA ls_t090 TYPE ztpatri_t090.

    SELECT SINGLE * FROM ztpatri_t090
      WHERE afasl = @iv_afasl
      INTO  @ls_t090.
    IF sy-subrc <> 0.
      RAISE EXCEPTION TYPE zcx_patrimon
        EXPORTING textid = zcx_patrimon=>customizing_missing
                  afasl  = iv_afasl.
    ENDIF.

    CASE ls_t090-meth_ord.
      WHEN 'LINR' OR 'LINK'.
        ro_method = NEW zcl_patrimon_dm_linear( ).
      WHEN 'DG10' OR 'DG20' OR 'DG25' OR 'DG30' OR 'DG40' OR 'DG50'.
        ro_method = NEW zcl_patrimon_dm_declbal(
                          iv_factor  = ls_t090-db_factor
                          iv_max_pct = ls_t090-db_max_pct
                          iv_min_pct = ls_t090-db_min_pct ).
      WHEN 'SOYD'.
        ro_method = NEW zcl_patrimon_dm_soyd( ).
      WHEN 'UOP'.
        ro_method = NEW zcl_patrimon_dm_uop( ).
      WHEN OTHERS.
        RAISE EXCEPTION TYPE zcx_patrimon
          EXPORTING textid = zcx_patrimon=>customizing_missing
                    afasl  = iv_afasl.
    ENDCASE.
  ENDMETHOD.

  METHOD load_anla.
    SELECT SINGLE * FROM ztpatri_anla
      WHERE bukrs = @is_key-bukrs
        AND anln1 = @is_key-anln1
        AND anln2 = @is_key-anln2
      INTO  @rs_anla.
    IF sy-subrc <> 0.
      RAISE EXCEPTION TYPE zcx_patrimon
        EXPORTING textid = zcx_patrimon=>asset_not_found
                  bukrs  = is_key-bukrs
                  anln1  = is_key-anln1
                  anln2  = is_key-anln2.
    ENDIF.
  ENDMETHOD.

  METHOD load_anlb.
    SELECT SINGLE * FROM ztpatri_anlb
      WHERE bukrs = @is_key-bukrs
        AND anln1 = @is_key-anln1
        AND anln2 = @is_key-anln2
        AND afabe = @iv_afabe
      INTO  @rs_anlb.
    IF sy-subrc <> 0.
      RAISE EXCEPTION TYPE zcx_patrimon
        EXPORTING textid = zcx_patrimon=>area_inactive
                  afabe  = iv_afabe.
    ENDIF.
  ENDMETHOD.

  METHOD load_anlc.
    SELECT SINGLE * FROM ztpatri_anlc
      WHERE bukrs = @is_key-bukrs
        AND anln1 = @is_key-anln1
        AND anln2 = @is_key-anln2
        AND afabe = @iv_afabe
        AND gjahr = @iv_gjahr
      INTO  @rs_anlc.
    " no record yet -> first year of life, all values are zero
    IF sy-subrc <> 0.
      CLEAR rs_anlc.
      rs_anlc-bukrs = is_key-bukrs.
      rs_anlc-anln1 = is_key-anln1.
      rs_anlc-anln2 = is_key-anln2.
      rs_anlc-afabe = iv_afabe.
      rs_anlc-gjahr = iv_gjahr.
    ENDIF.
  ENDMETHOD.

  METHOD resolve_period_ctrl.
    DATA ls_t090 TYPE ztpatri_t090.
    SELECT SINGLE meth_per FROM ztpatri_t090
      WHERE afasl = @iv_afasl
      INTO  @ls_t090-meth_per.
    CASE ls_t090-meth_per.
      WHEN '001'. rv_rule = pc_pro_rata.
      WHEN '002'. rv_rule = pc_half_month.
      WHEN '003'. rv_rule = pc_first_of_period.
      WHEN '004'. rv_rule = pc_first_of_year.
      WHEN '005'. rv_rule = pc_mid_year.
      WHEN '006'. rv_rule = pc_mid_quarter.
      WHEN '007'. rv_rule = pc_next_month.
      WHEN OTHERS.
        rv_rule = pc_pro_rata.
    ENDCASE.
  ENDMETHOD.

  METHOD day_factor.
    DATA(lv_rule) = resolve_period_ctrl( iv_afasl ).
    rv = zcl_patrimon_period_ctrl=>factor(
           iv_rule       = lv_rule
           iv_value_date = is_anla-aktiv
           iv_gjahr      = iv_gjahr
           iv_period     = iv_peraf ).
  ENDMETHOD.

  METHOD sum_acquisitions_ytd.
    SELECT SUM( anbtr ) FROM ztpatri_anep
      WHERE bukrs = @is_key-bukrs
        AND anln1 = @is_key-anln1
        AND anln2 = @is_key-anln2
        AND gjahr = @iv_gjahr
        AND afabe = @iv_afabe
        AND bwasl LIKE '1%'        " 1xx = acquisition transaction types
        AND xrev <> 'X'
      INTO @rv_amt.
  ENDMETHOD.

ENDCLASS.
