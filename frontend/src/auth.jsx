import { createContext, useContext, useEffect, useState } from "react";
import { api } from "./api.js";

// Dashboard for each role.
export const HOME = {
  ADMIN: "/admin",
  RECEPTIONIST: "/reception",
  SECURITY: "/security",
  EMPLOYEE: "/host",
  MANAGER: "/host", // a manager is a host too, with a Team page and Reports
};

const AuthContext = createContext(null);

export function AuthProvider({ children }) {
  const [user, setUser] = useState(null);
  const [loading, setLoading] = useState(true);

  // Who is signed in? (the backend keeps the session in an HttpOnly cookie)
  useEffect(() => {
    api("/auth/me")
      .then(setUser)
      .catch(() => setUser(null))
      .finally(() => setLoading(false));
  }, []);

  async function login(email, password) {
    const { user: signedIn } = await api("/auth/login", { method: "POST", body: { email, password } });
    setUser(signedIn);
    return signedIn;
  }

  async function logout() {
    await api("/auth/logout", { method: "POST" });
    setUser(null);
  }

  return <AuthContext.Provider value={{ user, loading, login, logout }}>{children}</AuthContext.Provider>;
}

export const useAuth = () => useContext(AuthContext);
