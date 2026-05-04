CLASS zcl_patrimon_audit DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

* Append-only audit log.  Every state-changing API in patrimon writes
* one entry here so that an external SOX / IFRS auditor can reconstruct
* the timeline of master-data and value changes.

  PUBLIC SECTION.
    CLASS-METHODS log
      IMPORTING iv_object TYPE c
                iv_action TYPE c
                iv_key    TYPE c
                iv_old    TYPE any  OPTIONAL
                iv_new    TYPE any  OPTIONAL
                iv_user   TYPE syuname DEFAULT sy-uname
                iv_when   TYPE timestampl DEFAULT 0
                iv_reason TYPE c     OPTIONAL.

    CLASS-METHODS verify_chain
      IMPORTING iv_from   TYPE dats
                iv_to     TYPE dats
      RETURNING VALUE(rv_ok) TYPE abap_bool.

  PRIVATE SECTION.
    CLASS-METHODS hash_row
      IMPORTING iv_payload TYPE string
                iv_prev    TYPE c
      RETURNING VALUE(rv)  TYPE c LENGTH 64.

ENDCLASS.

CLASS zcl_patrimon_audit IMPLEMENTATION.

  METHOD log.
    DATA: ls_row    TYPE ztpatri_audit,
          lv_payld  TYPE string,
          lv_prev   TYPE c LENGTH 64,
          lv_when   TYPE timestampl.

    IF iv_when = 0.
      GET TIME STAMP FIELD lv_when.
    ELSE.
      lv_when = iv_when.
    ENDIF.

    " Hash chain: every entry binds to the previous entry's hash so
    " that the auditor can detect after-the-fact tampering.
    SELECT SINGLE row_hash FROM ztpatri_audit
      ORDER BY ts_utc DESCENDING
      INTO  @lv_prev
      UP TO 1 ROWS.

    lv_payld = |{ iv_object }|{ iv_action }|{ iv_key }|{ iv_user }|{ lv_when }|.

    ls_row-object   = iv_object.
    ls_row-action   = iv_action.
    ls_row-key      = iv_key.
    ls_row-user_id  = iv_user.
    ls_row-ts_utc   = lv_when.
    ls_row-reason   = iv_reason.
    ls_row-prev_hash = lv_prev.
    ls_row-row_hash  = hash_row( iv_payload = lv_payld iv_prev = lv_prev ).

    INSERT ztpatri_audit FROM @ls_row.
  ENDMETHOD.

  METHOD verify_chain.
    DATA: lt_rows  TYPE STANDARD TABLE OF ztpatri_audit,
          lv_prev  TYPE c LENGTH 64,
          lv_payld TYPE string,
          lv_calc  TYPE c LENGTH 64.

    SELECT * FROM ztpatri_audit
      WHERE ts_utc >= @iv_from
        AND ts_utc <= @iv_to
      ORDER BY ts_utc
      INTO TABLE @lt_rows.

    rv_ok = abap_true.
    LOOP AT lt_rows ASSIGNING FIELD-SYMBOL(<r>).
      lv_payld = |{ <r>-object }|{ <r>-action }|{ <r>-key }|{ <r>-user_id }|{ <r>-ts_utc }|.
      lv_calc  = hash_row( iv_payload = lv_payld iv_prev = lv_prev ).
      IF lv_calc <> <r>-row_hash.
        rv_ok = abap_false.
        EXIT.
      ENDIF.
      lv_prev = <r>-row_hash.
    ENDLOOP.
  ENDMETHOD.

  METHOD hash_row.
    DATA(lo_hash) = cl_abap_hmac=>get_instance(
      if_algorithm = 'SHA256'
      if_key       = iv_prev ).
    lo_hash->update( if_data = iv_payload ).
    rv = lo_hash->digest( ).
  ENDMETHOD.

ENDCLASS.
