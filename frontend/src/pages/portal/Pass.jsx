import { useParams } from "react-router-dom";
import { MapPin } from "lucide-react";
import { useApi } from "../../hooks.js";
import { Loading, StatusBadge } from "../../components/ui.jsx";
import PortalShell, { PortalError } from "../../components/PortalShell.jsx";
import { formatDateTime } from "../../utils.js";

// The visitor's QR pass, shown at reception on the day of the visit.
export default function Pass() {
  const { qrToken } = useParams();
  const { data: visit, error } = useApi(`/portal/pass/${qrToken}`);

  if (error) return <PortalError message={error} />;
  if (!visit) return <Loading />;

  return (
    <PortalShell>
      <div className="card pass">
        <div className="pass-top">
          <div className="bold">{visit.company_name}</div>
          <div className="small">Visitor pass</div>
        </div>

        <img className="pass-qr" src={`/api/portal/qr/${qrToken}.png`} alt="Your QR code" />
        <h1 style={{ fontSize: 20 }}>{visit.visitor.full_name}</h1>
        <div className="muted">{visit.visitor.company}</div>
        <div className="mt-2"><StatusBadge status={visit.status} /></div>

        <div className="card-body">
          <dl className="details">
            <dt>When</dt><dd>{formatDateTime(visit.expected_arrival)}</dd>
            <dt>Host</dt><dd>{visit.host_name}</dd>
            <dt>Purpose</dt><dd>{visit.purpose}</dd>
            {visit.meeting_room && (<><dt>Room</dt><dd>{visit.meeting_room}</dd></>)}
            <dt>Code</dt><dd><code>{qrToken}</code></dd>
          </dl>
        </div>

        <div className="pass-footer">
          <MapPin size={16} style={{ flexShrink: 0 }} />
          <span>
            Go to the reception desk on the ground floor and show this QR code. Please bring a photo ID.
            The code works from {visit.qr_valid_before_minutes} minutes before your visit.
          </span>
        </div>
      </div>
    </PortalShell>
  );
}
