*&---------------------------------------------------------------------*
*& ZTPATRI_ANLC - Yearly cumulative values per (asset, area, fiscal year)
*&---------------------------------------------------------------------*

@EndUserText.label : 'Patrimon - Asset Values per Year'
@AbapCatalog.tableCategory : #TRANSPARENT
@AbapCatalog.deliveryClass : #A

define table ztpatri_anlc {
  key client   : mandt    not null;
  key bukrs    : bukrs_d  not null;
  key anln1    : anln1_d  not null;
  key anln2    : anln2_d  not null;
  key afabe    : afabe_d  not null;
  key gjahr    : gjahr_d  not null;

  // APC = Acquisition & Production Costs
  kansw        : abap.curr(15,2);    " APC opening balance
  answl        : abap.curr(15,2);    " APC transactions YTD
  // accumulated depreciation
  knafa        : abap.curr(15,2);    " ord. depr. opening balance
  nafag        : abap.curr(15,2);    " ord. depr. posted YTD
  nafap        : abap.curr(15,2);    " ord. depr. planned YTD
  // special / unplanned depreciation
  ksafa        : abap.curr(15,2);    " sp. depr. opening balance
  safag        : abap.curr(15,2);    " sp. depr. posted YTD
  // write-ups
  kaufw        : abap.curr(15,2);    " write-up opening balance
  aufwg        : abap.curr(15,2);    " write-up posted YTD
  // currency
  waers        : waers_d  not null;
}
