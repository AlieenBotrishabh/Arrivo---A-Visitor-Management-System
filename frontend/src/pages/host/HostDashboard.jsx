import { useState } from "react";
import {
  BellRing, CalendarCheck, CalendarClock, Check, Copy, DoorOpen, ExternalLink, Footprints,
  Send, UserCheck, UserPlus, Users, X,
} from "lucide-react";
import { useAuth } from "../../auth.jsx";
import { useAction, useApi, useNow } from "../../hooks.js";
import { useToast } from "../../components/Toast.jsx";
import { Card, Empty, Field, Loading, PageHeader, Stat, StatusBadge } from "../../components/ui.jsx";
import { formatCountdown, formatDateTime, formatTime, secondsUntil } from "../../utils.js";

function greeting() {
  const hour = new Date().getHours();
  return hour < 12 ? "Good morning" : hour < 17 ? "Good afternoon" : "Good evening";
}

export default function HostDashboard() {
  const { user } = useAuth();
  const { data, error, reload } = useApi("/host", 10000);
  const run = useAction(reload);

  if (!data) return <Loading error={error} />;
  const { alerts, approvals, visits, colleagues } = data;
  const upcoming = visits.filter((v) => ["INVITED", "APPROVED"].includes(v.status)).length;

  return (
    <>
      <PageHeader title={`${greeting()}, ${user.full_name.split(" ")[0]}`} subtitle="Your visitors, invitations and approvals." />

      <div className="stats">
        <Stat icon={BellRing} label="Waiting for you" value={alerts.length} tone={alerts.length ? "orange" : "success"} />
        <Stat icon={UserCheck} label="Walk-ins to approve" value={approvals.length} tone="warning" />
        <Stat icon={CalendarClock} label="Upcoming visits" value={upcoming} />
        <Stat icon={Users} label="All my visits" value={visits.length} tone="info" />
      </div>

      <div className="stack">
        {alerts.length > 0 && (
          <Card title="Visitors waiting at reception" icon={BellRing}>
            {alerts.map((v) => (
              <AlertCard key={v.id} visit={v} me={user} colleagues={colleagues} run={run} />
            ))}
          </Card>
        )}

        {approvals.length > 0 && (
          <Card title="Walk-ins waiting for your approval" icon={Footprints} flush>
            {approvals.map((v) => (
              <ApprovalRow key={v.id} visit={v} run={run} />
            ))}
          </Card>
        )}

        <div className="grid grid-side">
          <InviteForm run={run} />
          <MyVisits visits={visits} run={run} />
        </div>
      </div>
    </>
  );
}

// A visitor who has checked in and is waiting for me (or for me as backup host).
function AlertCard({ visit: v, me, colleagues, run }) {
  const now = useNow();
  const [openForm, setOpenForm] = useState(null); // "room" | "delegate" | "reschedule"
  const [value, setValue] = useState("");

  const left = secondsUntil(v.ack_deadline, now);
  const escalated = v.status === "ESCALATED" || (!v.acknowledged_at && left <= 0);
  const act = (body) => run(`/host/visits/${v.id}/action`, body);

  function toggle(name) {
    setOpenForm(openForm === name ? null : name);
    setValue(name === "room" ? v.meeting_room || "" : "");
  }

  function submitForm(e) {
    e.preventDefault();
    if (openForm === "room") act({ action: "SEND_TO_ROOM", room: value });
    if (openForm === "delegate") act({ action: "DELEGATE", delegate_to_id: Number(value) });
    if (openForm === "reschedule") act({ action: "RESCHEDULE", new_time: value });
  }

  return (
    <div className={`alert-card ${escalated ? "escalated" : ""}`}>
      <div className="row" style={{ justifyContent: "space-between", alignItems: "flex-start" }}>
        <div>
          <div className="bold">
            {v.visitor.full_name} <span className="muted" style={{ fontWeight: 400 }}>{v.visitor.company}</span>
          </div>
          <div className="small muted">
            {v.purpose} · arrived {formatTime(v.arrived_at)}
            {v.host_id !== me.id && ` · you are the backup for ${v.host.full_name}`}
          </div>
        </div>
        <div className="right">
          <StatusBadge status={v.status} />
          {!v.acknowledged_at && (
            <div className={`timer small mt-1 ${left <= 0 ? "overdue" : ""}`}>
              {left > 0 ? `${formatCountdown(left)} to reply` : "Time is up"}
            </div>
          )}
        </div>
      </div>

      {v.acknowledged_at ? (
        <div className="row mt-2">
          <span className="small"><Check size={14} color="var(--success)" /> {v.host_note}</span>
          <button className="btn btn-success btn-sm" onClick={() => run(`/reception/visits/${v.id}/met`)}>
            I have met the visitor
          </button>
        </div>
      ) : (
        <>
          <div className="row mt-2">
            <button className="btn btn-success btn-sm" onClick={() => act({ action: "COMING_NOW" })}>
              <Footprints size={14} /> Coming now
            </button>
            <button className="btn btn-outline btn-sm" onClick={() => toggle("room")}>
              <DoorOpen size={14} /> Send to meeting room
            </button>
            <button className="btn btn-outline btn-sm" onClick={() => toggle("delegate")}>
              <Users size={14} /> Delegate
            </button>
            <button className="btn btn-outline btn-sm" onClick={() => toggle("reschedule")}>
              <CalendarClock size={14} /> Reschedule
            </button>
          </div>

          {openForm && (
            <form className="input-group mt-2" onSubmit={submitForm}>
              {openForm === "room" && (
                <input value={value} onChange={(e) => setValue(e.target.value)} placeholder="Room name" required />
              )}
              {openForm === "delegate" && (
                <select value={value} onChange={(e) => setValue(e.target.value)} required>
                  <option value="">Choose a colleague</option>
                  {colleagues.map((c) => <option key={c.id} value={c.id}>{c.full_name}</option>)}
                </select>
              )}
              {openForm === "reschedule" && (
                <input type="datetime-local" value={value} onChange={(e) => setValue(e.target.value)} required />
              )}
              <button className="btn btn-primary btn-sm">Confirm</button>
            </form>
          )}
        </>
      )}
    </div>
  );
}

