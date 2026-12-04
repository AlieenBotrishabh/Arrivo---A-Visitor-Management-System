import { AlertCircle } from "lucide-react";
import { useApi } from "../hooks.js";
import { BrandMark } from "./ui.jsx";

// Simple centered frame for the visitor pages (no login, no sidebar), with the company's logo.
export default function PortalShell({ children }) {
  const { data: settings } = useApi("/settings");
  return (
    <div className="portal">
      <div className="portal-brand">
        <BrandMark logoUrl={settings?.logo_url} />
        {settings?.company_name || "Arrivo"}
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
