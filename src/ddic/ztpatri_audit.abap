*&---------------------------------------------------------------------*
*& ZTPATRI_AUDIT - append-only hash-chained audit log.
*&---------------------------------------------------------------------*

@EndUserText.label : 'Patrimon - Audit Log'
@AbapCatalog.tableCategory : #TRANSPARENT
@AbapCatalog.deliveryClass : #L         " transactional, never transported

define table ztpatri_audit {
  key client    : mandt          not null;
  key ts_utc    : abap.timestampl not null;
  key seq       : abap.numc(6)   not null;     " disambiguates same ts

  object        : abap.char(20);
  action        : abap.char(20);
  keyx          : abap.char(60);
  user_id       : abap.char(12);
  reason        : abap.char(80);
  prev_hash     : abap.char(64);
  row_hash      : abap.char(64);
}
