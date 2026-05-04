*&---------------------------------------------------------------------*
*& ZTPATRI_ANLB - Depreciation-area parameters per asset
*& One row per (asset, area). Mirrors SAP ANLB.
*&---------------------------------------------------------------------*

@EndUserText.label : 'Patrimon - Asset Depreciation Area'
@AbapCatalog.tableCategory : #TRANSPARENT
@AbapCatalog.deliveryClass : #A

define table ztpatri_anlb {
  key client    : mandt    not null;
  key bukrs     : bukrs_d  not null;
  key anln1     : anln1_d  not null;
  key anln2     : anln2_d  not null;
  key afabe     : afabe_d  not null;     " 01=book, 15=tax, 30=group, etc.

  afasl         : abap.char(4);          " depreciation key (LINR, DG20, ...)
  ndjar         : abap.numc(3);          " useful life years (area-specific)
  ndper         : abap.numc(3);          " useful life periods
  perfy         : abap.numc(3);          " expired useful life - years
  perfp         : abap.numc(3);          " expired useful life - periods

  prozs         : abap.dec(7,4);         " percentage rate (declining bal.)
  schrw         : abap.curr(15,2);       " area-specific scrap value
  schrp         : abap.dec(5,2);         " scrap percentage

  afabg         : abap.dats;             " depreciation start date
  xafbe         : abap.char(1);          " 'X' = area is active
  xnegm         : abap.char(1);          " 'X' = negative values allowed
}
