CLASS zcx_patrimon DEFINITION
  PUBLIC
  INHERITING FROM cx_static_check
  CREATE PUBLIC.

  PUBLIC SECTION.

    INTERFACES if_t100_dyn_msg.
    INTERFACES if_t100_message.

    CONSTANTS:
      BEGIN OF asset_not_found,
        msgid TYPE symsgid VALUE 'ZPATRIMON',
        msgno TYPE symsgno VALUE '001',
        attr1 TYPE scx_attrname VALUE 'BUKRS',
        attr2 TYPE scx_attrname VALUE 'ANLN1',
        attr3 TYPE scx_attrname VALUE 'ANLN2',
        attr4 TYPE scx_attrname VALUE '',
      END OF asset_not_found,
      BEGIN OF area_inactive,
        msgid TYPE symsgid VALUE 'ZPATRIMON',
        msgno TYPE symsgno VALUE '002',
        attr1 TYPE scx_attrname VALUE 'AFABE',
        attr2 TYPE scx_attrname VALUE '',
        attr3 TYPE scx_attrname VALUE '',
        attr4 TYPE scx_attrname VALUE '',
      END OF area_inactive,
      BEGIN OF posting_locked,
        msgid TYPE symsgid VALUE 'ZPATRIMON',
        msgno TYPE symsgno VALUE '003',
        attr1 TYPE scx_attrname VALUE 'BUKRS',
        attr2 TYPE scx_attrname VALUE 'GJAHR',
        attr3 TYPE scx_attrname VALUE 'PERAF',
        attr4 TYPE scx_attrname VALUE '',
      END OF posting_locked,
      BEGIN OF arithmetic_overflow,
        msgid TYPE symsgid VALUE 'ZPATRIMON',
        msgno TYPE symsgno VALUE '004',
        attr1 TYPE scx_attrname VALUE '',
        attr2 TYPE scx_attrname VALUE '',
        attr3 TYPE scx_attrname VALUE '',
        attr4 TYPE scx_attrname VALUE '',
      END OF arithmetic_overflow,
      BEGIN OF customizing_missing,
        msgid TYPE symsgid VALUE 'ZPATRIMON',
        msgno TYPE symsgno VALUE '005',
        attr1 TYPE scx_attrname VALUE 'AFASL',
        attr2 TYPE scx_attrname VALUE '',
        attr3 TYPE scx_attrname VALUE '',
        attr4 TYPE scx_attrname VALUE '',
      END OF customizing_missing.

    DATA bukrs TYPE bukrs.
    DATA anln1 TYPE anln1.
    DATA anln2 TYPE anln2.
    DATA afabe TYPE afabe.
    DATA gjahr TYPE gjahr.
    DATA peraf TYPE peraf.
    DATA afasl TYPE c LENGTH 4.

    METHODS constructor
      IMPORTING textid   LIKE if_t100_message=>t100key OPTIONAL
                previous LIKE previous OPTIONAL
                bukrs    TYPE bukrs OPTIONAL
                anln1    TYPE anln1 OPTIONAL
                anln2    TYPE anln2 OPTIONAL
                afabe    TYPE afabe OPTIONAL
                gjahr    TYPE gjahr OPTIONAL
                peraf    TYPE peraf OPTIONAL
                afasl    TYPE c     OPTIONAL.

ENDCLASS.

CLASS zcx_patrimon IMPLEMENTATION.

  METHOD constructor ##ADT_SUPPRESS_GENERATION.
    super->constructor( previous = previous ).
    me->bukrs = bukrs.
    me->anln1 = anln1.
    me->anln2 = anln2.
    me->afabe = afabe.
    me->gjahr = gjahr.
    me->peraf = peraf.
    me->afasl = afasl.
    CLEAR me->textid.
    IF textid IS INITIAL.
      if_t100_message~t100key = if_t100_message=>default_textid.
    ELSE.
      if_t100_message~t100key = textid.
    ENDIF.
  ENDMETHOD.

ENDCLASS.