function ApprovalRow({ visit: v, run }) {
  const [reason, setReason] = useState("");
  return (
    <div className="card-body" style={{ borderBottom: "1px solid var(--border)" }}>
      <div className="row" style={{ justifyContent: "space-between" }}>
        <div>
          <div className="bold">
            {v.visitor.full_name} <span className="muted" style={{ fontWeight: 400 }}>{v.visitor.company}</span>
          </div>
          <div className="small muted">
            {v.purpose} · {v.visitor.phone} · at reception since {formatTime(v.expected_arrival)}
          </div>
        </div>
        <div className="row">
          <input
            style={{ width: 180 }}
            value={reason}
            onChange={(e) => setReason(e.target.value)}
            placeholder="Reason (if rejecting)"
          />
          <button className="btn btn-danger-outline btn-sm" onClick={() => run(`/host/visits/${v.id}/reject`, { reason })}>
            <X size={14} /> Reject
          </button>
          <button className="btn btn-success btn-sm" onClick={() => run(`/host/visits/${v.id}/approve`)}>
            <Check size={14} /> Approve
          </button>
        </div>
      </div>
    </div>
  );
}

const EMPTY_INVITE = { invite_email: "", purpose: "", expected_arrival: "", meeting_room: "" };

function InviteForm({ run }) {
  const [form, setForm] = useState(EMPTY_INVITE);
  const set = (field) => (e) => setForm({ ...form, [field]: e.target.value });

  async function handleSubmit(e) {
    e.preventDefault();
    if (await run("/host/invite", form)) setForm(EMPTY_INVITE);
  }

  return (
    <Card title="Invite a visitor" icon={UserPlus}>
      <form className="form" onSubmit={handleSubmit}>
        <Field label="Visitor email">
          <input type="email" value={form.invite_email} onChange={set("invite_email")} required />
        </Field>
        <Field label="Purpose">
          <input value={form.purpose} onChange={set("purpose")} placeholder="e.g. Product demo" required />
        </Field>
        <Field label="Date and time">
          <input type="datetime-local" value={form.expected_arrival} onChange={set("expected_arrival")} required />
        </Field>
        <Field label="Meeting room">
          <input value={form.meeting_room} onChange={set("meeting_room")} placeholder="Optional" />
        </Field>
        <button className="btn btn-primary btn-block">
          <Send size={15} /> Send invitation
        </button>
      </form>
    </Card>
  );
}

function MyVisits({ visits, run }) {
  const toast = useToast();

  function copyLink(path) {
    navigator.clipboard.writeText(window.location.origin + path);
    toast("Link copied.");
  }

  return (
    <Card title="My visits" icon={CalendarCheck} flush>
      {visits.length === 0 ? (
        <Empty text="No visits yet. Invite your first visitor." />
      ) : (
        <div className="table-wrap">
          <table>
            <thead>
              <tr><th>Visitor</th><th>When</th><th>Status</th><th /></tr>
            </thead>
            <tbody>
              {visits.map((v) => {
                const link = v.status === "INVITED" ? `/portal/${v.invite_token}`
                  : v.status === "APPROVED" && v.qr_token ? `/portal/pass/${v.qr_token}` : null;
                return (
                  <tr key={v.id}>
                    <td>
                      <div className="cell-title">{v.visitor.full_name}</div>
                      <div className="cell-sub">
                        {v.purpose}
                        {v.meeting_room && ` · ${v.meeting_room}`}
                      </div>
                    </td>
                    <td className="nowrap">{formatDateTime(v.expected_arrival)}</td>
                    <td><StatusBadge status={v.status} /></td>
                    <td className="right nowrap">
                      {link && (
                        <span className="row" style={{ justifyContent: "flex-end" }}>
                          <a href={link} target="_blank" rel="noreferrer" className="small">
                            {v.status === "INVITED" ? "Registration link" : "Visitor pass"} <ExternalLink size={12} />
                          </a>
                          <button className="btn-link" title="Copy link" onClick={() => copyLink(link)}>
                            <Copy size={14} />
                          </button>
                        </span>
                      )}
                      {v.status === "WITH_HOST" && (
                        <button className="btn btn-outline btn-sm" onClick={() => run(`/reception/visits/${v.id}/checkout`)}>
                          Check out
                        </button>
                      )}
                      {v.status === "REJECTED" && <span className="small muted">{v.rejection_reason}</span>}
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      )}
    </Card>
  );
}
