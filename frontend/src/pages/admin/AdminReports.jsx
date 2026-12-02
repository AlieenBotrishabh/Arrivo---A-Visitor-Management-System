import { AlertTriangle, BarChart3, CalendarDays, Clock, ListChecks } from "lucide-react";
import { useApi } from "../../hooks.js";
import { Card, Loading, PageHeader, Stat, StatusBadge } from "../../components/ui.jsx";
import { formatDateTime, formatMinutes } from "../../utils.js";

export default function AdminReports() {
  const { data, error } = useApi("/reports");
  if (!data) return <Loading error={error} />;

  const { visits, per_host } = data;
  const waits = visits.map((v) => v.wait_seconds).filter((s) => s != null);
  const averageWait = waits.length ? waits.reduce((a, b) => a + b, 0) / waits.length : null;

  return (
    <>
      <PageHeader title="Reports" subtitle="Waiting time and meeting time are measured separately." />

      <div className="stats">
        <Stat icon={CalendarDays} label="Total visits" value={visits.length} />
        <Stat icon={Clock} label="Average wait" value={formatMinutes(averageWait)} tone="info" />
        <Stat icon={AlertTriangle} label="Escalations" value={visits.filter((v) => v.escalation).length} tone="orange" />
        <Stat icon={ListChecks} label="Completed" value={visits.filter((v) => v.status === "CHECKED_OUT").length} tone="success" />
      </div>

      <div className="stack">
        <Card title="Waiting time per host" icon={BarChart3} flush>
          <div className="table-wrap">
            <table>
              <thead>
                <tr><th>Host</th><th>Visits</th><th>Average wait</th><th>Escalated</th></tr>
              </thead>
              <tbody>
                {per_host.map((row) => (
                  <tr key={row.host.id}>
                    <td className="cell-title">{row.host.full_name}</td>
                    <td>{row.visits}</td>
                    <td>{formatMinutes(row.avg_wait_seconds)}</td>
                    <td>
                      {row.escalated ? <span className="badge status-escalated">{row.escalated}</span> : "0"}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </Card>

        <Card title="All visits" icon={CalendarDays} flush>
          <div className="table-wrap">
            <table>
              <thead>
                <tr><th>Visitor</th><th>Host</th><th>Expected</th><th>Status</th><th>Waited</th><th>Meeting</th></tr>
              </thead>
              <tbody>
                {visits.map((v) => (
                  <tr key={v.id}>
                    <td>
                      <div className="cell-title">{v.visitor.full_name}</div>
                      <div className="cell-sub">
                        {v.visitor.company}
                        {v.visit_type === "WALK_IN" && " · walk-in"}
                      </div>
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
        </Card>
      </div>
    </>
  );
}
