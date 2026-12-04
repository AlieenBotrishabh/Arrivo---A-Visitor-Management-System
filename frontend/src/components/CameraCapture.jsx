import { useEffect, useRef, useState } from "react";
import { Camera, ImageUp, RotateCcw } from "lucide-react";

// Shrink a photo to at most 720 px and turn it into a JPEG data URL (about 60–120 KB).
function toJpeg(source, width, height, max = 720) {
  const scale = Math.min(1, max / Math.max(width, height));
  const canvas = document.createElement("canvas");
  canvas.width = Math.round(width * scale);
  canvas.height = Math.round(height * scale);
  canvas.getContext("2d").drawImage(source, 0, 0, canvas.width, canvas.height);
  return canvas.toDataURL("image/jpeg", 0.82);
}

// Take a photo with the camera (or choose a picture if there's no camera).
// value is the photo as a data URL; onChange gets the new one.
export default function CameraCapture({ label, hint, facing = "user", value, onChange }) {
  const videoRef = useRef(null);
  const streamRef = useRef(null);
  const fileRef = useRef(null);
  const [live, setLive] = useState(false);
  const [error, setError] = useState("");

  function stop() {
    streamRef.current?.getTracks().forEach((track) => track.stop());
    streamRef.current = null;
    setLive(false);
  }

  async function start() {
    setError("");
    if (!navigator.mediaDevices?.getUserMedia) {
      fileRef.current.click(); // e.g. a page opened over plain http on a phone
      return;
    }
    try {
      streamRef.current = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: facing, width: { ideal: 1280 } },
        audio: false,
      });
      setLive(true);
    } catch {
      setError("Camera not available. Choose a photo instead.");
    }
  }

  // Show the camera once the <video> is on the page; turn it off when leaving.
  useEffect(() => {
    if (live && videoRef.current) {
      videoRef.current.srcObject = streamRef.current;
      videoRef.current.play().catch(() => {});
    }
  }, [live]);
  useEffect(() => () => streamRef.current?.getTracks().forEach((track) => track.stop()), []);

  function takePhoto() {
    const video = videoRef.current;
    if (!video?.videoWidth) return;
    onChange(toJpeg(video, video.videoWidth, video.videoHeight));
    stop();
  }

  function choosePhoto(e) {
    const file = e.target.files?.[0];
    e.target.value = "";
    if (!file) return;
    const image = new Image();
    image.onload = () => {
      onChange(toJpeg(image, image.naturalWidth, image.naturalHeight));
      URL.revokeObjectURL(image.src);
    };
    image.onerror = () => setError("That file isn't a picture.");
    image.src = URL.createObjectURL(file);
  }

  return (
    <div className="camera">
      <div className="camera-label">
        <span>{label}</span>
        {hint && <span className="muted small">{hint}</span>}
      </div>

      <div className={`camera-frame ${facing === "user" ? "selfie" : ""}`}>
        {live ? (
          <video ref={videoRef} playsInline muted />
        ) : value ? (
          <img src={value} alt={label} />
        ) : (
          <div className="camera-empty">
            <Camera size={28} />
            <span>No photo yet</span>
          </div>
        )}
      </div>

      {error && <div className="small" style={{ color: "var(--danger)" }}>{error}</div>}

      <div className="row">
        {live ? (
          <>
            <button type="button" className="btn btn-primary btn-sm" onClick={takePhoto}>
              <Camera size={15} /> Take photo
            </button>
            <button type="button" className="btn btn-outline btn-sm" onClick={stop}>Cancel</button>
          </>
        ) : (
          <>
            <button type="button" className="btn btn-outline btn-sm" onClick={start}>
              {value ? <RotateCcw size={15} /> : <Camera size={15} />} {value ? "Retake" : "Open camera"}
            </button>
            <button type="button" className="btn-link small" onClick={() => fileRef.current.click()}>
              <ImageUp size={14} style={{ verticalAlign: -2 }} /> Choose a photo
            </button>
            {value && (
              <button type="button" className="btn-link small" style={{ color: "var(--muted)" }} onClick={() => onChange("")}>
                Remove
              </button>
            )}
          </>
        )}
      </div>
      <input ref={fileRef} type="file" accept="image/*" capture={facing} hidden onChange={choosePhoto} />
    </div>
  );
}
