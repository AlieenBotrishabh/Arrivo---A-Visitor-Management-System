import { useState } from "react";
import { AlertTriangle, CalendarClock, Clock, Footprints, QrCode, UserPlus, Users } from "lucide-react";
import { useAction, useApi } from "../../hooks.js";
import { Card, Empty, Field, Loading, PageHeader, Stat, StatusBadge } from "../../components/ui.jsx";
import { useCheckIn } from "../../components/CheckIn.jsx";
import QrScanner from "../../components/QrScanner.jsx";
import WaitingBoard from "../../components/WaitingBoard.jsx";
import { formatTime } from "../../utils.js";

export default function ReceptionDashboard() {
  const { data, error, reload } = useApi("/reception", 10000);
  const run = useAction(reload);
  // Scan or click "Check in" -> the pass is checked -> a window asks for the ID and a photo.
  const { start: checkIn, dialog: checkInDialog } = useCheckIn(reload);

  if (!data) return <Loading error={error} />;
  const { board, walk_ins, expected, hosts } = data;

  return (
    <>
      <PageHeader title="Front desk" subtitle="Check visitors in, register walk-ins and watch the waiting board." />
      {checkInDialog}

      <div className="stats">
        <Stat icon={Clock} label="Waiting for host" value={board.filter((v) => v.status === "CHECKED_IN").length} tone="info" />
        <Stat icon={AlertTriangle} label="Escalated" value={board.filter((v) => v.status === "ESCALATED").length} tone="orange" />
        <Stat icon={Users} label="With host" value={board.filter((v) => v.status === "WITH_HOST").length} tone="success" />
        <Stat icon={CalendarClock} label="Expected today" value={expected.length} />
      </div>

      <div className="grid grid-side">
        <div className="stack">
          <Card title="Scan QR pass" icon={QrCode}>
            <QrScanner onCheckIn={checkIn} />
          </Card>
          <WalkInForm hosts={hosts} run={run} />
        </div>

        <div className="stack">
          <Card title="Waiting board" icon={Clock} action={<span className="small muted">Updates every 10 s</span>} flush>
            <WaitingBoard visits={board} onAction={(path) => run(path)} />
          </Card>

          <Card title="Walk-in requests today" icon={Footprints} flush>
            {walk_ins.length === 0 ? (
              <Empty text="No walk-in requests today." />
            ) : (
              <div className="table-wrap">
                <table>
                  <thead>
                    <tr><th>Visitor</th><th>Host</th><th>Status</th><th /></tr>
                  </thead>
                  <tbody>
                    {walk_ins.map((v) => (
                      <tr key={v.id}>
                        <td>
                          <div className="cell-title">{v.visitor.full_name}</div>
                          <div className="cell-sub">{v.visitor.company}</div>
                        </td>
                        <td>{v.host.full_name}</td>
                        <td><StatusBadge status={v.status} /></td>
                        <td className="right">
                          {v.status === "PENDING_APPROVAL" && <span className="small muted">Waiting for host…</span>}
                          {v.status === "APPROVED" && (
                            <button className="btn btn-primary btn-sm" onClick={() => checkIn(v.qr_token)}>Check in</button>
                          )}
                          {v.status === "REJECTED" && <span className="small" style={{ color: "var(--danger)" }}>{v.rejection_reason}</span>}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </Card>

          <Card title="Expected today" icon={CalendarClock} flush>
            {expected.length === 0 ? (
              <Empty text="No more visitors expected today." />
            ) : (
              <div className="table-wrap">
                <table>
                  <thead>
                    <tr><th>Time</th><th>Visitor</th><th>Host</th><th>Status</th><th /></tr>
                  </thead>
                  <tbody>
                    {expected.map((v) => (
                      <tr key={v.id}>
                        <td className="bold">{formatTime(v.expected_arrival)}</td>
                        <td>
                          <div className="cell-title">{v.visitor.full_name}</div>
                          <div className="cell-sub">{v.visitor.company}</div>
                        </td>
                        <td>{v.host.full_name}</td>
                        <td><StatusBadge status={v.status} /></td>
                        <td className="right">
                          {v.status === "APPROVED" ? (
                            <button className="btn btn-primary btn-sm" onClick={() => checkIn(v.qr_token)}>Check in</button>
                          ) : (
                            <span className="small muted">Not registered</span>
                          )}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </Card>
        </div>
      </div>
    </>
  );
}

const EMPTY_WALK_IN = { full_name: "", company: "", phone: "", email: "", host_id: "", purpose: "" };

function WalkInForm({ hosts, run }) {
  const [form, setForm] = useState(EMPTY_WALK_IN);
  const set = (field) => (e) => setForm({ ...form, [field]: e.target.value });

  async function handleSubmit(e) {
    e.preventDefault();
    if (await run("/reception/walkin", { ...form, host_id: Number(form.host_id) })) setForm(EMPTY_WALK_IN);
  }

  return (
    <Card title="Register a walk-in" icon={UserPlus}>
      <form className="form" onSubmit={handleSubmit}>
        <Field label="Full name"><input value={form.full_name} onChange={set("full_name")} required /></Field>
        <Field label="Company"><input value={form.company} onChange={set("company")} /></Field>
        <div className="form-row">
          <Field label="Phone"><input value={form.phone} onChange={set("phone")} required /></Field>
          <Field label="Email"><input type="email" value={form.email} onChange={set("email")} /></Field>
        </div>
        <Field label="Host">
          <select value={form.host_id} onChange={set("host_id")} required>
            <option value="">Choose a host</option>
            {hosts.map((h) => (
              <option key={h.id} value={h.id}>{h.full_name} · {h.department}</option>
            ))}
          </select>
        </Field>
        <Field label="Purpose"><input value={form.purpose} onChange={set("purpose")} required /></Field>
        <button className="btn btn-primary btn-block">Send to host for approval</button>
      </form>
    </Card>
  );
}
