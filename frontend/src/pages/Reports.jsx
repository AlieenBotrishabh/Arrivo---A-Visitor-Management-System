import { useState } from "react";
import {
  AlertTriangle, BadgeCheck, BarChart3, CalendarDays, CalendarX, CheckCircle2, Clock, FileDown,
  FileSpreadsheet, Footprints, Handshake, Printer, UserCheck, Users,
} from "lucide-react";
import { useApi } from "../hooks.js";
import { Card, Empty, Field, Loading, PageHeader, Stat, StatusBadge, VisitorCell } from "../components/ui.jsx";
import { formatDateTime, formatMinutes, humanize } from "../utils.js";

const STATUSES = ["INVITED", "APPROVED", "PENDING_APPROVAL", "REJECTED", "CHECKED_IN", "ESCALATED", "WITH_HOST",
  "CHECKED_OUT", "RESCHEDULED", "CANCELLED"];

// Dates as YYYY-MM-DD in local time (what <input type="date"> and the API use).
const isoDate = (date) => date.toLocaleDateString("en-CA");
function daysAgo(days) {
  const date = new Date();
  date.setDate(date.getDate() - days);
  return isoDate(date);
}
const PRESETS = [
  { label: "Today", start: () => daysAgo(0) },
  { label: "7 days", start: () => daysAgo(6) },
  { label: "30 days", start: () => daysAgo(29) },
  { label: "This month", start: () => isoDate(new Date(new Date().getFullYear(), new Date().getMonth(), 1)) },
];

