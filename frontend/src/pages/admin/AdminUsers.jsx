import { useEffect, useState } from "react";
import { Settings, ShieldCheck, UserPlus, Users, UserX } from "lucide-react";
import { useAction, useApi } from "../../hooks.js";
import { useAuth } from "../../auth.jsx";
import { Card, Field, Loading, PageHeader, Stat } from "../../components/ui.jsx";
import { humanize } from "../../utils.js";

const EMPTY_USER = { full_name: "", email: "", password: "", phone: "", role: "EMPLOYEE", department: "", backup_user_id: "" };

export default function AdminUsers() {
  const { user: me } = useAuth();
  const { data: users, error, reload } = useApi("/users");
  const run = useAction(reload);

  if (!users) return <Loading error={error} />;

  const employees = users.filter((u) => u.role === "EMPLOYEE" && u.is_active);

  return (
    <>
      <PageHeader title="Users & settings" subtitle="Manage staff accounts, backup hosts and system settings." />

      <div className="stats">
        <Stat icon={Users} label="Staff accounts" value={users.length} />
        <Stat icon={ShieldCheck} label="Active" value={users.filter((u) => u.is_active).length} tone="success" />
        <Stat icon={UserX} label="Disabled" value={users.filter((u) => !u.is_active).length} tone="warning" />
      </div>

      <div className="grid grid-side-right">
        <Card title="Staff" icon={Users} flush>
          <div className="table-wrap">
            <table>
              <thead>
                <tr>
                  <th>Name</th>
                  <th>Role</th>
                  <th>Backup host</th>
                  <th>Status</th>
                </tr>
              </thead>
              <tbody>
                {users.map((u) => (
                  <tr key={u.id} style={{ opacity: u.is_active ? 1 : 0.55 }}>
                    <td>
                      <div className="cell-title">{u.full_name}</div>
                      <div className="cell-sub">
                        {u.email}
                        {u.department && ` · ${u.department}`}
                      </div>
                    </td>
                    <td>{humanize(u.role)}</td>
                    <td>
                      {u.role === "EMPLOYEE" ? (
                        <select
                          className="compact"
                          value={u.backup_user_id ?? ""}
                          onChange={(e) =>
                            run(`/users/${u.id}`, { backup_user_id: e.target.value ? Number(e.target.value) : null }, "PATCH")
                          }
                        >
                          <option value="">None</option>
                          {employees
                            .filter((e) => e.id !== u.id)
                            .map((e) => (
                              <option key={e.id} value={e.id}>{e.full_name}</option>
                            ))}
                        </select>
                      ) : (
                        <span className="muted">–</span>
                      )}
                    </td>
                    <td className="nowrap">
                      <span className={`badge ${u.is_active ? "status-with_host" : "status-invited"}`}>
                        {u.is_active ? "Active" : "Disabled"}
                      </span>{" "}
                      {u.id !== me.id && (
                        <button className="btn-link small" onClick={() => run(`/users/${u.id}`, { is_active: !u.is_active }, "PATCH")}>
                          {u.is_active ? "Disable" : "Enable"}
                        </button>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </Card>

        <div className="stack">
          <AddUserForm employees={employees} run={run} />
          <SettingsForm />
        </div>
      </div>
    </>
  );
}

function AddUserForm({ employees, run }) {
  const [form, setForm] = useState(EMPTY_USER);
  const set = (field) => (e) => setForm({ ...form, [field]: e.target.value });

  async function handleSubmit(e) {
    e.preventDefault();
    const body = { ...form, backup_user_id: form.backup_user_id ? Number(form.backup_user_id) : null };
    if (await run("/users", body)) setForm(EMPTY_USER);
  }

  return (
    <Card title="Add user" icon={UserPlus}>
      <form className="form" onSubmit={handleSubmit}>
        <Field label="Full name"><input value={form.full_name} onChange={set("full_name")} required /></Field>
        <Field label="Email"><input type="email" value={form.email} onChange={set("email")} required /></Field>
        <Field label="First password (8+ characters)">
          <input type="password" value={form.password} onChange={set("password")} minLength={8} maxLength={72} required />
        </Field>
        <div className="form-row">
          <Field label="Phone"><input value={form.phone} onChange={set("phone")} /></Field>
          <Field label="Department"><input value={form.department} onChange={set("department")} /></Field>
        </div>
        <div className="form-row">
          <Field label="Role">
            <select value={form.role} onChange={set("role")}>
              <option value="EMPLOYEE">Employee</option>
              <option value="RECEPTIONIST">Receptionist</option>
              <option value="SECURITY">Security</option>
              <option value="ADMIN">Admin</option>
            </select>
          </Field>
          <Field label="Backup host">
            <select value={form.backup_user_id} onChange={set("backup_user_id")}>
              <option value="">None</option>
              {employees.map((e) => <option key={e.id} value={e.id}>{e.full_name}</option>)}
            </select>
          </Field>
        </div>
        <button className="btn btn-primary btn-block">Add user</button>
      </form>
    </Card>
  );
}

function SettingsForm() {
  const { data, reload } = useApi("/settings");
  const run = useAction(reload);
  const [form, setForm] = useState(null);

  useEffect(() => {
    if (data) setForm(data);
  }, [data]);

  if (!form) return null;
  const set = (field) => (e) => setForm({ ...form, [field]: e.target.value });

  function handleSubmit(e) {
    e.preventDefault();
    run("/settings", {
      company_name: form.company_name,
      ack_timeout_minutes: Number(form.ack_timeout_minutes),
      qr_valid_before_minutes: Number(form.qr_valid_before_minutes),
    }, "PUT");
  }

  return (
    <Card title="Settings" icon={Settings}>
      <form className="form" onSubmit={handleSubmit}>
        <Field label="Company name"><input value={form.company_name} onChange={set("company_name")} required /></Field>
        <Field label="Host reply timeout (minutes)">
          <input type="number" min="1" value={form.ack_timeout_minutes} onChange={set("ack_timeout_minutes")} required />
        </Field>
        <Field label="QR valid from (minutes before arrival)">
          <input type="number" min="0" value={form.qr_valid_before_minutes} onChange={set("qr_valid_before_minutes")} required />
        </Field>
        <button className="btn btn-primary btn-block">Save settings</button>
      </form>
    </Card>
  );
}
