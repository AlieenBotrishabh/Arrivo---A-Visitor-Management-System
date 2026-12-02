import { Navigate, Route, Routes } from "react-router-dom";
import { HOME, useAuth } from "./auth.jsx";
import Layout from "./components/Layout.jsx";
import Login from "./pages/Login.jsx";
import AdminUsers from "./pages/admin/AdminUsers.jsx";
import AdminReports from "./pages/admin/AdminReports.jsx";
import HostDashboard from "./pages/host/HostDashboard.jsx";
import ReceptionDashboard from "./pages/reception/ReceptionDashboard.jsx";
import SecurityDashboard from "./pages/security/SecurityDashboard.jsx";
import Register from "./pages/portal/Register.jsx";
import Pass from "./pages/portal/Pass.jsx";

// Only users with this role may open the page; others go to their own dashboard.
function Only({ role, children }) {
  const { user } = useAuth();
  return user.role === role ? children : <Navigate to={HOME[user.role]} replace />;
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
        <Route path="/admin" element={<Only role="ADMIN"><AdminUsers /></Only>} />
        <Route path="/admin/reports" element={<Only role="ADMIN"><AdminReports /></Only>} />
        <Route path="/host" element={<Only role="EMPLOYEE"><HostDashboard /></Only>} />
        <Route path="/reception" element={<Only role="RECEPTIONIST"><ReceptionDashboard /></Only>} />
        <Route path="/security" element={<Only role="SECURITY"><SecurityDashboard /></Only>} />
      </Route>

      <Route path="*" element={<Home />} />
    </Routes>
  );
}
