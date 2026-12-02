import { useEffect, useRef, useState } from "react";
import { Html5Qrcode } from "html5-qrcode";
import { Camera, CameraOff, QrCode } from "lucide-react";
import { useToast } from "./Toast.jsx";

// Scan a visitor's QR pass with the camera, or type the code.
// onCheckIn(token) sends it to POST /api/reception/checkin and returns null on failure.
export default function QrScanner({ onCheckIn }) {
  const [code, setCode] = useState("");
  const [cameraOn, setCameraOn] = useState(false);
  const scannerRef = useRef(null);
  const busyRef = useRef(false);
  const toast = useToast();

  async function submit(token) {
    if (!token || busyRef.current) return;
    busyRef.current = true;
    const result = await onCheckIn(token.trim());
    if (result) setCode("");
    busyRef.current = false;
  }

  async function stopCamera() {
    const scanner = scannerRef.current;
    scannerRef.current = null;
    setCameraOn(false);
    if (scanner) await scanner.stop().catch(() => {});
  }

  async function startCamera() {
    const scanner = new Html5Qrcode("qr-reader");
    scannerRef.current = scanner;
    try {
      await scanner.start({ facingMode: "environment" }, { fps: 10, qrbox: 220 }, async (text) => {
        await stopCamera();
        submit(text);
      });
      setCameraOn(true);
    } catch {
      scannerRef.current = null;
      toast("Camera not available. Type the code instead.", "error");
    }
  }

  // Turn the camera off when leaving the page.
  useEffect(() => () => scannerRef.current?.stop().catch(() => {}), []);

  return (
    <div>
      <div id="qr-reader" className="reader" />
      <button className="btn btn-outline btn-block" onClick={cameraOn ? stopCamera : startCamera}>
        {cameraOn ? <CameraOff size={16} /> : <Camera size={16} />}
        {cameraOn ? "Stop camera" : "Scan with camera"}
      </button>

      <div className="divider">or type the code</div>

      <form
        className="input-group"
        onSubmit={(e) => {
          e.preventDefault();
          submit(code);
        }}
      >
        <input value={code} onChange={(e) => setCode(e.target.value)} placeholder="Code from the pass" required />
        <button className="btn btn-primary">
          <QrCode size={16} /> Check in
        </button>
      </form>
    </div>
  );
}
