REPORT zpatrimon_rabest_alv01.

*&---------------------------------------------------------------------*
*& ZPATRIMON_RABEST_ALV01
*& Asset history sheet (Anlagengitter): one row per asset/area showing
*& APC opening, additions, retirements, transfers and depreciation
*& movements for the requested fiscal year.
*&---------------------------------------------------------------------*

TYPES:
  BEGIN OF ty_row,
    bukrs     TYPE bukrs,
    anln1     TYPE anln1,
    anln2     TYPE anln2,
    afabe     TYPE afabe,
    txt50     TYPE c LENGTH 50,
    apc_open  TYPE curr15,
    apc_add   TYPE curr15,
    apc_ret   TYPE curr15,
    apc_close TYPE curr15,
    dep_open  TYPE curr15,
    dep_year  TYPE curr15,
    dep_close TYPE curr15,
    nbv_close TYPE curr15,
  END OF ty_row.

PARAMETERS:
  p_bukrs TYPE bukrs   OBLIGATORY,
  p_gjahr TYPE gjahr_d OBLIGATORY,
  p_afabe TYPE afabe_d DEFAULT '01',
  p_class TYPE c LENGTH 8,
  p_filt  TYPE string.        " ad-hoc filter (rarely used)

START-OF-SELECTION.

  DATA lt_rows TYPE STANDARD TABLE OF ty_row.

  DATA(lv_where) =
    |BUKRS = '{ p_bukrs }' AND GJAHR = '{ p_gjahr }' AND AFABE = '{ p_afabe }'|.

  IF p_class IS NOT INITIAL.
    lv_where = lv_where && | AND ANLKL = '{ p_class }'|.
  ENDIF.

  IF p_filt IS NOT INITIAL.
    lv_where = lv_where && | AND { p_filt }|.
  ENDIF.

  SELECT
      a~bukrs, a~anln1, a~anln2, c~afabe, a~txt50,
      c~kansw    AS apc_open,
      c~answl    AS apc_add,
      c~knafa    AS dep_open,
      c~nafag    AS dep_year
    FROM ztpatri_anlc AS c
    INNER JOIN ztpatri_anla AS a
       ON a~bukrs = c~bukrs AND a~anln1 = c~anln1 AND a~anln2 = c~anln2
    WHERE (lv_where)
    INTO  CORRESPONDING FIELDS OF TABLE @lt_rows.

  LOOP AT lt_rows ASSIGNING FIELD-SYMBOL(<r>).
    <r>-apc_close = <r>-apc_open + <r>-apc_add - <r>-apc_ret.
    <r>-dep_close = <r>-dep_open + <r>-dep_year.
    <r>-nbv_close = <r>-apc_close - <r>-dep_close.
  ENDLOOP.

  cl_demo_output=>display( lt_rows ).
