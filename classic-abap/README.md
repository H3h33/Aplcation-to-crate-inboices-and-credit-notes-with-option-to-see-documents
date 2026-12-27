# Z_VENDOR_OPEN_ITEMS – Vendor Open Items Report (classic ABAP)

A compact, FBL1N-style report written in classic ABAP. It lists open vendor items for a company code, adds the vendor name, and displays the result in an ALV grid. Double-clicking a line opens the accounting document in FB03.

Built as a learning and portfolio project to practise the patterns most often found in classic ABAP / AMS code: Open SQL with FOR ALL ENTRIES, internal table processing, modularization with FORM routines, SALV, and ALV event handling.

## Features

- Selection screen: company code (mandatory) and a vendor range
- Reads open vendor items from `BSIK`
- Signed amounts as in FBL1N: credit items (`SHKZG = H`, e.g. invoices) are negative, debit items (`S`, e.g. credit memos) are positive
- Adds vendor names from `LFA1`
- ALV output (`CL_SALV_TABLE`) with all standard toolbar functions and optimized column widths
- Double-click on a line → FB03 with the document already loaded (first screen skipped)

## Data sources

| Table | Content | Key used |
| --- | --- | --- |
| `BSIK` | Open vendor items (secondary index) | `BUKRS`, `LIFNR` |
| `LFA1` | Vendor general data (name) | `LIFNR` |

## Program structure

| Block | Purpose |
| --- | --- |
| `TYPES` / `DATA` | Output structure `open_item`, helper structure `vendor_name`, internal tables |
| `PARAMETERS` / `SELECT-OPTIONS` | `company`, `vendors` |
| `vendor_item_click_handler` (local class) | Static handler for the SALV `double_click` event |
| `START-OF-SELECTION` | Calls the four FORM routines in order |
| `FORM get_open_items` | Selects open items from `BSIK`; stops with a message if nothing is found |
| `FORM set_amount_signs` | Turns the amount of credit items (`SHKZG = H`) negative |
| `FORM add_vendor_names` | Reads names from `LFA1` and fills them into the output table |
| `FORM display_alv` | Builds and displays the ALV, registers the event handler |

## Technical decisions

| Decision | Reason |
| --- | --- |
| `FOR ALL ENTRIES` instead of `JOIN` | Practises the pattern needed when the driver data comes from a function module/BAPI or from cluster/pool tables (e.g. `BSEG` on ECC), where a JOIN is not possible |
| `IF open_items IS NOT INITIAL` before FAE | With an empty driver table, FAE ignores the WHERE clause and would read the whole `LFA1` |
| `SORT` + `READ TABLE ... BINARY SEARCH` | Avoids a nested loop; lookup cost drops from linear to logarithmic (e.g. ~950,000 vs ~17,000 comparisons for 1,900 items × 500 vendors) |
| `LOOP ... ASSIGNING <field-symbol>` | Changes table rows in place, without copying each row and without `MODIFY` |
| `IF sy-subrc = 0` after `READ TABLE` | When no row is found, the work area keeps the previous row; without the check an item could receive the wrong vendor name |
| Output amount typed `WRSHB` instead of `WRBTR` | `BSIK` stores amounts without a sign and keeps the debit/credit side in `SHKZG`. The domain of `WRBTR` has no sign flag, so ALV or its export may drop the minus; `WRSHB` is a signed amount type |
| `CL_SALV_TABLE` | No own screen, container or field catalog needed; column texts come from the data elements |
| `TRY ... CATCH cx_salv_msg` | Handles a failed ALV creation instead of a short dump |
| Static event handler (`CLASS-METHODS`) | The handler keeps no state, so no object instance is required |
| `SET HANDLER` before `display( )` | Registration has to happen before the grid is shown |
| Three `SET PARAMETER ID` (`BLN`, `BUK`, `GJR`) | The document key in `BKPF` is company code + document number + fiscal year; all three are needed to open the correct document |

## How to run

1. In SE38, create the executable program `Z_VENDOR_OPEN_ITEMS` (or another name in the customer namespace).
2. Paste the contents of `z_vendor_open_items.abap` and activate it.
3. Run with F8, enter a company code and optionally a vendor range.

Target system: SAP ECC / S/4HANA with classic ABAP (SAP GUI). On newer ABAP releases the syntax check suggests `CALL TRANSACTION 'FB03' WITH AUTHORITY-CHECK AND SKIP FIRST SCREEN`; the alternative line is included as a comment in the code.

## Possible extensions

- Due date and days in arrears (net due date calculation)
- Column texts and hiding technical columns via `get_columns( )`
- Totals per currency
- Hotspot on the document number instead of double-click
