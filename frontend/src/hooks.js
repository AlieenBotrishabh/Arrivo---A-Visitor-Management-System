import { useCallback, useEffect, useState } from "react";
import { api } from "./api.js";
import { useToast } from "./components/Toast.jsx";

// Load data from the API. With pollMs, reload it every few seconds
// (the design uses polling every 10 s instead of WebSockets).
export function useApi(path, pollMs = 0) {
  const [data, setData] = useState(null);
  const [error, setError] = useState("");

  const reload = useCallback(
    () =>
      api(path)
        .then((result) => {
          setData(result);
          setError("");
        })
        .catch((e) => setError(e.message)),
    [path]
  );

  useEffect(() => {
    reload();
    if (!pollMs) return;
    const id = setInterval(reload, pollMs);
    return () => clearInterval(id);
  }, [reload, pollMs]);

  return { data, error, reload };
}

// Send a change to the API, show the result as a toast, then reload the page data.
export function useAction(reload) {
  const toast = useToast();
  return async function run(path, body, method = "POST") {
    try {
      const result = await api(path, { method, body });
      if (result?.message) toast(result.message);
      if (reload) await reload();
      return result;
    } catch (e) {
      toast(e.message, "error");
      return null;
    }
  };
}

// Current time, updated every second (for countdown timers).
export function useNow() {
  const [now, setNow] = useState(Date.now());
  useEffect(() => {
    const id = setInterval(() => setNow(Date.now()), 1000);
    return () => clearInterval(id);
  }, []);
  return now;
}
