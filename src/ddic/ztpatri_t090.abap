*&---------------------------------------------------------------------*
*& ZTPATRI_T090 - Customizing: depreciation keys, period control,
*&                                 declining-balance parameters.
*&---------------------------------------------------------------------*

@EndUserText.label : 'Patrimon - Depreciation Key Definition'
@AbapCatalog.tableCategory : #TRANSPARENT
@AbapCatalog.deliveryClass : #C       " customizing

define table ztpatri_t090 {
  key client     : mandt   not null;
  key afasl      : abap.char(4) not null;   " key, e.g. LINR / DG20

  txt40          : abap.char(40);
  meth_ord       : abap.char(4);            " method: ord depreciation
  meth_per       : abap.char(4);            " period control method
  meth_mul       : abap.char(4);            " multi-level method
  meth_chg       : abap.char(4);            " changeover method

  // declining-balance multiplier and ceiling
  db_factor      : abap.dec(5,2);           " e.g. 2.00 for double-decl.
  db_max_pct     : abap.dec(5,2);           " hard cap on annual %
  db_min_pct     : abap.dec(5,2);           " floor (after switchover)

  // changeover trigger
  // 1 = changeover when SL > DB
  // 2 = changeover at given period of useful life
  // 3 = changeover after specific number of years
  chg_trigger    : abap.numc(1);
  chg_year       : abap.numc(3);
}
