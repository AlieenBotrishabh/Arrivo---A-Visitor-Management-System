import { useState } from "react";
import { BadgeCheck, Check, IdCard, QrCode, ShieldCheck, UserRound } from "lucide-react";
import { api } from "../api.js";
import { formatDateTime, formatTime } from "../utils.js";
import CameraCapture from "./CameraCapture.jsx";
import { useToast } from "./Toast.jsx";
import { Field, Modal } from "./ui.jsx";

// Government IDs accepted at reception, with an example of each number.
const ID_TYPES = [
  { value: "AADHAAR", label: "Aadhaar", example: "1234 5678 9012" },
  { value: "PAN", label: "PAN card", example: "ABCDE1234F" },
  { value: "PASSPORT", label: "Passport", example: "N1234567" },
  { value: "DRIVING_LICENCE", label: "Driving licence", example: "MH1220110012345" },
  { value: "VOTER_ID", label: "Voter ID", example: "ABC1234567" },
  { value: "OTHER", label: "Other government ID", example: "" },
];

// Check-in in two steps:
//   1. start(token) checks the QR pass (POST /reception/checkin/lookup).
//   2. A window asks for the government ID and a live photo, then checks the visitor in.
// Returns { start, dialog }: call start() from the scanner or a "Check in" button and render dialog.
export function useCheckIn(onDone) {
  const [pass, setPass] = useState(null);
  const toast = useToast();

  async function start(token) {
    try {
      const found = await api("/reception/checkin/lookup", { method: "POST", body: { qr_token: token } });
      setPass({ token, ...found });
      return true;
    } catch (e) {
      toast(e.message, "error");
      return null;
    }
  }

  const dialog = pass && <CheckInDialog pass={pass} onClose={() => setPass(null)} onDone={onDone} />;
  return { start, dialog };
}

function CheckInDialog({ pass, onClose, onDone }) {
  const { visit, last_verification: last } = pass;
  const toast = useToast();
  const [idType, setIdType] = useState(last?.id_type ?? "AADHAAR");
  const [idNumber, setIdNumber] = useState("");
  const [photo, setPhoto] = useState("");
  const [idPhoto, setIdPhoto] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const example = ID_TYPES.find((t) => t.value === idType).example;

  async function handleSubmit(e) {
    e.preventDefault();
    if (!photo) return setError("Please take the visitor's photo.");
    setBusy(true);
    setError("");
    try {
      const result = await api("/reception/checkin", {
        method: "POST",
        body: { qr_token: pass.token, id_type: idType, id_number: idNumber, visitor_photo: photo, id_photo: idPhoto },
      });
      toast(result.message);
      onClose();
      onDone?.();
    } catch (err) {
      setError(err.message);
      setBusy(false);
    }
  }

  return (
    <Modal title="Verify and check in" subtitle="Three checks: QR pass, government ID and a live photo." onClose={onClose} wide>
      <form onSubmit={handleSubmit}>
        <div className="modal-body">
          <ol className="steps">
            <li className="done"><span><Check size={13} /></span><QrCode size={15} /> QR pass</li>
            <li className={idNumber ? "done" : ""}><span>{idNumber ? <Check size={13} /> : 2}</span><IdCard size={15} /> Government ID</li>
            <li className={photo ? "done" : ""}><span>{photo ? <Check size={13} /> : 3}</span><UserRound size={15} /> Live photo</li>
          </ol>

          <div className="visitor-summary">
            <div>
              <div className="cell-title" style={{ fontSize: 16 }}>{visit.visitor.full_name}</div>
              <div className="cell-sub">
                {[visit.visitor.company, visit.visitor.phone].filter(Boolean).join(" · ")}
              </div>
            </div>
            <dl className="details small">
              <dt>Host</dt><dd>{visit.host.full_name}</dd>
              <dt>Purpose</dt><dd>{visit.purpose}</dd>
              <dt>Expected</dt><dd>{formatTime(visit.expected_arrival)}{visit.meeting_room && ` · ${visit.meeting_room}`}</dd>
            </dl>
          </div>

          {last && (
            <div className="last-visit">
              <img src={last.photo_url} alt="Photo from the last visit" />
              <div className="small">
                <div className="bold"><ShieldCheck size={14} style={{ verticalAlign: -2 }} /> Seen before</div>
                Last visit {formatDateTime(last.verified_at)}: {last.id_label} {last.id_number}.
                <div className="muted">Compare the face and ID with last time.</div>
              </div>
            </div>
          )}

          {error && <div className="alert alert-error">{error}</div>}

          <div className="verify-grid">
            <div className="form">
              <div className="section-label"><IdCard size={16} /> Government ID</div>
              <Field label="ID type">
                <select value={idType} onChange={(e) => setIdType(e.target.value)}>
                  {ID_TYPES.map((t) => <option key={t.value} value={t.value}>{t.label}</option>)}
                </select>
              </Field>
              <Field label="ID number">
                <input
                  value={idNumber}
                  onChange={(e) => setIdNumber(e.target.value)}
                  placeholder={example ? `e.g. ${example}` : "Number on the ID"}
                  autoComplete="off"
                  required
                  autoFocus
                />
              </Field>
              <p className="small muted" style={{ margin: 0 }}>
                Check the photo on the ID against the visitor. Only the last 4 characters are saved.
              </p>
              <CameraCapture label="Photo of the ID" hint="optional" facing="environment" value={idPhoto} onChange={setIdPhoto} />
            </div>

            <CameraCapture label="Visitor's photo" hint="required" facing="user" value={photo} onChange={setPhoto} />
          </div>
        </div>

        <div className="modal-footer">
          <button type="button" className="btn btn-outline" onClick={onClose}>Cancel</button>
          <button className="btn btn-primary" disabled={busy}>
            <BadgeCheck size={16} /> {busy ? "Checking in…" : "Verify and check in"}
          </button>
        </div>
      </form>
    </Modal>
  );
}
