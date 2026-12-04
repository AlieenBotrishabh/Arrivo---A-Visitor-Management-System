import { Navigate, NavLink, Outlet } from "react-router-dom";
import { BarChart3, CalendarCheck, ConciergeBell, LogOut, ShieldCheck, UsersRound, Users } from "lucide-react";
import { useAuth } from "../auth.jsx";
import { useApi } from "../hooks.js";
import { humanize, initials } from "../utils.js";
import { BrandMark } from "./ui.jsx";

// Sidebar links for each role.
const NAV = {
  ADMIN: [
    { to: "/admin", label: "Users & settings", icon: Users },
    { to: "/reports", label: "Reports", icon: BarChart3 },
  ],
  RECEPTIONIST: [{ to: "/reception", label: "Front desk", icon: ConciergeBell }],
  SECURITY: [{ to: "/security", label: "Gate", icon: ShieldCheck }],
  EMPLOYEE: [{ to: "/host", label: "My visits", icon: CalendarCheck }],
  MANAGER: [
    { to: "/host", label: "My visits", icon: CalendarCheck },
    { to: "/team", label: "My team", icon: UsersRound },
    { to: "/reports", label: "Reports", icon: BarChart3 },
  ],
};

// Page frame for signed-in staff: sidebar on the left, page on the right.
export default function Layout() {
  const { user, logout } = useAuth();
  const { data: settings } = useApi("/settings");

  if (!user) return <Navigate to="/login" replace />;

  return (
    <div className="app">
      <aside className="sidebar">
        <div className="brand">
          <BrandMark logoUrl={settings?.logo_url} />
          <div>
            <div className="brand-name">Arrivo</div>
            <div className="brand-company">{settings?.company_name}</div>
          </div>
        </div>

        <nav className="nav">
          {NAV[user.role].map(({ to, label, icon: Icon }) => (
            <NavLink key={to} to={to} end title={label}>
              <Icon size={18} />
              <span className="nav-label">{label}</span>
            </NavLink>
          ))}
        </nav>

        <div className="user-box">
          <div className="avatar">{initials(user.full_name)}</div>
          <div>
            <div className="name">{user.full_name}</div>
            <div className="role">{humanize(user.role)}</div>
          </div>
          <button className="icon-btn" onClick={logout} title="Log out" aria-label="Log out">
            <LogOut size={18} />
          </button>
        </div>
      </aside>

      <main className="main">
        <Outlet />
      </main>
    </div>
  );
}
