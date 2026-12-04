# Deploying Arrivo (free)

Two parts:

1. **Backend + website online** – one container (the root `Dockerfile`) runs FastAPI, which serves the
   API (`/api/...`) **and** the React website at the same https address. Emailed visitor links, the
   website and the mobile app all use that address.
2. **Android app** – a signed release APK, built for that address, that you share with staff.

## The free setup

| Part | Service | Free limits (December 2026 – free tiers change, check their pages) |
|---|---|---|
| Backend + website | **Render** free web service | Sleeps after 15 min with no visitors; waking takes about 1 minute. 750 free hours a month (enough for one service all month). |
| Database | **TiDB Cloud Starter** (MySQL-compatible) | 5 GB per database, no credit card. Slows down only if the monthly free quota runs out. |
| Email | **Brevo** free plan (sends from your verified Gmail address) | Brevo's free daily limit (check brevo.com/pricing). Render's free plan blocks SMTP, so Gmail SMTP can't be used there. |
| Android app | Share the APK file | Free; no store account needed. |

**What "sleeps" means:** if nobody uses Arrivo for 15 minutes, Render pauses it. The first person to
open the app or website afterwards waits about a minute (the app waits up to 70 seconds). While a
dashboard is open it refreshes every 10 seconds, which keeps the server awake during the working day,
so the 5-minute escalation timer keeps running.

---

## Step 1 – Free database on TiDB Cloud

1. Sign up at https://tidbcloud.com and create a **Starter** (free) instance. Pick the region closest
   to you.
2. Open the instance → **Connect**. Choose **Public** connection and generate a password.
3. In the instance's **SQL Editor**, run:
   ```sql
   CREATE DATABASE arrivo;
   ```
4. Write down the connection details and turn them into one line:
   ```
   mysql://USER:PASSWORD@HOST:4000/arrivo
   ```
   - `USER` looks like `xxxxxxxx.root`; `HOST` looks like `gateway01.<region>.prod.aws.tidbcloud.com`.
   - If the password contains `@ : / ? #` or `%`, replace those characters with `%40 %3A %2F %3F %23 %25`.
   - Leave off anything after `?` that TiDB shows (Arrivo turns on the encrypted connection itself
     with `DB_SSL=true`).

The tables are created automatically when the backend first starts.

## Step 2 – Put the code on GitHub

Render deploys from a GitHub repository (it can be private).

1. Create an empty repository on https://github.com (e.g. `arrivo`). Don't add a README.
2. In the project folder:
   ```bash
   git init
   git add .
   git commit -m "Arrivo visitor management"
   git branch -M main
   git remote add origin https://github.com/<you>/arrivo.git
   git push -u origin main
   ```
   Secrets stay out of GitHub: `.gitignore` excludes `backend/.env`, the Android signing key
   (`*.jks`, `key.properties`) and build folders. Check with `git status` before committing.

## Step 3 – Free web service on Render

1. Sign up at https://render.com and connect your GitHub account.
2. **New → Blueprint** → choose the `arrivo` repository. Render reads `render.yaml` and creates the
   free web service. It asks for the values marked secret:

| Variable | Value |
|---|---|
| `DATABASE_URL` | the line from step 1 |
| `WEB_URL` | `https://arrivo.onrender.com` (use the name Render shows; you can fill it in after the first deploy) |
| `ADMIN_NAME`, `ADMIN_EMAIL`, `ADMIN_PASSWORD` | the first administrator (8+ character password; change it later) |
| `BREVO_API_KEY` | from Brevo (see "Email on Render" below) |
| `SMTP_FROM` | the sender, e.g. `Arrivo <you@gmail.com>` – the address must be verified in Brevo |

   `JWT_SECRET` is generated for you; `DB_SSL`, `COOKIE_SECURE` and `DEMO_MODE` are already set in
   `render.yaml`.
3. Wait for the first deploy (a few minutes). Open your address (e.g. `https://arrivo.onrender.com`)
   and sign in as the administrator. Add your staff under **Users & settings**.

**Updating later:** push to GitHub (`git add . && git commit -m "..." && git push`); Render redeploys.
On start it runs `python -m app.seed`, which adds new tables and columns to the database by itself,
so you don't need to change the database by hand after an update.

### HTTPS (SSL certificate)

