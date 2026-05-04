CLASS zcl_patrimon_gl_post DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

* Posts asset transactions to the General Ledger via the standard
* SAP BAPI BAPI_ACC_DOCUMENT_POST.
*
* Account-determination rules (T095) map (chart_of_accounts, ktogr,
* transaction-type-group) to the GL accounts to be debited / credited.
*
* For periodic depreciation (transaction type 640) the entry is:
*
*     Dr  Depreciation expense          (P&L)
*       Cr  Accumulated depreciation    (B/S, contra-asset)
*
* For acquisitions (1xx) the entry is the inverse against the APC
* account; for retirements (2xx) it reverses both APC and accumulated
* depreciation and books gain/loss as the residual.

  PUBLIC SECTION.

    INCLUDE TYPE zpatrimon_types.

    TYPES: BEGIN OF ty_post_request,
             bukrs    TYPE bukrs,
             anln1    TYPE anln1,
             anln2    TYPE anln2,
             afabe    TYPE afabe,
             gjahr    TYPE gjahr,
             peraf    TYPE peraf,
             bwasl    TYPE c LENGTH 3,
             bzdat    TYPE dats,
             budat    TYPE dats,
             amount   TYPE curr15,
             waers    TYPE waers,
             text     TYPE c LENGTH 50,
           END OF ty_post_request.

    METHODS post
      IMPORTING is_req TYPE ty_post_request
      RETURNING VALUE(rv_belnr) TYPE belnr
      RAISING   zcx_patrimon.

  PRIVATE SECTION.

    METHODS resolve_accounts
      IMPORTING iv_ktogr   TYPE c
                iv_bwasl   TYPE c
      EXPORTING ev_dr_acct TYPE c
                ev_cr_acct TYPE c
      RAISING   zcx_patrimon.

    METHODS sign_for_txn
      IMPORTING iv_bwasl TYPE c
      RETURNING VALUE(rv_sign) TYPE i.

ENDCLASS.

CLASS zcl_patrimon_gl_post IMPLEMENTATION.

  METHOD post.
    DATA ls_anla TYPE ztpatri_anla.
    DATA ls_doc_header  TYPE bapiache09.
    DATA lt_accountgl   TYPE STANDARD TABLE OF bapiacgl09.
    DATA lt_currency    TYPE STANDARD TABLE OF bapiaccr09.
    DATA lt_return      TYPE STANDARD TABLE OF bapiret2.
    DATA lv_dr          TYPE c LENGTH 10.
    DATA lv_cr          TYPE c LENGTH 10.
    DATA lv_amt         TYPE curr15.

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

    resolve_accounts(
      EXPORTING iv_ktogr   = ls_anla-ktogr
                iv_bwasl   = is_req-bwasl
      IMPORTING ev_dr_acct = lv_dr
                ev_cr_acct = lv_cr ).

    " sign convention: depreciation & retirements are positive amounts
    " booked as Dr expense / Cr accum-depr (i.e. credit the contra acct
    " on the asset side).  Acquisitions reverse the sign.
    lv_amt = is_req-amount * sign_for_txn( is_req-bwasl ).

    ls_doc_header-username   = sy-uname.
    ls_doc_header-comp_code  = is_req-bukrs.
    ls_doc_header-doc_date   = is_req-budat.
    ls_doc_header-pstng_date = is_req-budat.
    ls_doc_header-doc_type   = 'AA'.
    ls_doc_header-fis_period = is_req-peraf.
    ls_doc_header-header_txt = is_req-text.

    " --- DR line ------------------------------------------------------
    APPEND VALUE bapiacgl09(
      itemno_acc = 1
      gl_account = lv_dr
      comp_code  = is_req-bukrs
      fisc_year  = is_req-gjahr
      fis_period = is_req-peraf
      item_text  = is_req-text
    ) TO lt_accountgl.

    APPEND VALUE bapiaccr09(
      itemno_acc = 1
      currency   = is_req-waers
      amt_doccur = lv_amt
    ) TO lt_currency.

    " --- CR line (sign-flipped) --------------------------------------
    APPEND VALUE bapiacgl09(
      itemno_acc = 2
      gl_account = lv_cr
      comp_code  = is_req-bukrs
      fisc_year  = is_req-gjahr
      fis_period = is_req-peraf
      item_text  = is_req-text
    ) TO lt_accountgl.

    APPEND VALUE bapiaccr09(
      itemno_acc = 2
      currency   = is_req-waers
      amt_doccur = lv_amt * -1
    ) TO lt_currency.

    CALL FUNCTION 'BAPI_ACC_DOCUMENT_POST'
      EXPORTING
        documentheader = ls_doc_header
      IMPORTING
        obj_key        = rv_belnr
      TABLES
        accountgl      = lt_accountgl
        currencyamount = lt_currency
        return         = lt_return.

    LOOP AT lt_return TRANSPORTING NO FIELDS WHERE type = 'E' OR type = 'A'.
      EXIT.
    ENDLOOP.
    IF sy-subrc = 0.
      " posting failed: roll back and raise
      CALL FUNCTION 'BAPI_TRANSACTION_ROLLBACK'.
      RAISE EXCEPTION TYPE zcx_patrimon
        EXPORTING textid = zcx_patrimon=>posting_locked
                  bukrs  = is_req-bukrs
                  gjahr  = is_req-gjahr
                  peraf  = is_req-peraf.
    ENDIF.

    CALL FUNCTION 'BAPI_TRANSACTION_COMMIT'
      EXPORTING wait = abap_true.
  ENDMETHOD.

  METHOD resolve_accounts.
* Looks up the chart-of-accounts assignment (mirrors T095).
*   - depreciation key (640):     Dr P&L expense, Cr accumulated depr
*   - acquisition (1xx):          Dr APC asset,   Cr clearing/vendor
*   - retirement (2xx):           Dr clearing,    Cr APC asset
*   - write-up (7xx):             Dr accum depr,  Cr P&L credit

    DATA lv_grp TYPE c LENGTH 1.
    lv_grp = iv_bwasl(1).

    " NB: dynamic SQL is required because the configuration table is
    " indirectly addressed by chart-of-accounts (resolved above).
    DATA(lv_where) =
      |KTOGR = '{ iv_ktogr }' AND BWGRP = '{ lv_grp }'|.

    DATA: lv_dr TYPE c LENGTH 10,
          lv_cr TYPE c LENGTH 10.

    SELECT SINGLE dr_acct, cr_acct FROM ztpatri_t095
      WHERE (lv_where)
      INTO  (@lv_dr, @lv_cr).

    IF sy-subrc <> 0.
      RAISE EXCEPTION TYPE zcx_patrimon
        EXPORTING textid = zcx_patrimon=>customizing_missing.
    ENDIF.

    ev_dr_acct = lv_dr.
    ev_cr_acct = lv_cr.
  ENDMETHOD.

  METHOD sign_for_txn.
    DATA(lv_g) = iv_bwasl(1).
    CASE lv_g.
      WHEN '1'. rv_sign = -1.       " acquisition: APC up, sign reversed
      WHEN '2'. rv_sign = 1.        " retirement
      WHEN '6'. rv_sign = 1.        " ordinary depr
      WHEN '7'. rv_sign = 1.        " write-up
      WHEN OTHERS. rv_sign = 1.
    ENDCASE.
  ENDMETHOD.

ENDCLASS.
