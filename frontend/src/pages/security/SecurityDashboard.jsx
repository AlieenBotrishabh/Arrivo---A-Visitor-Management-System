import { CalendarClock, QrCode, Users } from "lucide-react";
import { useApi } from "../../hooks.js";
import { Card, Empty, Loading, PageHeader, Stat, StatusBadge } from "../../components/ui.jsx";
import { useCheckIn } from "../../components/CheckIn.jsx";
import QrScanner from "../../components/QrScanner.jsx";
import WaitingBoard from "../../components/WaitingBoard.jsx";
import { formatTime } from "../../utils.js";

// Security guard: scan passes at the gate; everything else is read-only.
export default function SecurityDashboard() {
  const { data, error, reload } = useApi("/security", 10000);
  const { start: checkIn, dialog: checkInDialog } = useCheckIn(reload);

  if (!data) return <Loading error={error} />;
  const { board, expected } = data;

  return (
    <>
      <PageHeader title="Security gate" subtitle="Verify passes, IDs and faces, and see who is on site." />
      {checkInDialog}

      <div className="stats">
        <Stat icon={Users} label="Visitors on site" value={board.length} tone="success" />
        <Stat icon={CalendarClock} label="Expected today" value={expected.length} />
      </div>

      <div className="grid grid-side">
        <Card title="Scan QR pass" icon={QrCode}>
          <QrScanner onCheckIn={checkIn} />
        </Card>

        <div className="stack">
          <Card title="Visitors on site" icon={Users} action={<span className="small muted">Updates every 10 s</span>} flush>
            <WaitingBoard visits={board} readOnly />
          </Card>

          <Card title="Expected today" icon={CalendarClock} flush>
            {expected.length === 0 ? (
              <Empty text="No more visitors expected today." />
            ) : (
              <div className="table-wrap">
                <table>
                  <thead>
                    <tr><th>Time</th><th>Visitor</th><th>Host</th><th>Status</th></tr>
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
