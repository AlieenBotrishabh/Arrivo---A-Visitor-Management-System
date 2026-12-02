import { AlertCircle } from "lucide-react";

// Simple centered frame for the visitor pages (no login, no sidebar).
export default function PortalShell({ children }) {
  return (
    <div className="portal">
      <div className="portal-brand">
        <div className="brand-logo">A</div>
        Arrivo
      </div>
      <div className="portal-card">{children}</div>
    </div>
  );
}

export function PortalError({ message }) {
  return (
    <PortalShell>
      <div className="card card-body" style={{ textAlign: "center", padding: 40 }}>
        <AlertCircle size={36} color="var(--warning)" />
        <h2 className="mt-2" style={{ fontSize: 18 }}>Link not available</h2>
        <p className="muted">{message}</p>
      </div>
    </PortalShell>
  );
}
