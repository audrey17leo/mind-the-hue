"""Mind the Hue hand tracker.

Reads your webcam, finds up to two hands with MediaPipe and sends their 21 points
to Godot over UDP about 30 times a second. Godot does all the game logic.

Run:  python hand_tracker.py            (webcam 0, preview window on)
      python hand_tracker.py --camera 1 (another webcam)
      python hand_tracker.py --fake     (no webcam: sends a pretend hand so you can test Godot)
Quit: press q in the preview window, or Ctrl+C.
"""
import argparse
import json
import math
import os
import socket
import time
import urllib.request

MODEL_URL = ("https://storage.googleapis.com/mediapipe-models/hand_landmarker/"
             "hand_landmarker/float16/1/hand_landmarker.task")
MODEL_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "hand_landmarker.task")

# MediaPipe's hand skeleton, for the preview drawing
CONNECTIONS = [(0, 1), (1, 2), (2, 3), (3, 4), (0, 5), (5, 6), (6, 7), (7, 8), (5, 9), (9, 10), (10, 11),
               (11, 12), (9, 13), (13, 14), (14, 15), (15, 16), (13, 17), (0, 17), (17, 18), (18, 19), (19, 20)]


def get_model():
    if not os.path.exists(MODEL_PATH):
        print("Downloading the MediaPipe hand model (about 7 MB), only needed once...")
        try:  # Macs with python.org Python trust no certificates until set up, so use certifi's bundle when it is there
            import certifi, ssl
            ctx = ssl.create_default_context(cafile=certifi.where())
        except ImportError:
            ctx = None
        with urllib.request.urlopen(MODEL_URL, context=ctx) as r, open(MODEL_PATH + ".part", "wb") as f:
            f.write(r.read())
        os.replace(MODEL_PATH + ".part", MODEL_PATH)
    return MODEL_PATH


def send(sock, addr, t_ms, aspect, hands):
    msg = {"t": t_ms, "aspect": round(aspect, 4), "hands": hands}
    sock.sendto(json.dumps(msg, separators=(",", ":")).encode("utf-8"), addr)


def fake_hand(side, cx, cy, pinch, aspect):
    """A flat pretend hand: wrist below, fingers up. pinch 0..1 closes thumb and index."""
    pts = []
    s = 0.12  # palm size in frame units
    for i in range(21):
        finger, joint = (i - 1) // 4, (i - 1) % 4
        if i == 0:
            x, y = 0.0, 0.5
        else:
            x = (finger - 2) * 0.25 - (0.45 if finger == 0 else 0.0)  # thumb sticks out to the side
            y = -0.1 - joint * 0.3
        pts.append([x, y])
    # bring the thumb tip (4) towards the index tip (8)
    tx, ty = pts[4]; ix, iy = pts[8]
    gap = 1.0 - pinch
    pts[4] = [ix + (tx - ix) * gap, iy + (ty - iy) * gap]
    out = []
    for x, y in pts:
        out += [round(cx + x * s / aspect, 4), round(cy + y * s, 4), 0.0]
    return {"side": side, "score": 1.0, "lm": out}


def run_fake(sock, addr):
    print(f"Sending a pretend hand to {addr[0]}:{addr[1]}. Ctrl+C to stop.")
    t0 = time.monotonic()
    aspect = 4 / 3
    while True:
        t = time.monotonic() - t0
        # right hand paints a slow figure of eight, pinching for 3 s out of every 4 s
        rx = 0.5 + 0.25 * math.sin(t * 0.9)
        ry = 0.5 + 0.15 * math.sin(t * 1.8)
        rpinch = 1.0 if (t % 4.0) < 3.0 else 0.0
        # left hand pinches and drags sideways every 6 s, to test rotation
        lphase = t % 6.0
        lpinch = 1.0 if 2.0 < lphase < 4.0 else 0.0
        lx = 0.2 + (0.08 * (lphase - 2.0) if lpinch else 0.0)
        hands = [fake_hand("Right", rx, ry, rpinch, aspect), fake_hand("Left", lx, 0.55, lpinch, aspect)]
        send(sock, addr, int(t * 1000), aspect, hands)
        time.sleep(1 / 30)


