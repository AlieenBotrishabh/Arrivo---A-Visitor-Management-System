import { Navigate, Route, Routes } from "react-router-dom";
import { HOME, useAuth } from "./auth.jsx";
import Layout from "./components/Layout.jsx";
import Login from "./pages/Login.jsx";
import AdminUsers from "./pages/admin/AdminUsers.jsx";
import Reports from "./pages/Reports.jsx";
import HostDashboard from "./pages/host/HostDashboard.jsx";
import TeamDashboard from "./pages/manager/TeamDashboard.jsx";
import ReceptionDashboard from "./pages/reception/ReceptionDashboard.jsx";
import SecurityDashboard from "./pages/security/SecurityDashboard.jsx";
import Register from "./pages/portal/Register.jsx";
import Pass from "./pages/portal/Pass.jsx";

// Only users with one of these roles may open the page; others go to their own dashboard.
function Only({ roles, children }) {
  const { user } = useAuth();
  return roles.includes(user.role) ? children : <Navigate to={HOME[user.role]} replace />;
}

function Home() {
  const { user } = useAuth();
  return <Navigate to={user ? HOME[user.role] : "/login"} replace />;
}

export default function App() {
  const { loading } = useAuth();
  if (loading) return <div className="page-loading">Loading…</div>;

  return (
    <Routes>
      {/* Public */}
      <Route path="/login" element={<Login />} />
      <Route path="/portal/pass/:qrToken" element={<Pass />} />
      <Route path="/portal/:inviteToken" element={<Register />} />

      {/* Staff (Layout sends signed-out users to /login) */}
      <Route element={<Layout />}>
        <Route path="/admin" element={<Only roles={["ADMIN"]}><AdminUsers /></Only>} />
        <Route path="/admin/reports" element={<Navigate to="/reports" replace />} />
        <Route path="/reports" element={<Only roles={["ADMIN", "MANAGER"]}><Reports /></Only>} />
        <Route path="/host" element={<Only roles={["EMPLOYEE", "MANAGER"]}><HostDashboard /></Only>} />
        <Route path="/team" element={<Only roles={["MANAGER"]}><TeamDashboard /></Only>} />
        <Route path="/reception" element={<Only roles={["RECEPTIONIST"]}><ReceptionDashboard /></Only>} />
        <Route path="/security" element={<Only roles={["SECURITY"]}><SecurityDashboard /></Only>} />
      </Route>

      <Route path="*" element={<Home />} />
    </Routes>
  );
}
