*&---------------------------------------------------------------------*
*& Data Dictionary: ZTPATRI_ANLA - Asset master record (header)
*&
*& Mirrors SAP standard table ANLA but with a leaner column set tailored
*& to the patrimon sub-ledger. One row per (BUKRS, ANLN1, ANLN2).
*&---------------------------------------------------------------------*

@EndUserText.label : 'Patrimon - Asset Master (Header)'
@AbapCatalog.tableCategory : #TRANSPARENT
@AbapCatalog.deliveryClass : #A
@AbapCatalog.dataMaintenance : #LIMITED

define table ztpatri_anla {
  key client       : mandt           not null;
  key bukrs        : bukrs_d         not null;
  key anln1        : anln1_d         not null;
  key anln2        : anln2_d         not null;

  txt50            : abap.char(50);                  " short text
  anlkl            : abap.char(8);                   " asset class
  ktogr            : abap.char(8);                   " account determination
  aktiv            : abap.dats;                      " capitalization date
  zugdt            : abap.dats;                      " first acquisition date
  deakt            : abap.dats;                      " deactivation date
  ndjar            : abap.numc(3);                   " useful life - years
  ndper            : abap.numc(3);                   " useful life - periods
                                                     " (ndjar*12 + ndper)
  schrw            : abap.curr(15,2);                " scrap value
  waers            : waers_d         not null;
  ord41            : abap.char(4);                   " evaluation group 1
  ord42            : abap.char(4);                   " evaluation group 2
  herkft           : abap.char(10);                  " origin / vendor
  invnr            : abap.char(25);                  " inventory number

  // audit
  ernam            : abap.char(12);                  " created by
  erdat            : abap.dats;                      " created on
  aenam            : abap.char(12);                  " last changed by
  aedat            : abap.dats;                      " last changed on
}
