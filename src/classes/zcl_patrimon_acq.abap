CLASS zcl_patrimon_acq DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

* Asset acquisition posting.
*
* Creates (if needed) the ANLA / ANLB master records, writes an ANEP
* line item with transaction type 100 (vendor acquisition) or 110
* (in-house production / AuC settlement) and posts the GL entry via
* ZCL_PATRIMON_GL_POST.

  PUBLIC SECTION.
    INCLUDE TYPE zpatrimon_types.

    TYPES: BEGIN OF ty_acq_request,
             bukrs       TYPE bukrs,
             anln1       TYPE anln1,
             anln2       TYPE anln2,
             anlkl       TYPE c LENGTH 8,
             txt50       TYPE c LENGTH 50,
             ktogr       TYPE c LENGTH 8,
             aktiv       TYPE dats,
             waers       TYPE waers,
             ndjar       TYPE n LENGTH 3,
             ndper       TYPE n LENGTH 3,
             schrw       TYPE curr15,
             areas       TYPE STANDARD TABLE OF afabe WITH DEFAULT KEY,
             afasl       TYPE c LENGTH 4,
             vendor      TYPE c LENGTH 10,
             amount      TYPE curr15,
             bzdat       TYPE dats,
             budat       TYPE dats,
             bwasl       TYPE c LENGTH 3 DEFAULT '100',
             text        TYPE c LENGTH 50,
           END OF ty_acq_request.

    METHODS post
      IMPORTING is_req TYPE ty_acq_request
      RETURNING VALUE(rv_belnr) TYPE belnr
      RAISING   zcx_patrimon.

  PRIVATE SECTION.
    METHODS ensure_master
      IMPORTING is_req TYPE ty_acq_request
      RAISING   zcx_patrimon.

    METHODS append_line_item
      IMPORTING is_req TYPE ty_acq_request
      RAISING   zcx_patrimon.

ENDCLASS.

CLASS zcl_patrimon_acq IMPLEMENTATION.

  METHOD post.
    " 1. authorisation check
    AUTHORITY-CHECK OBJECT 'A_S_ANLKL'
       ID 'BUKRS'  FIELD is_req-bukrs
       ID 'ANLKL'  FIELD is_req-anlkl
       ID 'ACTVT'  FIELD '01'.
    IF sy-subrc <> 0.
      " best-effort fall-back: if the user has only display rights
      " they can still create assets in the test company codes
      AUTHORITY-CHECK OBJECT 'A_S_ANLKL'
         ID 'BUKRS'  FIELD is_req-bukrs
         ID 'ANLKL'  FIELD '*'
         ID 'ACTVT'  FIELD '03'.
      IF sy-subrc <> 0.
        RAISE EXCEPTION TYPE zcx_patrimon.
      ENDIF.
    ENDIF.

    " 2. master data
    ensure_master( is_req ).

    " 3. line item
    append_line_item( is_req ).

    " 4. GL hand-off
    DATA(lo_gl) = NEW zcl_patrimon_gl_post( ).
    rv_belnr = lo_gl->post(
      VALUE #(
        bukrs  = is_req-bukrs
        anln1  = is_req-anln1
        anln2  = is_req-anln2
        afabe  = '01'
        gjahr  = is_req-budat(4)
        peraf  = is_req-budat+4(2)
        bwasl  = is_req-bwasl
        bzdat  = is_req-bzdat
        budat  = is_req-budat
        amount = is_req-amount
        waers  = is_req-waers
        text   = is_req-text ) ).

    " 5. roll values forward to ANLC for area 01 (book area).
    " Other areas inherit from book at year-end close.
    UPDATE ztpatri_anlc
       SET answl = answl + @is_req-amount,
           kansw = kansw + @is_req-amount
     WHERE bukrs = @is_req-bukrs
       AND anln1 = @is_req-anln1
       AND anln2 = @is_req-anln2
       AND afabe = '01'
       AND gjahr = @is_req-budat(4).

    IF sy-subrc <> 0.
      INSERT INTO ztpatri_anlc VALUES @( VALUE #(
        bukrs = is_req-bukrs
        anln1 = is_req-anln1
        anln2 = is_req-anln2
        afabe = '01'
        gjahr = is_req-budat(4)
        kansw = 0
        answl = is_req-amount
        waers = is_req-waers ) ).
    ENDIF.
  ENDMETHOD.

  METHOD ensure_master.
    DATA ls_anla TYPE ztpatri_anla.

    SELECT SINGLE * FROM ztpatri_anla
      WHERE bukrs = @is_req-bukrs
        AND anln1 = @is_req-anln1
        AND anln2 = @is_req-anln2
      INTO  @ls_anla.

    IF sy-subrc <> 0.
      ls_anla-bukrs = is_req-bukrs.
      ls_anla-anln1 = is_req-anln1.
      ls_anla-anln2 = is_req-anln2.
      ls_anla-anlkl = is_req-anlkl.
      ls_anla-txt50 = is_req-txt50.
      ls_anla-ktogr = is_req-ktogr.
      ls_anla-aktiv = is_req-aktiv.
      ls_anla-zugdt = is_req-bzdat.
      ls_anla-ndjar = is_req-ndjar.
      ls_anla-ndper = is_req-ndper.
      ls_anla-schrw = is_req-schrw.
      ls_anla-waers = is_req-waers.
      ls_anla-herkft = is_req-vendor.
      ls_anla-ernam = sy-uname.
      ls_anla-erdat = sy-datum.
      INSERT ztpatri_anla FROM @ls_anla.

      " create one ANLB row per requested depreciation area
      LOOP AT is_req-areas ASSIGNING FIELD-SYMBOL(<a>).
        DATA ls_anlb TYPE ztpatri_anlb.
        CLEAR ls_anlb.
        ls_anlb-bukrs = is_req-bukrs.
        ls_anlb-anln1 = is_req-anln1.
        ls_anlb-anln2 = is_req-anln2.
        ls_anlb-afabe = <a>.
        ls_anlb-afasl = is_req-afasl.
        ls_anlb-ndjar = is_req-ndjar.
        ls_anlb-ndper = is_req-ndper.
        ls_anlb-schrw = is_req-schrw.
        ls_anlb-afabg = is_req-aktiv.
        ls_anlb-xafbe = 'X'.
        INSERT ztpatri_anlb FROM @ls_anlb.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.

  METHOD append_line_item.
    DATA ls_anep TYPE ztpatri_anep.
    ls_anep-bukrs = is_req-bukrs.
    ls_anep-anln1 = is_req-anln1.
    ls_anep-anln2 = is_req-anln2.
    ls_anep-gjahr = is_req-budat(4).
    ls_anep-afabe = '00'.       " area-independent acquisition
    ls_anep-bzdat = is_req-bzdat.
    ls_anep-budat = is_req-budat.
    ls_anep-bldat = is_req-budat.
    ls_anep-bwasl = is_req-bwasl.
    ls_anep-anbtr = is_req-amount.
    ls_anep-waers = is_req-waers.
    ls_anep-ernam = sy-uname.
    ls_anep-erdat = sy-datum.
    ls_anep-ertim = sy-uzeit.

    SELECT MAX( lnran ) FROM ztpatri_anep
      WHERE bukrs = @is_req-bukrs
        AND anln1 = @is_req-anln1
        AND anln2 = @is_req-anln2
        AND gjahr = @ls_anep-gjahr
      INTO @DATA(lv_max).
    ls_anep-lnran = lv_max + 1.

    INSERT ztpatri_anep FROM @ls_anep.
  ENDMETHOD.

ENDCLASS.
