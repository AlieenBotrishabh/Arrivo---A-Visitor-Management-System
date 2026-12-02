// Small fetch wrapper for the FastAPI backend (/api is proxied by Vite).
export async function api(path, { method = "GET", body } = {}) {
  const res = await fetch(`/api${path}`, {
    method,
    headers: body ? { "Content-Type": "application/json" } : {},
    body: body ? JSON.stringify(body) : undefined,
  });
  const data = await res.json().catch(() => null);

  if (!res.ok) {
    // FastAPI sends { detail: "message" } (or a list for form validation errors).
    const message = typeof data?.detail === "string" ? data.detail : "Please check the form and try again.";
    const error = new Error(message);
    error.status = res.status;
    throw error;
  }
  return data;
}
