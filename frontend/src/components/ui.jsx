// Small building blocks used on every page.
import NotificationBell from "./NotificationBell.jsx";
import { humanize } from "../utils.js";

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
