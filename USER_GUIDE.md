# Arrivo – User Guide

Arrivo helps your company welcome visitors. Hosts invite visitors, visitors register online and get a QR pass, reception checks the pass, the visitor's government ID and takes their photo, and the host is told the moment they arrive. If the host doesn't reply within 5 minutes, reception is told who to call instead.

**Contents**

1. [Before you start](#1-before-you-start)
2. [Signing in](#2-signing-in)
3. [Finding your way around](#3-finding-your-way-around)
4. [Employees (hosts)](#4-employees-hosts)
5. [Reception](#5-reception)
6. [Security](#6-security)
7. [Administrators](#7-administrators)
8. [Visitors](#8-visitors)
9. [Visit statuses](#9-visit-statuses)
10. [A visit from start to finish](#10-a-visit-from-start-to-finish)
11. [Common questions](#11-common-questions)

---

## 1. Before you start

There are five kinds of users. Each staff member sees only the pages for their own role.

| Role | What they do |
|---|---|
| **Employee (host)** | Invites visitors, approves walk-ins, replies when a visitor arrives |
| **Receptionist** | Checks visitors in, registers walk-ins, watches the waiting board |
| **Security guard** | Checks passes at the gate and sees who is on site |
| **Administrator** | Manages staff accounts, backup hosts and settings, and views reports |
| **Visitor** | Doesn't sign in. Uses the link from their invitation to register and get a QR pass |

> **Demo accounts:** the sign-in page lists demo accounts. Their password is set by your administrator (`DEMO_PASSWORD` in the backend's settings). Until email is set up, emails are written to the server log instead of being sent.

## 2. Signing in

1. Open the website. You'll see the **Sign in** page.
2. Enter your **Email** and **Password**, then click **Sign in**.
   In the demo you can click a name under **Demo accounts** to fill in the email.
3. You'll go straight to the page for your role.

To **sign out**, click the arrow icon next to your name at the bottom of the sidebar (on a phone it's at the top right).

## 3. Finding your way around

- **Sidebar (left):** your pages, and your name and role at the bottom. On a phone the sidebar becomes a bar along the top.
- **Summary tiles:** the boxes at the top of each page show the important numbers, such as how many visitors are waiting.
- **Notification bell (top right):** a red number shows unread notifications. Click the bell to read them, and click **Mark all as read** to clear the number.
- **Messages:** after each action a short message appears in the bottom-right corner. Green means it worked; red explains what went wrong.
- **Live updates:** dashboards refresh on their own every 10 seconds, so you don't need to reload the page.

## 4. Employees (hosts)

Your page is **My visits**.

### Invite a visitor

1. Find the **Invite a visitor** box.
2. Fill in the **Visitor email**, **Purpose** (for example "Product demo"), **Date and time** and, if you like, a **Meeting room**.
3. Click **Send invitation**.
4. The visit appears in **My visits** with the status **Invited** and a **Registration link**.

> **Demo version:** emails are not sent. Click the copy icon next to **Registration link** and send the link to your visitor yourself.

Once the visitor registers, the status changes to **Approved** and the link changes to **Visitor pass**.

### Approve or reject a walk-in

When someone arrives without an invitation and asks for you, reception sends you a request. You'll get a notification, and the visitor appears under **Walk-ins waiting for your approval**.

- Click **Approve** to let them in. Reception can then check them in.
- To refuse, type a **Reason** (optional) and click **Reject**. Reception sees the reason.

### When your visitor arrives

When reception checks your visitor in, you get a notification and the visitor appears under **Visitors waiting at reception** with a countdown (for example **4:32 to reply**).

**Please reply before the countdown reaches zero.** Choose one:

| Button | What happens |
|---|---|
| **Coming now** | Reception sees "Host on the way" |
| **Send to meeting room** | Type the room name and click **Confirm**. Reception takes the visitor there |
| **Delegate** | Choose a colleague and click **Confirm**. They get the alert and a fresh 5-minute countdown |
| **Reschedule** | Choose a new date and time and click **Confirm**. Reception tells the visitor the new time |

After you click **Coming now** or **Send to meeting room**, click **I have met the visitor** when you meet them. Reception can also record this for you.

If the countdown reaches zero, the card turns orange and shows **Time is up**. Reception is told to call your backup host.

### When you are someone's backup host

If a colleague doesn't reply in time and you are their backup, you get a notification. The visitor appears in your **Visitors waiting at reception** list with the note "you are the backup for …". Reply to the alert as if it were your own visitor.

### When the visit ends

In **My visits**, click **Check out** next to a visitor who is with you. Reception can also do this.

### Managers

A manager is a host too (**My visits** works the same), with two more pages:

- **My team** – today's visitors for everyone in your department: who is on site now, today's visits, walk-ins waiting for approval and how many visitors each team member has today. It updates every 10 seconds.
- **Reports** – the report generator, limited to your department (see [Reports](#reports)).

If a visitor for someone in your team waits too long, you get the escalation alert too.

## 5. Reception

Your page is **Front desk**.

### Check in a visitor with a QR pass

In the **Scan QR pass** box, do one of these:

- Click **Scan with camera** and hold the visitor's QR code up to the camera. Click **Stop camera** to turn it off.
- Or type the code shown under the QR code on the visitor's pass and click **Check in**.
- Or, under **Expected today**, click **Check in** next to the visitor's name.

If the pass is valid, the **Verify and check in** window opens. Check-in needs three things (multi-factor check):

1. **QR pass** – already checked (the first step is ticked).
2. **Government ID** – ask for the visitor's ID card. Choose the **ID type** (Aadhaar, PAN card, Passport, Driving licence, Voter ID or Other) and type the **ID number**. Check that the photo on the card matches the visitor. You can also take a **Photo of the ID** (optional).
3. **Visitor's photo** – click **Open camera**, ask the visitor to look at the camera and click **Take photo**. If the computer has no camera, click **Choose a photo** instead.

Click **Verify and check in**. The host is told straight away, and the visitor appears on the **Waiting board** with their photo, a green ID chip (for example "Aadhaar •••• 0124") and a 5-minute countdown.

If the visitor has been before, the window shows their photo and ID from last time so you can compare them.

**Privacy:** Arrivo keeps only the last 4 characters of the ID number (plus a code that can tell whether the same ID is shown again). Photos can be seen only by reception, security, the host, the host's manager and administrators.

If check-in fails, you'll see why:

| Message | What to do |
|---|---|
| **Invalid QR - register as a walk-in** | The code doesn't exist. Register the person as a walk-in |
| **Already checked in at 10:02** | The visitor is already in the building |
| **Too early, or wrong date - call the host** | The pass works only on the visit date, from 60 minutes before the visit time. Call the host |
| **That Aadhaar number isn't valid** (or PAN, passport…) | The number was mistyped. Check it against the card. Aadhaar numbers have a built-in check digit, so one wrong digit is caught |
| **Please take the visitor's photo** | Take the photo before clicking **Verify and check in** |

### Register a walk-in

1. In **Register a walk-in**, fill in the visitor's **Full name**, **Company**, **Phone**, **Email** (optional), the **Host** they want to see and the **Purpose**.
2. Click **Send to host for approval**.
3. The request appears in **Walk-in requests today** as **Pending approval** ("Waiting for host…").
4. When the host replies (the list updates by itself):
   - **Approved:** click **Check in**, then check their ID and take their photo as above.
   - **Rejected:** the host's reason is shown. Let the visitor know.

### The waiting board

The **Waiting board** lists everyone on site:

- **Checked in:** waiting for the host. The countdown shows how long the host has left to reply.
- **Host replied:** shows the host's answer, for example "Host on the way" or "Take visitor to Room 2".
- **Orange row (Escalated):** the host didn't reply in time. The row shows **Call** with the backup host's name and phone number. Call them.
- **With host:** the visitor has met the host, and the row shows how long they waited.

Buttons on the board:

| Button | When to use it |
|---|---|
| **Host met** | The host (or backup) has collected the visitor |
| **Resolve** | You've dealt with an escalation. The row is marked "resolved" |
| **Check out** | The visitor is leaving |

### Expected today

Lists today's invited visitors. **Approved** visitors have a **Check in** button. **Not registered** means they haven't filled in their details yet; you can register them as a walk-in instead.

## 6. Security

Your page is **Security gate**.

- **Scan QR pass:** check passes at the gate the same way reception does (camera or typed code), then check the visitor's government ID and take their photo. Successful check-ins alert the host.
- **Visitors on site:** everyone currently in the building, with their host, arrival time and status. This list is view-only.
- **Expected today:** who is due to arrive today.

## 7. Administrators

You have two pages: **Users & settings** and **Reports**.

Roles you can give: **Employee** (host), **Manager** (host + team view + department reports), **Receptionist**, **Security** and **Admin**. A manager's team is everyone with the same **Department**.

### Manage staff

The **Staff** table lists everyone who can sign in.

- **Set a backup host:** for each employee or manager, choose a colleague in the **Backup host** list. It saves straight away. The backup host is who reception calls when the employee doesn't reply in time.
- **Disable or enable an account:** click **Disable** or **Enable**. Disabled staff can't sign in. You can't disable your own account.

### Add a user

In **Add user**, fill in **Full name**, **Email**, **Phone**, **Department**, **Role** and, for employees, a **Backup host**. Click **Add user**.

### Settings

| Setting | Meaning |
|---|---|
| **Company name** | Shown in the sidebar and on visitor pages |
| **Host reply timeout (minutes)** | How long a host has to reply before the visit is escalated (default 5) |
| **QR valid from (minutes before arrival)** | How early a visitor's pass can be used (default 60) |

Click **Save settings**.

### Company logo

In **Company logo**, click **Upload logo** and choose a PNG or JPEG under 512 KB (a wide logo on a transparent background looks best). The logo appears on the sign-in page, in the sidebar, on visitor pages and passes, in the mobile app and on PDF reports. Click **Remove** to go back to the Arrivo logo.

### Reports

Administrators see every department; managers see their own.

1. Choose the dates (**Today**, **7 days**, **30 days**, **This month**, or any **From** / **To** dates up to a year), and if you like a **Host**, **Status** or **Type** (invited or walk-in).
2. The page shows:
   - **Tiles:** visits, arrived, completed, walk-ins, no-shows, escalations, ID verified, average wait and average meeting time.
   - **Visits per day** chart and **ID checked at check-in** (which ID types were used).
   - **Per host:** visits, arrivals, average wait and escalations for each host.
   - **Visits:** every visit with its status. **Waited** is the time from check-in until the host met the visitor; **Meeting** is the time from then until check-out.
3. Click **CSV** (for Excel), **PDF** (with your logo, ready to email or print) or **Print**.

In the mobile app, **CSV** and **PDF** open the share menu, so you can send the report by email, WhatsApp or save it to Drive.

## 8. Visitors

You don't need an account.

1. **Open your invitation link.** You'll see **Register your visit** with your host, purpose, time and room already filled in.
2. Enter your **Full name**, **Company**, **Phone** and **Email**, then click **Register and get my pass**.
3. **Your visitor pass** opens, with a QR code, your visit details and a code under the QR image. Keep this page, or take a screenshot. Opening the invitation link again also brings you back to your pass.
4. **On the day:** go to reception, show the QR code and bring a photo ID. The pass works from 60 minutes before your visit time.

## 9. Visit statuses

| Status | Meaning |
|---|---|
| **Invited** | The host sent an invitation; the visitor hasn't registered yet |
| **Approved** | Ready to check in (registered visitor or approved walk-in) |
| **Pending approval** | A walk-in waiting for the host's answer |
| **Rejected** | The host turned down the walk-in |
| **Checked in** | The visitor is at reception, waiting for the host |
| **Escalated** (orange) | The host didn't reply in time; reception should call the backup host |
| **With host** | The host has met the visitor |
| **Checked out** | The visitor has left |
| **Rescheduled** | The host moved the visit to a new time |

## 10. A visit from start to finish

1. **Priya** (host) invites a client from Acme for 11:00 and sends them the registration link.
2. The **client** registers and gets a QR pass.
3. At 10:58 the client shows the pass at reception. **Reception** scans it, and Priya gets an alert. The board shows a 5:00 countdown.
4. Priya is in a meeting and doesn't reply. At 0:00 the row turns orange and reception sees "Call Ravi Kumar, 98…". **Ravi**, Priya's backup, also gets a notification.
5. Ravi clicks **Coming now**, collects the client, and reception clicks **Host met**.
6. When the client leaves, reception clicks **Check out**.
7. In **Reports**, the **administrator** sees the client waited 8 minutes, separately from the meeting time.

## 11. Common questions

**I can't sign in.**
Check your email address. If your account has been disabled, ask an administrator.

**I didn't get an alert when my visitor arrived.**
Check the bell icon. Alerts appear within about 10 seconds; keep the website open.

**Who is my backup host?**
An administrator sets it in **Users & settings**. Ask them to change it if needed.

**The visitor lost their invitation link.**
In **My visits**, click the copy icon next to **Registration link** or **Visitor pass** and send it again.

**The QR code won't scan.**
Type the code shown under the QR image into the **Scan QR pass** box instead. If the camera doesn't start, check that the browser has permission to use it.

**The camera doesn't start on the website.**
The browser needs permission to use the camera, and the website must be opened over **https** (or on localhost). Use **Choose a photo** if there is no camera.

**What if the visitor has no government ID?**
Choose **Other government ID** and enter the number of any photo ID issued by the government. If they have none, call the host; check-in can't be finished without an ID.

**Is the connection secure?**
Yes. The live site uses **https** with a free SSL certificate, and plain http is sent to https automatically.

**Can I change a visit after inviting someone?**
Not in this version. Invite them again with the new details. Once they've arrived, you can use **Reschedule**.
