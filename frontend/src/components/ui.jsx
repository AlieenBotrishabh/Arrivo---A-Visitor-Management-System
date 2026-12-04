// Small building blocks used on every page.
import { useEffect } from "react";
import { BadgeCheck, X } from "lucide-react";
import NotificationBell from "./NotificationBell.jsx";
import { humanize, initials } from "../utils.js";

export function PageHeader({ title, subtitle, children }) {
  return (
    <div className="page-header">
      <div>
        <h1>{title}</h1>
        {subtitle && <p>{subtitle}</p>}
      </div>
      <div className="row">
        {children}
        <NotificationBell />
      </div>
    </div>
  );
}

export function Card({ title, icon: Icon, action, children, flush = false, className = "" }) {
  return (
    <div className={`card ${className}`}>
      {title && (
        <div className="card-header">
          <div className="card-title">
            {Icon && <Icon size={17} />}
            {title}
          </div>
          {action}
        </div>
      )}
      {flush ? children : <div className="card-body">{children}</div>}
    </div>
  );
}

export function Stat({ icon: Icon, label, value, tone = "primary" }) {
  return (
    <div className="stat">
      <div className={`stat-icon tone-${tone}`}>
        <Icon size={20} />
      </div>
      <div>
        <div className="stat-value">{value}</div>
        <div className="stat-label">{label}</div>
      </div>
    </div>
  );
}

export function Field({ label, children }) {
  return (
    <label className="field">
      <span>{label}</span>
      {children}
    </label>
  );
}

export function Empty({ text }) {
  return <div className="empty">{text}</div>;
}

export function StatusBadge({ status }) {
  return <span className={`badge status-${status.toLowerCase()}`}>{humanize(status)}</span>;
}

export function Loading({ error }) {
  return <div className="page-loading">{error || "Loading…"}</div>;
}

// Pop-up window over the page. Closes with Esc or the × button.
export function Modal({ title, subtitle, onClose, children, wide = false }) {
  useEffect(() => {
    const onKey = (e) => e.key === "Escape" && onClose();
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [onClose]);

  return (
    <div className="modal-backdrop" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
      <div className={`modal ${wide ? "modal-wide" : ""}`} role="dialog" aria-modal="true" aria-label={title}>
        <div className="modal-header">
          <div>
            <h2>{title}</h2>
            {subtitle && <p className="muted small">{subtitle}</p>}
          </div>
          <button className="icon-btn dark" onClick={onClose} aria-label="Close">
            <X size={18} />
          </button>
        </div>
        {children}
      </div>
    </div>
  );
}

// Company logo if one has been added, otherwise the Arrivo "A".
export function BrandMark({ logoUrl, size = 34 }) {
  if (logoUrl) return <img className="brand-logo-img" src={logoUrl} alt="Company logo" style={{ height: size }} />;
  return <div className="brand-logo" style={{ width: size, height: size }}>A</div>;
}

// Visitor name and company, with the photo taken at check-in and the ID that was checked.
export function VisitorCell({ visit }) {
  const check = visit.verification;
  return (
    <div className="visitor-cell">
      {check ? (
        <a href={check.photo_url} target="_blank" rel="noreferrer" title="Open photo">
          <img className="photo-thumb" src={check.photo_url} alt={visit.visitor.full_name} loading="lazy" />
        </a>
      ) : (
        <span className="avatar photo-thumb">{initials(visit.visitor.full_name)}</span>
      )}
      <div>
        <div className="cell-title">{visit.visitor.full_name}</div>
        <div className="cell-sub">{visit.visitor.company}</div>
        {check && (
          <div className="id-chip" title={`Checked by ${check.verified_by}`}>
            <BadgeCheck size={13} /> {check.id_label} {check.id_number}
          </div>
        )}
      </div>
    </div>
  );
}
