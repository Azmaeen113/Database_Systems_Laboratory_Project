# MarketPlace KUET — Multi-Vendor E-Commerce Marketplace

CSE 3110 Database Systems Lab · Azmaeen Nur Sajin · 2207113 · Group B2

**Backend = Oracle 11g SQL + PL/SQL** (`pkg_marketplace`, triggers, views, procedures).  
Flask is thin HTTP glue. HTML/CSS/JS is the UI.

## Prerequisites

- Python 3.10+
- Oracle Database XE (local) with listener on port 1521
- Oracle Instant Client (thick mode required for XE 11g)

## 1. Database setup (once)

```bat
sqlplus / as sysdba @sql\setup_local.sql
cd sql
sqlplus marketplace/marketplace@localhost/XE @load_all.sql
```

| Setting | Value |
|---------|-------|
| User | `marketplace` |
| Password | `marketplace` |
| DSN | `localhost:1521/XE` |

## 2. Backend

```bat
cd backend
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
copy .env.example .env
python app.py
```

Open: [http://localhost:5000](http://localhost:5000)

## 3. Demo accounts

Password for all seeded users: **`password`**

| Role | Email |
|------|-------|
| Admin | `admin@marketplace.kuet` |
| Seller | `rahim.seller@kuet.ac.bd` |
| Seller | `karim.seller@kuet.ac.bd` |
| Buyer | `sajin.buyer@kuet.ac.bd` |
| Buyer | `nadia.buyer@kuet.ac.bd` |

## 4. Pages

| URL | Purpose |
|-----|---------|
| `/` | Buyer storefront |
| `/seller.html` | Seller dashboard |
| `/admin.html` | Admin panel |

## Project layout

```
marketplace/
  backend/     Flask API
  frontend/    Storefront + seller + admin UI
  sql/         Oracle schema, PL/SQL, seed data
  README.md
```
