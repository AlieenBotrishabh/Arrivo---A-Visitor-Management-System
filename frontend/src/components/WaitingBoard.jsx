import { CheckCircle2, Phone } from "lucide-react";
import { useNow } from "../hooks.js";
import { formatCountdown, formatMinutes, formatTime, secondsUntil } from "../utils.js";
import { Empty, StatusBadge } from "./ui.jsx";

// Visitors on site, with the 5-minute host-reply countdown.
// The row turns orange when the time is up (design PDF, section 4.4).
export default function WaitingBoard({ visits, readOnly = false, onAction }) {
  const now = useNow();

  if (!visits.length) return <Empty text="No visitors on site right now." />;

  return (
    <div className="table-wrap">
      <table>
        <thead>
          <tr>
            <th>Visitor</th>
            <th>Host</th>
            <th>Arrived</th>
            <th>Status</th>
            {!readOnly && <th />}
          </tr>
        </thead>
        <tbody>
          {visits.map((v) => {
            const waiting = v.status !== "WITH_HOST" && !v.acknowledged_at;
            const left = waiting ? secondsUntil(v.ack_deadline, now) : null;
            const overdue = v.status === "ESCALATED" || (waiting && left <= 0);
            const openEscalation = v.escalation && !v.escalation.resolved_at;

            return (
              <tr key={v.id} className={overdue ? "escalated" : ""}>
                <td>
                  <div className="cell-title">{v.visitor.full_name}</div>
                  <div className="cell-sub">{v.visitor.company}</div>
                </td>
                <td>
                  {v.host.full_name}
                  {v.meeting_room && <div className="cell-sub">{v.meeting_room}</div>}
                </td>
                <td className="nowrap">{formatTime(v.arrived_at)}</td>
                <td>
                  <StatusBadge status={v.status} />
                  <div className="small mt-1">
                    {v.status === "WITH_HOST" && `With host · waited ${formatMinutes(v.wait_seconds)}`}
                    {v.status !== "WITH_HOST" && v.acknowledged_at && (
                      <span className="row">
                        <CheckCircle2 size={14} color="var(--success)" /> {v.host_note}
                      </span>
                    )}
                    {waiting && (
                      <span className={`timer ${left <= 0 ? "overdue" : ""}`}>
                        {left > 0 ? `${formatCountdown(left)} left` : "No reply from host"}
                      </span>
                    )}
                  </div>
                  {v.escalation && (
                    <div className="contact">
                      <Phone size={13} /> Call {v.escalation.alternate_contact || "the host's team"}
                      {!openEscalation && <span className="muted"> · resolved</span>}
                    </div>
                  )}
                </td>
                {!readOnly && (
                  <td className="right nowrap">
                    {v.status === "WITH_HOST" ? (
                      <button className="btn btn-outline btn-sm" onClick={() => onAction(`/reception/visits/${v.id}/checkout`)}>
                        Check out
                      </button>
                    ) : (
                      <div className="row" style={{ justifyContent: "flex-end" }}>
                        {openEscalation && (
                          <button className="btn btn-outline btn-sm" onClick={() => onAction(`/reception/escalations/${v.escalation.id}/resolve`)}>
                            Resolve
                          </button>
                        )}
                        <button className="btn btn-success btn-sm" onClick={() => onAction(`/reception/visits/${v.id}/met`)}>
                          Host met
                        </button>
                      </div>
                    )}
                  </td>
                )}
              </tr>
            );
          })}
        </tbody>
      </table>
    </div>
  );
}
