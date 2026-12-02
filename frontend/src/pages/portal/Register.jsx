import { useState } from "react";
import { Navigate, useNavigate, useParams } from "react-router-dom";
import { api } from "../../api.js";
import { useApi } from "../../hooks.js";
import { Field, Loading } from "../../components/ui.jsx";
import PortalShell, { PortalError } from "../../components/PortalShell.jsx";
import { formatDateTime } from "../../utils.js";

// The visitor opens the link from the invitation email and fills in their details.
export default function Register() {
  const { inviteToken } = useParams();
  const navigate = useNavigate();
  const { data: visit, error } = useApi(`/portal/${inviteToken}`);
  const [form, setForm] = useState({ full_name: "", company: "", phone: "", email: "" });
  const [formError, setFormError] = useState("");
  const [busy, setBusy] = useState(false);

  if (error) return <PortalError message={error} />;
  if (!visit) return <Loading />;
  if (visit.qr_token) return <Navigate to={`/portal/pass/${visit.qr_token}`} replace />;

  const set = (field) => (e) => setForm({ ...form, [field]: e.target.value });

  async function handleSubmit(e) {
    e.preventDefault();
    setBusy(true);
    try {
      const result = await api(`/portal/${inviteToken}`, {
        method: "POST",
        body: { ...form, email: form.email || visit.invite_email },
      });
      navigate(`/portal/pass/${result.qr_token}`);
    } catch (err) {
      setFormError(err.message);
      setBusy(false);
    }
  }

  return (
    <PortalShell>
      <div className="card card-body">
        <h1 style={{ fontSize: 22 }}>Register your visit</h1>
        <p className="muted">
          You have been invited to {visit.company_name}. Fill in your details to get your QR pass.
        </p>

        <div className="info-box">
          <dl className="details">
            <dt>Host</dt><dd>{visit.host_name}</dd>
            <dt>Purpose</dt><dd>{visit.purpose}</dd>
            <dt>When</dt><dd>{formatDateTime(visit.expected_arrival)}</dd>
            {visit.meeting_room && (<><dt>Room</dt><dd>{visit.meeting_room}</dd></>)}
          </dl>
        </div>

        <form className="form" onSubmit={handleSubmit}>
          {formError && <div className="alert alert-error">{formError}</div>}
          <Field label="Full name"><input value={form.full_name} onChange={set("full_name")} required /></Field>
          <Field label="Company"><input value={form.company} onChange={set("company")} /></Field>
          <div className="form-row">
            <Field label="Phone"><input type="tel" value={form.phone} onChange={set("phone")} required /></Field>
            <Field label="Email">
              <input type="email" value={form.email} onChange={set("email")} placeholder={visit.invite_email} />
            </Field>
          </div>
          <button className="btn btn-primary btn-block" disabled={busy}>
            {busy ? "Saving…" : "Register and get my pass"}
          </button>
        </form>
      </div>
    </PortalShell>
  );
}
