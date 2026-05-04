*&---------------------------------------------------------------------*
*& ZTPATRI_RUN_CKPT - Period-end depreciation run checkpoint
*&---------------------------------------------------------------------*

@EndUserText.label : 'Patrimon - Depreciation Run Checkpoint'
@AbapCatalog.tableCategory : #TRANSPARENT
@AbapCatalog.deliveryClass : #A

define table ztpatri_run_ckpt {
  key client    : mandt    not null;
  key bukrs     : bukrs_d  not null;
  key gjahr     : gjahr_d  not null;
  key peraf     : peraf_d  not null;
  key run_id    : abap.char(20) not null;

  status        : abap.char(1);          " R=running, C=committed, A=aborted
  last_anln1    : abap.char(12);
  last_anln2    : abap.char(4);
  cnt_total     : abap.int4;
  cnt_done      : abap.int4;
  cnt_error     : abap.int4;
  start_ts      : abap.utclong;
  end_ts        : abap.utclong;
  user_id       : abap.char(12);
}