// Report generator: admins see every visit, managers their department. Download as CSV or PDF, or print.
export default function Reports() {
  const [filters, setFilters] = useState({ start: daysAgo(6), end: daysAgo(0), host_id: "", status: "", visit_type: "" });
  const query = new URLSearchParams(Object.entries(filters).filter(([, value]) => value)).toString();
  const { data, error } = useApi(`/reports?${query}`);
  const set = (field) => (e) => setFilters({ ...filters, [field]: e.target.value });

  if (!data) return <Loading error={error} />;
  const { summary: s, per_host, per_day, id_types, visits } = data;

  return (
    <>
      <PageHeader title="Reports" subtitle={`Visits by expected date · ${data.scope}`}>
        <a className="btn btn-outline btn-sm" href={`/api/reports/export?format=csv&${query}`}>
          <FileSpreadsheet size={15} /> CSV
        </a>
        <a className="btn btn-outline btn-sm" href={`/api/reports/export?format=pdf&${query}`}>
          <FileDown size={15} /> PDF
        </a>
        <button className="btn btn-outline btn-sm no-print" onClick={() => window.print()}>
          <Printer size={15} /> Print
        </button>
      </PageHeader>

      <Card className="filters no-print">
        <div className="filter-row">
          <Field label="From"><input type="date" value={filters.start} max={filters.end} onChange={set("start")} /></Field>
          <Field label="To"><input type="date" value={filters.end} min={filters.start} onChange={set("end")} /></Field>
          <Field label="Host">
            <select value={filters.host_id} onChange={set("host_id")}>
              <option value="">All hosts</option>
              {data.hosts.map((h) => <option key={h.id} value={h.id}>{h.full_name}</option>)}
            </select>
          </Field>
          <Field label="Status">
            <select value={filters.status} onChange={set("status")}>
              <option value="">Any status</option>
              {STATUSES.map((status) => <option key={status} value={status}>{humanize(status)}</option>)}
            </select>
          </Field>
          <Field label="Type">
            <select value={filters.visit_type} onChange={set("visit_type")}>
              <option value="">Invited and walk-ins</option>
              <option value="INVITED">Invited</option>
              <option value="WALK_IN">Walk-ins</option>
            </select>
          </Field>
        </div>
        <div className="row mt-2">
          {PRESETS.map((preset) => (
            <button
              key={preset.label}
              className={`chip ${filters.start === preset.start() && filters.end === daysAgo(0) ? "active" : ""}`}
              onClick={() => setFilters({ ...filters, start: preset.start(), end: daysAgo(0) })}
            >
              {preset.label}
            </button>
          ))}
          {error && <span className="small" style={{ color: "var(--danger)" }}>{error}</span>}
        </div>
      </Card>

      <div className="print-only small muted">
        {filters.start} to {filters.end} · {data.scope}
      </div>

      <div className="stats mt-3">
        <Stat icon={CalendarDays} label="Visits" value={s.total} />
        <Stat icon={UserCheck} label="Arrived" value={s.arrived} tone="info" />
        <Stat icon={CheckCircle2} label="Completed" value={s.completed} tone="success" />
        <Stat icon={Footprints} label="Walk-ins" value={s.walk_ins} tone="warning" />
        <Stat icon={CalendarX} label="No-shows" value={s.no_shows} tone="warning" />
        <Stat icon={AlertTriangle} label="Escalations" value={s.escalations} tone="orange" />
        <Stat icon={BadgeCheck} label="ID verified" value={s.id_verified} tone="success" />
        <Stat icon={Clock} label="Average wait" value={formatMinutes(s.avg_wait_seconds)} tone="info" />
        <Stat icon={Handshake} label="Average meeting" value={formatMinutes(s.avg_meeting_seconds)} />
      </div>

      <div className="grid grid-side-right">
        <Card title="Visits per day" icon={BarChart3}>
          <DayChart days={per_day} />
        </Card>
        <Card title="ID checked at check-in" icon={BadgeCheck}>
          {id_types.length === 0 ? (
            <Empty text="No check-ins in this range." />
          ) : (
            <div className="bars">
              {id_types.map((row) => (
                <div key={row.id_type} className="bar-row">
                  <span>{row.label}</span>
                  <div className="bar-track"><div className="bar-fill" style={{ width: `${(row.count / s.id_verified) * 100}%` }} /></div>
                  <span className="bold">{row.count}</span>
                </div>
              ))}
            </div>
          )}
        </Card>
      </div>

      <div className="stack mt-3">
        <Card title="Per host" icon={Users} flush>
          {per_host.length === 0 ? (
            <Empty text="No visits in this range." />
          ) : (
            <div className="table-wrap">
              <table>
                <thead>
                  <tr><th>Host</th><th>Department</th><th>Visits</th><th>Arrived</th><th>Average wait</th><th>Escalated</th></tr>
                </thead>
                <tbody>
                  {per_host.map((row) => (
                    <tr key={row.host.id}>
                      <td className="cell-title">{row.host.full_name}</td>
                      <td>{row.host.department || "–"}</td>
                      <td>{row.visits}</td>
                      <td>{row.arrived}</td>
                      <td>{formatMinutes(row.avg_wait_seconds)}</td>
                      <td>{row.escalated ? <span className="badge status-escalated">{row.escalated}</span> : "0"}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </Card>

        <Card
          title={`Visits (${s.total})`}
          icon={CalendarDays}
          action={data.truncated && <span className="small muted">Showing the latest {visits.length}; downloads have all</span>}
          flush
        >
          {visits.length === 0 ? (
            <Empty text="No visits match these filters." />
          ) : (
            <div className="table-wrap">
              <table>
                <thead>
                  <tr><th>Visitor</th><th>Host</th><th>Expected</th><th>Status</th><th>Waited</th><th>Meeting</th></tr>
                </thead>
                <tbody>
                  {visits.map((v) => (
                    <tr key={v.id}>
                      <td>
                        <VisitorCell visit={v} />
                        {v.visit_type === "WALK_IN" && <div className="cell-sub">Walk-in</div>}
                      </td>
                      <td>{v.host.full_name}</td>
                      <td className="nowrap">{formatDateTime(v.expected_arrival)}</td>
                      <td>
                        <StatusBadge status={v.status} />
                        {v.escalation && <AlertTriangle size={14} color="var(--orange)" style={{ marginLeft: 6 }} />}
                      </td>
                      <td>{formatMinutes(v.wait_seconds)}</td>
                      <td>{formatMinutes(v.meeting_seconds)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </Card>
      </div>
    </>
  );
}

// Simple bar chart: one bar per day.
function DayChart({ days }) {
  const max = Math.max(1, ...days.map((d) => d.visits));
  const every = Math.ceil(days.length / 10); // label at most ~10 days
  return (
    <div className="day-chart">
      {days.map((d, i) => {
        const date = new Date(`${d.date}T00:00`);
        return (
          <div key={d.date} className="day" title={`${date.toLocaleDateString([], { day: "numeric", month: "short" })}: ${d.visits}`}>
            <span className="day-count">{d.visits || ""}</span>
            <div className="day-bar" style={{ height: `${(d.visits / max) * 100}%` }} />
            <span className="day-label">
              {i % every === 0 ? date.toLocaleDateString([], { day: "numeric", month: "short" }) : ""}
            </span>
          </div>
        );
      })}
    </div>
  );
}
