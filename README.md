# Arrivo – Visitor Management System

Built from `Arrivo_Basic_Design.pdf`.

- **frontend/** – React 18 + Vite + React Router, plain CSS (`src/index.css`), lucide icons, html5-qrcode
- **mobile/** – Flutter app for staff and visitors (setup in `mobile/README.md`)
- **backend/** – FastAPI + SQLAlchemy + MySQL 8.0: bcrypt passwords, JWT sign-in, APScheduler escalation job

**How to use the website:** see [USER_GUIDE.md](USER_GUIDE.md).
**Putting it online and sharing the Android app:** see [DEPLOY.md](DEPLOY.md).

## Set up the backend (once)

Needs MySQL 8.0 running on this PC.

1. Create `backend/.env` from `backend/.env.example` and fill in `DB_PASSWORD`, `JWT_SECRET` and `DEMO_PASSWORD`
   (long random values; never commit `.env`).
2. Install the packages, then create the databases, the `arrivo` MySQL user, the 8 tables and the demo data.
   You'll be asked for your MySQL root password; it's only used for this step and isn't saved.

```bash
cd backend
pip install -r requirements.txt
python -m app.setup_db
```

`python -m app.seed --reset` deletes everything and puts the demo data back.

## Run

Two terminals:

```bash
cd backend
uvicorn app.main:app --reload --port 8000
```

```bash
cd frontend
npm install
npm run dev
```

Open http://localhost:5173. Vite forwards `/api` calls to the backend on port 8000.
API docs: http://localhost:8000/docs

Emails (invitations, arrival alerts, escalations) are printed in the backend terminal until you add
`SMTP_HOST`, `SMTP_USER` and `SMTP_PASSWORD` to `backend/.env`.

## Tests

```bash
cd backend
python -m pytest
```

Tests use the separate `arrivo_test` database, which they empty every time.

## Demo accounts (password: `DEMO_PASSWORD` in backend/.env)

| Email | Role | Page |
|---|---|---|
| admin@arrivo.test | Administrator | Users & settings, Reports |
| reception@arrivo.test | Receptionist | Front desk: QR check-in, walk-ins, waiting board |
| security@arrivo.test | Security guard | Gate: QR check-in, visitors on site |
| priya@arrivo.test | Employee (host) | My visits: alerts, approvals, invitations |
| ravi@arrivo.test | Employee (Priya's backup) | My visits |

Visitors don't sign in. They open `/portal/<invite_token>` to register and get a QR pass at `/portal/pass/<qr_token>`.

## Frontend structure

```
frontend/src/
  main.jsx            app entry (router, toasts, auth)
  App.jsx             routes + role check
  api.js              fetch wrapper for /api
  auth.jsx            signed-in user (login, logout)
  hooks.js            useApi (load + poll every 10 s), useAction (POST + toast), useNow (1 s clock)
  utils.js            date/time formatting
  index.css           all styles (colours are CSS variables at the top)
  components/
    Layout.jsx        sidebar + page area for staff
    ui.jsx            PageHeader, Card, Stat, Field, StatusBadge, Empty, Loading
    NotificationBell.jsx, Toast.jsx, QrScanner.jsx, WaitingBoard.jsx, PortalShell.jsx
  pages/
    Login.jsx
    admin/AdminUsers.jsx, admin/AdminReports.jsx
    host/HostDashboard.jsx
    reception/ReceptionDashboard.jsx
    security/SecurityDashboard.jsx
    portal/Register.jsx, portal/Pass.jsx
```

## Demo script (PDF section 7)

1. **Admin** – Ravi is Priya's backup host; the timeout is 5 minutes.
2. **Priya** – invite a visitor, open *Registration link* in *My visits*, register, see the QR pass.
3. **Reception** – type the code from the pass (or click *Check in* under *Expected today*). The board counts down from 5:00.
4. At 0:00 the row turns orange and shows "Call Ravi Kumar, 9876543210". The demo data has a visitor who is already past the deadline, so the escalation job escalates it within 30 seconds of starting the backend.
5. **Ravi** – clicks *Coming now*. **Reception** clicks *Host met*, later *Check out*.
6. **Admin → Reports** – waiting time and meeting time are shown separately.
