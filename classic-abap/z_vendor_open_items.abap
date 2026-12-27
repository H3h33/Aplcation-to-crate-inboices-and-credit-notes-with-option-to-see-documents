*&---------------------------------------------------------------------*
*& Report Z_VENDOR_OPEN_ITEMS
*&---------------------------------------------------------------------*
*& Mini-FBL1N: otwarte pozycje dostawcow (BSIK) z nazwa dostawcy (LFA1)
*& w ALV (CL_SALV_TABLE). Dwuklik na wierszu otwiera dokument w FB03.
*&---------------------------------------------------------------------*
REPORT z_vendor_open_items.

*----------------------------------------------------------------------*
* Typy i dane globalne
*----------------------------------------------------------------------*
TYPES: BEGIN OF open_item,
         bukrs TYPE bsik-bukrs,
         lifnr TYPE bsik-lifnr,
         name1 TYPE lfa1-name1,
         belnr TYPE bsik-belnr,
         gjahr TYPE bsik-gjahr,
         budat TYPE bsik-budat,
         shkzg TYPE bsik-shkzg,                " S = Wn (debet), H = Ma (kredyt)
         wrshb TYPE wrshb,                     " kwota ze znakiem, jak w FBL1N
         waers TYPE bsik-waers,
       END OF open_item.

TYPES: BEGIN OF vendor_name,
         lifnr TYPE lfa1-lifnr,
         name1 TYPE lfa1-name1,
       END OF vendor_name.

DATA vendor_number TYPE lfa1-lifnr.        " wzorzec dla SELECT-OPTIONS
DATA open_items    TYPE STANDARD TABLE OF open_item.
DATA vendor_names  TYPE STANDARD TABLE OF vendor_name.

*----------------------------------------------------------------------*
* Ekran selekcji
*----------------------------------------------------------------------*
PARAMETERS company TYPE bkpf-bukrs OBLIGATORY.
SELECT-OPTIONS vendors FOR vendor_number.

*----------------------------------------------------------------------*
* Klasa obslugi zdarzen ALV - definicja (przed uzyciem w SET HANDLER)
*----------------------------------------------------------------------*
CLASS vendor_item_click_handler DEFINITION.
  PUBLIC SECTION.
    CLASS-METHODS on_double_click
      FOR EVENT double_click OF cl_salv_events_table
      IMPORTING row column.
ENDCLASS.

*----------------------------------------------------------------------*
* Przebieg programu
*----------------------------------------------------------------------*
START-OF-SELECTION.
  PERFORM get_open_items.
  PERFORM set_amount_signs.
  PERFORM add_vendor_names.
  PERFORM display_alv.

*&---------------------------------------------------------------------*
*& Form get_open_items - otwarte pozycje z BSIK
*&---------------------------------------------------------------------*
FORM get_open_items.
  SELECT bukrs lifnr belnr gjahr budat shkzg wrbtr AS wrshb waers
    FROM bsik
    INTO CORRESPONDING FIELDS OF TABLE open_items
    WHERE bukrs = company
      AND lifnr IN vendors.

  IF open_items IS INITIAL.
    MESSAGE 'Brak pozycji otwartych' TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form set_amount_signs - znak kwoty wedlug strony Wn/Ma
*&---------------------------------------------------------------------*
* BSIK przechowuje kwoty bez znaku, a strone ksiegowania w SHKZG.
* Jak w FBL1N: H (np. faktura) na minus, S (np. nota kredytowa) na plus.
FORM set_amount_signs.
  FIELD-SYMBOLS <open_item> TYPE open_item.

  LOOP AT open_items ASSIGNING <open_item> WHERE shkzg = 'H'.
    <open_item>-wrshb = <open_item>-wrshb * -1.
  ENDLOOP.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form add_vendor_names - nazwy dostawcow z LFA1
*&---------------------------------------------------------------------*
FORM add_vendor_names.
  DATA vendor_name_row TYPE vendor_name.
  FIELD-SYMBOLS <open_item> TYPE open_item.

  IF open_items IS NOT INITIAL.
    SELECT lifnr name1
      FROM lfa1
      INTO TABLE vendor_names
      FOR ALL ENTRIES IN open_items
      WHERE lifnr = open_items-lifnr.
  ENDIF.

  SORT vendor_names BY lifnr.

  LOOP AT open_items ASSIGNING <open_item>.
    READ TABLE vendor_names INTO vendor_name_row
      WITH KEY lifnr = <open_item>-lifnr BINARY SEARCH.
    IF sy-subrc = 0.
      <open_item>-name1 = vendor_name_row-name1.
    ENDIF.
  ENDLOOP.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form display_alv - ALV z obsluga dwukliku
*&---------------------------------------------------------------------*
FORM display_alv.
  DATA: alv_table  TYPE REF TO cl_salv_table,
        alv_error  TYPE REF TO cx_salv_msg,
        error_text TYPE string,
        alv_events TYPE REF TO cl_salv_events_table.

  TRY.
      cl_salv_table=>factory(
        IMPORTING r_salv_table = alv_table
        CHANGING  t_table      = open_items ).
    CATCH cx_salv_msg INTO alv_error.
      error_text = alv_error->get_text( ).
      MESSAGE error_text TYPE 'E'.
  ENDTRY.

  alv_table->get_functions( )->set_all( abap_true ).
  alv_table->get_columns( )->set_optimize( abap_true ).

  alv_events = alv_table->get_event( ).
  SET HANDLER vendor_item_click_handler=>on_double_click FOR alv_events.

  alv_table->display( ).
ENDFORM.

*----------------------------------------------------------------------*
* Klasa obslugi zdarzen ALV - implementacja
*----------------------------------------------------------------------*
CLASS vendor_item_click_handler IMPLEMENTATION.
  METHOD on_double_click.
    DATA clicked_item TYPE open_item.

    READ TABLE open_items INTO clicked_item INDEX row.
    IF sy-subrc = 0.
      SET PARAMETER ID 'BLN' FIELD clicked_item-belnr.
      SET PARAMETER ID 'BUK' FIELD clicked_item-bukrs.
      SET PARAMETER ID 'GJR' FIELD clicked_item-gjahr.
      " Na nowszych wydaniach ABAP: CALL TRANSACTION 'FB03' WITH AUTHORITY-CHECK AND SKIP FIRST SCREEN.
      CALL TRANSACTION 'FB03' AND SKIP FIRST SCREEN.
    ENDIF.
  ENDMETHOD.
ENDCLASS.