Render gives every web service a free SSL certificate and renews it automatically, so
`https://<your-app>.onrender.com` is secure with nothing to buy or install. Render also redirects
`http://` to `https://`. (Check it any time: click the padlock in the browser's address bar.)
Arrivo adds:

- `FORCE_HTTPS=true` (set in `render.yaml`): browsers are told to always use https for the site (HSTS,
  one year), and any plain-http request that still reaches the app is redirected to https.
- Security headers on every response (no MIME sniffing, no framing, a strict referrer policy, and the
  camera allowed only for Arrivo itself).
- `COOKIE_SECURE=true`: the sign-in cookie is only sent over https.

If you created the service before these settings existed, add `FORCE_HTTPS` = `true` under Render →
arrivo → **Environment** (or click **Manual sync** on the Blueprint).

**Own domain (optional):** Render → arrivo → **Settings → Custom Domains → Add**, then add the DNS
record Render shows at your domain registrar. Render issues the certificate for it automatically.
Update `WEB_URL` to the new address.

The webcam on the check-in page only works over https (or on localhost), which is another reason to
keep `FORCE_HTTPS` on.

### Email on Render (Brevo)

Render's free plan blocks the ports email servers use (25, 465, 587), so Gmail SMTP can't send from
there. Arrivo sends through Brevo's API over https instead:

1. Sign up for free at https://www.brevo.com.
2. **Senders, Domains & Dedicated IPs → Senders → Add a sender**: enter your Gmail address and the name
   `Arrivo`, then click the confirmation link Brevo emails you.
3. **SMTP & API → API Keys → Generate a new API key**. Copy it (it's shown once).
4. In Render → arrivo → **Environment**: add `BREVO_API_KEY` (the key) and set `SMTP_FROM` to
   `Arrivo <your verified address>`. Save – Render redeploys.
5. Send an invitation from the app. If nothing arrives, open Render → arrivo → **Logs** and look for
   `Could not send email`; the line after it is Brevo's reason (e.g. an unverified sender).

Emails sent from a Gmail address through another service may land in **Spam / Junk** at first; ask
visitors to check there. For the best delivery later, use your own domain and authenticate it in Brevo.

On your PC you can keep using Gmail SMTP (`SMTP_*` in `backend/.env`); if `BREVO_API_KEY` is set
it's used instead.

---

## Step 4 – Android app (APK to share)

Build the app for your Render address (replace it with yours):

```bash
cd mobile
flutter build apk --release --split-per-abi --dart-define=API_URL=https://arrivo.onrender.com --dart-define=WEB_URL=https://arrivo.onrender.com
```

Share **`mobile/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`** (about 25 MB). It fits
almost every phone from the last several years; use `app-armeabi-v7a-release.apk` only for very old
phones. (Without `--split-per-abi` you get one `app-release.apk` of about 67 MB for all phones.)

**Installing:** send the APK by WhatsApp, Google Drive or email. On the phone, open it and tap
**Install**. Android asks once to allow installs from that app ("Install unknown apps").

**Updating the app:** raise `version` in `mobile/pubspec.yaml` (e.g. `1.0.1+2` – the number after `+`
must always go up), build again and share the new APK; it installs over the old one.

### Your signing key – back it up

Release builds are signed with `mobile/android/app/upload-keystore.jks` and its password in
`mobile/android/key.properties`. Both are git-ignored and exist only on this PC. **Copy them somewhere
safe.** Without them you can't publish updates that install over the existing app, or use the same app
on Google Play later.

---

## Other options

- **Paid, no sleeping:** Railway (app + MySQL together, roughly $5/month): `railway init`,
  `railway add --database mysql`, `railway up`, then set the same variables as above with
  `DATABASE_URL=${{MySQL.MYSQL_URL}}` and `DB_SSL=false`.
- **Run the container on your own PC** (Docker Desktop running):
  ```bash
  docker build -t arrivo .
  docker run -p 8000:8000 --env-file backend/.env -e DB_HOST=host.docker.internal arrivo
  ```
- **Google Play:** needs a Google Play Developer account (one-time fee). Build
  `flutter build appbundle --release --dart-define=...` with the same key and upload it in Play Console.
  Decide the permanent app ID first (`applicationId` in `mobile/android/app/build.gradle.kts`, now
  `com.arrivo.arrivo`).
- **iPhone:** needs a Mac with Xcode and an Apple Developer account.
