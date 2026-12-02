import { useEffect, useRef, useState } from "react";
import { Bell } from "lucide-react";
import { api } from "../api.js";
import { useApi } from "../hooks.js";
import { formatTime, humanize } from "../utils.js";

// In-app notifications, refreshed every 10 seconds.
export default function NotificationBell() {
  const { data, reload } = useApi("/notifications", 10000);
  const [open, setOpen] = useState(false);
  const boxRef = useRef(null);

  // Close the panel when clicking outside it.
  useEffect(() => {
    if (!open) return;
    const close = (e) => !boxRef.current.contains(e.target) && setOpen(false);
    document.addEventListener("mousedown", close);
    return () => document.removeEventListener("mousedown", close);
  }, [open]);

  async function markAllRead() {
    await api("/notifications/read", { method: "POST" });
    reload();
  }

  const unread = data?.unread ?? 0;
  const items = data?.items ?? [];

  return (
    <div className="bell" ref={boxRef}>
      <button className="btn btn-outline" onClick={() => setOpen(!open)} aria-label="Notifications">
        <Bell size={17} />
      </button>
      {unread > 0 && <span className="bell-count">{unread}</span>}

      {open && (
        <div className="bell-panel">
          <div className="card-header">
            <span className="card-title">Notifications</span>
            {unread > 0 && (
              <button className="btn-link small" onClick={markAllRead}>
                Mark all as read
              </button>
            )}
          </div>
          {items.length === 0 && <div className="empty">No notifications yet.</div>}
          {items.map((n) => (
            <div key={n.id} className={`notif ${n.is_read ? "" : "unread"}`}>
              <div className="notif-text">{n.message}</div>
              <div className="notif-time">
                {formatTime(n.created_at)} · {humanize(n.type)}
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
