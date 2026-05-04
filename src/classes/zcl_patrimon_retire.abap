CLASS zcl_patrimon_retire DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

* Asset retirement: full or partial, with or without revenue.
*
*   Net book value at the retirement date is computed as
*       NBV = APC - accumulated_depreciation
*   For partial retirements the proportion is APC-based:
*       proportion = retired_apc / current_apc
*   and accumulated depreciation is reduced by the same proportion.
*
* Gain/loss = revenue - NBV   (positive = gain, negative = loss)

  PUBLIC SECTION.
    INCLUDE TYPE zpatrimon_types.

    TYPES: BEGIN OF ty_retire_request,
             bukrs       TYPE bukrs,
             anln1       TYPE anln1,
             anln2       TYPE anln2,
             bzdat       TYPE dats,
             budat       TYPE dats,
             retired_apc TYPE curr15,    " 0 -> full retirement
             revenue     TYPE curr15,
             waers       TYPE waers,
             text        TYPE c LENGTH 50,
           END OF ty_retire_request,

           BEGIN OF ty_retire_result,
             belnr       TYPE belnr,
             retired_apc TYPE curr15,
             retired_dep TYPE curr15,
             nbv         TYPE curr15,
             gain_loss   TYPE curr15,
           END OF ty_retire_result.

    METHODS execute
      IMPORTING is_req TYPE ty_retire_request
      RETURNING VALUE(rs_result) TYPE ty_retire_result
      RAISING   zcx_patrimon.

ENDCLASS.

CLASS zcl_patrimon_retire IMPLEMENTATION.

  METHOD execute.
    DATA ls_anla TYPE ztpatri_anla.
    DATA ls_anlc TYPE ztpatri_anlc.
    DATA lv_year TYPE gjahr.
    DATA lv_prop TYPE pct5.

    lv_year = is_req-budat(4).

    SELECT SINGLE * FROM ztpatri_anla
      WHERE bukrs = @is_req-bukrs
        AND anln1 = @is_req-anln1
        AND anln2 = @is_req-anln2
      INTO  @ls_anla.
    IF sy-subrc <> 0.
      RAISE EXCEPTION TYPE zcx_patrimon
        EXPORTING textid = zcx_patrimon=>asset_not_found
                  bukrs  = is_req-bukrs
                  anln1  = is_req-anln1
                  anln2  = is_req-anln2.
    ENDIF.

    SELECT SINGLE * FROM ztpatri_anlc
      WHERE bukrs = @is_req-bukrs
        AND anln1 = @is_req-anln1
        AND anln2 = @is_req-anln2
        AND afabe = '01'
        AND gjahr = @lv_year
      INTO  @ls_anlc.

    DATA lv_apc_now TYPE curr15.
    DATA lv_dep_now TYPE curr15.
    lv_apc_now = ls_anlc-kansw + ls_anlc-answl.
    lv_dep_now = ls_anlc-knafa + ls_anlc-nafag.

    " full or partial?
    IF is_req-retired_apc = 0 OR is_req-retired_apc = lv_apc_now.
      rs_result-retired_apc = lv_apc_now.
      rs_result-retired_dep = lv_dep_now.
    ELSE.
      lv_prop = is_req-retired_apc / lv_apc_now.
      rs_result-retired_apc = is_req-retired_apc.
      rs_result-retired_dep = lv_dep_now * lv_prop.
    ENDIF.

    rs_result-nbv = rs_result-retired_apc - rs_result-retired_dep.
    rs_result-gain_loss = is_req-revenue - rs_result-nbv.

    " update ANLC
    UPDATE ztpatri_anlc
       SET answl = answl - @rs_result-retired_apc,
           nafag = nafag - @rs_result-retired_dep
     WHERE bukrs = @is_req-bukrs
       AND anln1 = @is_req-anln1
       AND anln2 = @is_req-anln2
       AND afabe = '01'
       AND gjahr = @lv_year.

    " for full retirement, deactivate the asset
    IF is_req-retired_apc = 0 OR is_req-retired_apc = lv_apc_now.
      UPDATE ztpatri_anla
         SET deakt = @is_req-bzdat,
             aenam = @sy-uname,
             aedat = @sy-datum
       WHERE bukrs = @is_req-bukrs
         AND anln1 = @is_req-anln1
         AND anln2 = @is_req-anln2.
    ENDIF.

    " GL: book retirement (transaction type 200)
    DATA(lo_gl) = NEW zcl_patrimon_gl_post( ).
    rs_result-belnr = lo_gl->post(
      VALUE #(
        bukrs  = is_req-bukrs
        anln1  = is_req-anln1
        anln2  = is_req-anln2
        afabe  = '01'
        gjahr  = lv_year
        peraf  = is_req-budat+4(2)
        bwasl  = '200'
        bzdat  = is_req-bzdat
        budat  = is_req-budat
        amount = rs_result-retired_apc
        waers  = is_req-waers
        text   = is_req-text ) ).
  ENDMETHOD.

ENDCLASS.
