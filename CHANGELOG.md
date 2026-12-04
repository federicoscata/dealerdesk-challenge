# Changelog

All notable changes to DealerDesk. The format follows
[Keep a Changelog](https://keepachangelog.com/).

## [2.4] - 2026-12-04

### Note for the showrooms

- **The fleet discount is now automatic. Do not enter it in the Discount
  field any more**, or fleet customers get it twice. The Discount field is
  only for what you negotiate, as for trade customers.
- Mark existing fleet customers once: Customers -> 4. Fleet / retail customer.
  Greenway Taxis is currently set up as a retail customer.

### Added

- Fleet customers (TICKET-142): 4% off the vehicle price, shown as its own
  "Fleet discount" line on quotes and invoices. Delivery and registration are
  not discounted. A customer is either trade or fleet, never both.
- Add customer asks "Fleet customer (Y/N)?" after "Trade customer (Y/N)?" is
  answered N.
- Customers menu: "4. Fleet / retail customer" switches an existing customer
  between retail and fleet, like Stock -> Reserve / release.

### Changed

- The version on every screen is now v2.4.
- An invoice for a fleet sale with no salesman discount shows
  "Discounts -0.00" followed by the fleet line, the same way an invoice
  without any discount has always shown "-0.00".

### Fixed

- A customer saved without a phone or email, or a vehicle saved without a
  make or model, no longer loads with its fields shifted after a restart
  (a trade customer used to lose the trade discount; a vehicle could show a
  price of 0.00).
- The README describes the pricing rules the program actually applies
  (trade 10%, VAT on net price plus delivery, salesman discount capped at
  15%). Prices are unchanged.

### Rollback

Copying the 2.3 program back still works on data written by 2.4: fleet
customers are read as retail (no fleet discount) and keep their fleet type
when 2.3 saves; invoices keep their amounts, but an invoice saved again by
2.3 loses its fleet breakdown. A customer with an empty phone or email, or a
vehicle with an empty make or model, is still damaged by 2.3 when it saves,
as it always was.

## [2.3] - 2021-04-08

Last release before this changelog (see RELEASE.txt history).
