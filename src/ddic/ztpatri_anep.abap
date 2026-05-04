*&---------------------------------------------------------------------*
*& ZTPATRI_ANEP - Asset line items (one row per posted transaction)
*&---------------------------------------------------------------------*

@EndUserText.label : 'Patrimon - Asset Line Items'
@AbapCatalog.tableCategory : #TRANSPARENT
@AbapCatalog.deliveryClass : #A

define table ztpatri_anep {
  key client   : mandt    not null;
  key bukrs    : bukrs_d  not null;
  key anln1    : anln1_d  not null;
  key anln2    : anln2_d  not null;
  key gjahr    : gjahr_d  not null;
  key lnran    : abap.numc(5) not null;  " line-item number within year

  afabe        : afabe_d;                " area (00 = APC area-independent)
  bzdat        : abap.dats;              " asset value date
  budat        : abap.dats;              " posting date
  bldat        : abap.dats;              " document date
  belnr        : abap.char(10);          " FI document number
  buzei        : abap.numc(3);           " FI line item
  bwasl        : abap.char(3);           " transaction type (100, 200, ...)
  anbtr        : abap.curr(15,2);        " transaction amount
  waers        : waers_d  not null;
  menge        : abap.quan(13,3);        " quantity (UoP)
  meins        : abap.unit(3);           " unit
  xrev         : abap.char(1);           " 'X' = reversed
  storn_belnr  : abap.char(10);          " reversed by document
  ernam        : abap.char(12);
  erdat        : abap.dats;
  ertim        : abap.tims;
}