def run_camera(sock, addr, args):
    import cv2
    import mediapipe as mp
    from mediapipe.tasks import python as mp_tasks
    from mediapipe.tasks.python import vision

    options = vision.HandLandmarkerOptions(
        base_options=mp_tasks.BaseOptions(model_asset_path=get_model()),
        running_mode=vision.RunningMode.VIDEO,
        num_hands=args.hands,
        min_hand_detection_confidence=0.5,
        min_hand_presence_confidence=0.5,
        min_tracking_confidence=0.5,
    )
    landmarker = vision.HandLandmarker.create_from_options(options)
    cap = cv2.VideoCapture(args.camera)
    cap.set(cv2.CAP_PROP_FRAME_WIDTH, args.width)
    cap.set(cv2.CAP_PROP_FRAME_HEIGHT, args.height)
    if not cap.isOpened():
        raise SystemExit(f"Could not open webcam {args.camera}. Try --camera 1.")
    print(f"Tracking hands, sending to {addr[0]}:{addr[1]}. Press q in the preview to quit.")
    t0 = time.monotonic()
    last_ts = -1
    while True:
        ok, frame = cap.read()
        if not ok:
            continue
        # mirror it, so moving your hand right moves the brush right,
        # and MediaPipe's Left/Right then match your own hands
        frame = cv2.flip(frame, 1)
        h, w = frame.shape[:2]
        ts = max(int((time.monotonic() - t0) * 1000), last_ts + 1)
        last_ts = ts
        image = mp.Image(image_format=mp.ImageFormat.SRGB, data=cv2.cvtColor(frame, cv2.COLOR_BGR2RGB))
        result = landmarker.detect_for_video(image, ts)
        hands = []
        for lms, handed in zip(result.hand_landmarks, result.handedness):
            hands.append({
                "side": handed[0].category_name,
                "score": round(handed[0].score, 3),
                "lm": [round(v, 4) for p in lms for v in (p.x, p.y, p.z)],
            })
        send(sock, addr, ts, w / h, hands)
        if args.preview:
            for hd in hands:
                lm = hd["lm"]
                pts = [(int(lm[i * 3] * w), int(lm[i * 3 + 1] * h)) for i in range(21)]
                col = (90, 200, 255) if hd["side"] == "Right" else (255, 160, 90)
                for a, b in CONNECTIONS:
                    cv2.line(frame, pts[a], pts[b], col, 2)
                cv2.putText(frame, hd["side"], (pts[0][0] + 8, pts[0][1] + 20), cv2.FONT_HERSHEY_SIMPLEX, 0.6, col, 2)
            cv2.imshow("Mind the Hue hand tracker (q to quit)", frame)
            if cv2.waitKey(1) & 0xFF == ord("q"):
                break
    cap.release()
    if args.preview:
        cv2.destroyAllWindows()


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--camera", type=int, default=0, help="webcam number (default 0)")
    ap.add_argument("--host", default="127.0.0.1", help="where Godot is listening")
    ap.add_argument("--port", type=int, default=4242, help="UDP port, must match Godot (default 4242)")
    ap.add_argument("--hands", type=int, default=2, help="how many hands to track (default 2)")
    ap.add_argument("--width", type=int, default=1280)
    ap.add_argument("--height", type=int, default=720)
    ap.add_argument("--no-preview", dest="preview", action="store_false", help="hide the camera window")
    ap.add_argument("--fake", action="store_true", help="send a pretend hand instead of using the webcam")
    args = ap.parse_args()
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    addr = (args.host, args.port)
    try:
        run_fake(sock, addr) if args.fake else run_camera(sock, addr, args)
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
