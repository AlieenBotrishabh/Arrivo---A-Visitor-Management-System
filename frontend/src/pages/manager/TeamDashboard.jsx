import { CalendarClock, Hourglass, MapPin, Users } from "lucide-react";
import { useApi } from "../../hooks.js";
import { Card, Empty, Loading, PageHeader, Stat, StatusBadge, VisitorCell } from "../../components/ui.jsx";
import WaitingBoard from "../../components/WaitingBoard.jsx";
import { formatTime, initials } from "../../utils.js";

// Manager: today's visitors for everyone in the department.
export default function TeamDashboard() {
  const { data, error } = useApi("/manager/team", 10000);
  if (!data) return <Loading error={error} />;
  const { members, on_site, pending, today } = data;

  return (
    <>
      <PageHeader title="My team" subtitle={`Today's visitors for ${data.department || "your team"}.`} />

      <div className="stats">
        <Stat icon={Users} label="Team members" value={members.length} />
        <Stat icon={CalendarClock} label="Visitors today" value={today.length} tone="info" />
        <Stat icon={MapPin} label="On site now" value={on_site.length} tone="success" />
        <Stat icon={Hourglass} label="Walk-ins waiting for approval" value={pending.length} tone="warning" />
      </div>

      <div className="grid grid-side-right">
        <div className="stack">
          <Card title="On site now" icon={MapPin} action={<span className="small muted">Updates every 10 s</span>} flush>
            <WaitingBoard visits={on_site} readOnly />
          </Card>

          <Card title="Today's visits" icon={CalendarClock} flush>
            {today.length === 0 ? (
              <Empty text="No visitors for the team today." />
            ) : (
              <div className="table-wrap">
                <table>
                  <thead>
                    <tr><th>Time</th><th>Visitor</th><th>Host</th><th>Status</th></tr>
                  </thead>
                  <tbody>
                    {today.map((v) => (
                      <tr key={v.id}>
                        <td className="bold">{formatTime(v.expected_arrival)}</td>
                        <td><VisitorCell visit={v} /></td>
                        <td>{v.host.full_name}</td>
                        <td><StatusBadge status={v.status} /></td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </Card>
        </div>

        <Card title="Team" icon={Users} flush>
          {members.map((m) => (
            <div key={m.id} className="member">
              <span className="avatar">{initials(m.full_name)}</span>
              <div style={{ flex: 1 }}>
                <div className="cell-title">{m.full_name}</div>
                <div className="cell-sub">{m.role === "MANAGER" ? "Manager" : "Employee"}</div>
              </div>
              <span className={`badge ${m.visits_today ? "status-approved" : "status-invited"}`}>
                {m.visits_today} today
              </span>
            </div>
          ))}
        </Card>
      </div>
    </>
  );
}
