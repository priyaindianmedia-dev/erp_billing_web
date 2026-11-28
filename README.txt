NAGESH CHAIRS BUSINESS ERP - front-end design (single file)

HOW TO OPEN
Double-click index.html. It works in any modern browser with no install.
Login accepts any username and password (testing only).

PAGES INCLUDED
Login, Dashboard, Invoice (create), E-Way Bill, Quotation (list + create),
Delivery Challan (list + create), Customer Payments (list + receive),
Customer Management (list + add + profile), Festival Wishes (+ campaign, calendar).

REPORTS PAGE (new)
Reports & Business Analytics: filters, 4 summary cards, sales/collection trend
(daily/weekly/monthly/yearly), payment-mode doughnut, outstanding ageing, 9 reports
(View, PDF via Print, Excel), search, pagination, custom report builder.
Everything is calculated from data arrays that start empty; with no records the
page shows dashes and empty states. Database: backend/reports-schema.sql (PostgreSQL).
When the API GET /api/reports/dataset exists the page loads from it automatically.

SETTINGS PAGE (new)
8 sections (General, GST & Tax, Invoice & Document, Payment, Notifications, User & Roles,
Security, Backup & Data) with validation, Save Changes and Cancel. Fields start empty.

START-UP FLOW (new)
Logo splash screen -> Login -> Dashboard. Logout asks Yes / No first.
Mobile layout: menu drawer, single-column forms, scrollable tables.

RESPONSIVE LAYOUT
Tested at 360, 414, 768, 1024, 1280 and 1600 px: no sideways page scrolling.
Phones: slide-out menu, 2-column (or 1-column) number cards, list tables become cards.
Tablets/laptops: collapsed menu under 900 px, charts and forms re-flow. Desktop: centred wide layout.

NOT YET BUILT
Backend (saving settings, backups, real login).
Backend: PostgreSQL, Prisma, Next.js API routes, real authentication,
GST E-Way Bill API (GSP), WhatsApp Business API, PDF generation.
Forms validate the entries but do not save anything until the backend exists.
No sample data is included anywhere.

The logo is embedded inside index.html. Copies are in the assets folder.

UPDATE: STOCK, NOTES, SIGNATURE / STAMP / WARRANTY
- New page "Product Stock": add products and stock (e.g. 5000), correct totals, low-stock alerts, movement history.
- Stock is reduced automatically on: Invoice, Delivery Challan, E-Way Bill, Repair Bill.
- Stock is NOT reduced on: Quotation, Proforma Invoice.
- Not enough stock = the document is blocked with a clear message.
- "Linked document no." field avoids reducing the same goods twice (e.g. Challan first, Invoice later).
- Every product line now has an "Item notes" field (also shown in previews).
- Every document ends with Signature, Stamp (uploaded once, reused) and Warranty / Guarantee (type, period, terms).
- New pages: Repair Bill, Proforma Invoice. Professional UI refresh across the app.
- Stock data is saved in the browser (localStorage) until the backend/database is connected.

UPDATE: SALES REPORTS + GSTIN AUTO-FILL
- Reports > Available Reports now has four sales reports: Daily, Weekly (Mon-Sun), Monthly and
  Quarterly (Indian financial year: Q1 Apr-Jun, Q2 Jul-Sep, Q3 Oct-Dec, Q4 Jan-Mar).
  Each shows Invoices, Sales and Collected per period, with View / PDF / Excel.
- "Period" filter has a new "This Quarter"; the Sales & Collection chart has a new "Quarterly" button.
- GSTIN auto-fill (Invoice, Quotation, Delivery Challan, Proforma, Repair Bill, Add Customer):
  as soon as 15 characters are typed it checks the format and check digit, shows state + PAN,
  fills name / mobile / billing + shipping address from a saved customer with that GSTIN, and sets
  GST type (CGST+SGST or IGST) by comparing with your own GSTIN saved from Settings > GST & Tax.
  Fields you typed yourself are never overwritten.
- Customers added in Customer Management are now kept in the browser (localStorage) until the
  database is connected, so their GSTIN can fill invoices.
- Legal name / address of a NEW party (not yet saved) needs a GST-portal lookup (GSP API, needs
  your API key). The page already calls GET /api/gstin/<GSTIN> when the backend exists; return JSON:
  {name, tradeName, address, city, state, pin, mobile} and those fields fill automatically.

UPDATE: SIGN UP + REAL LOGIN
- Login page now has "Don't have an account? Sign up" under the Login button.
- Sign up page: full name, phone, email, password, confirm password. First account = Owner / Admin,
  later accounts = Staff. After Create Account you are sent to Login with the email filled in.
- Login now checks the email (or phone) and password. Wrong details are rejected.
  "Any username and password" no longer works (the "Preview the dashboard layout" link still opens the dashboard).
- "Remember me" keeps you signed in after closing the browser. Logout ends the session.
- Accounts are stored in THIS browser only (passwords salted + SHA-256 hashed). Real security and
  accounts shared across computers need the backend (POST /api/auth/signup, /api/auth/login).
