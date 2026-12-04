import { useState } from "react";
import { Navigate, useNavigate } from "react-router-dom";
import { BadgeCheck, BellRing, QrCode, Timer, UserCheck } from "lucide-react";
import { HOME, useAuth } from "../auth.jsx";
import { useApi } from "../hooks.js";
import { BrandMark, Field } from "../components/ui.jsx";
import { humanize, initials } from "../utils.js";

export default function Login() {
  const { user, login } = useAuth();
  const navigate = useNavigate();
  const { data: demoUsers } = useApi("/demo-users");
  const { data: settings } = useApi("/settings");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  if (user) return <Navigate to={HOME[user.role]} replace />;

  async function handleSubmit(e) {
    e.preventDefault();
    setBusy(true);
    setError("");
    try {
      const signedIn = await login(email, password);
      navigate(HOME[signedIn.role]);
    } catch (err) {
      setError(err.message);
      setBusy(false);
    }
  }

  return (
    <div className="login">
      <section className="login-hero">
        <div className="brand" style={{ padding: 0 }}>
          <BrandMark logoUrl={settings?.logo_url} size={40} />
          <div>
            <div className="brand-name">{settings?.company_name || "Arrivo"}</div>
            <div className="brand-company">Visitor management by Arrivo</div>
          </div>
        </div>

        <div>
          <h1>Welcome every visitor, on time.</h1>
          <p>Invitations, QR check-in, walk-in approvals and host alerts in one simple place.</p>
          <ul className="hero-list">
            <li><QrCode size={18} /> QR check-in at reception and the gate</li>
            <li><BadgeCheck size={18} /> Government ID and photo checked at entry</li>
            <li><UserCheck size={18} /> Hosts approve walk-ins in one click</li>
            <li><BellRing size={18} /> Instant arrival alerts for hosts</li>
            <li><Timer size={18} /> Escalation to a backup host after 5 minutes</li>
          </ul>
        </div>

        <div className="small" style={{ color: "#a5a8e8" }}>Visitor Management System</div>
      </section>

      <section className="login-form-side">
        <div className="login-box">
          <div className="login-mobile-brand">
            <BrandMark logoUrl={settings?.logo_url} /> {settings?.company_name || "Arrivo"}
          </div>
          <h2>Sign in</h2>
          <p className="muted">Staff only. Visitors use the link in their invitation email.</p>

          <form className="form mt-3" onSubmit={handleSubmit}>
            {error && <div className="alert alert-error">{error}</div>}
            <Field label="Email">
              <input type="email" value={email} onChange={(e) => setEmail(e.target.value)} required autoFocus />
            </Field>
            <Field label="Password">
              <input type="password" value={password} onChange={(e) => setPassword(e.target.value)} required />
            </Field>
            <button className="btn btn-primary btn-block" disabled={busy}>
              {busy ? "Signing in…" : "Sign in"}
            </button>
          </form>

          {demoUsers && (
            <div className="mt-3">
              <div className="small bold">
                Demo accounts <span className="muted">(password: DEMO_PASSWORD in backend/.env)</span>
              </div>
              <div className="demo-users">
                {demoUsers.map((u) => (
                  <button key={u.email} type="button" className="demo-user" onClick={() => setEmail(u.email)}>
                    <span className="avatar">{initials(u.full_name)}</span>
                    <span>
                      <div className="bold">{u.full_name}</div>
                      <div className="small muted">{humanize(u.role)}</div>
                    </span>
                  </button>
                ))}
              </div>
            </div>
          )}
        </div>
      </section>
    </div>
  );
}
