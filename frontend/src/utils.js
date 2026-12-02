// Formatting helpers. The API sends times as ISO strings in local time.

export const formatTime = (iso) =>
  iso ? new Date(iso).toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" }) : "–";

export const formatDateTime = (iso) =>
  iso
    ? new Date(iso).toLocaleString([], { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" })
    : "–";

export const formatMinutes = (seconds) => (seconds == null ? "–" : `${Math.round(seconds / 60)} min`);

// "PENDING_APPROVAL" -> "Pending approval"
export const humanize = (text) => {
  const s = text.toLowerCase().replace(/_/g, " ");
  return s.charAt(0).toUpperCase() + s.slice(1);
};

export const secondsUntil = (iso, now) => Math.round((new Date(iso) - now) / 1000);

// 125 -> "2:05"
export const formatCountdown = (seconds) =>
  seconds <= 0 ? "0:00" : `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}`;

export const initials = (name) =>
  name
    .split(" ")
    .map((part) => part[0])
    .slice(0, 2)
    .join("")
    .toUpperCase();
