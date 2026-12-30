"""The story pictures and the endings, repainted: python3 tools/painted/stills.py SRC_DIR OUT_DIR [name...]
SRC_DIR holds the drawings as they were at commit f5bb4f7. Takes a drawing with black outlines, lifts the lines out, lays it down again in brush dabs that follow the shapes, and lights
every picture for the same city: cold night, warm windows. Needs numpy and opencv."""
import sys, os, glob, cv2, numpy as np
# night: how far down the day goes. warm: how much the lamps push. Pictures drawn too dark come up instead.
MOOD = {
    "end_captured": (1.35, .15), "end_client": (1.12, .30), "end_continuity": (.55, .10), "end_coup": (2.35, .40), "end_emergency": (.52, .15),
    "end_fallen": (1.75, .45), "end_federation": (1.05, .45), "end_garrison": (.58, .15), "end_republic": (1.12, .55), "end_unowned": (.92, .50),
    "end_window": (1.65, .10), "still_broadcast": (1.05, .25), "still_coalition": (2.30, .45), "still_phones": (1.80, .40), "still_safehouse": (.95, .35),
    "still_strike": (1.20, .30), "still_teodor_dock": (1.45, .20), "still_yards_night": (1.45, .35),
    "backdrop_regime_painted": (1.55, .10), "backdrop_liberated_painted": (1.95, .60), "phone_raid": (1.05, .15),
}


def kuwahara(f, r, q=6.0, turns=8):
    """Brush dabs: every spot takes the calmest of eight wedges around it, so edges stay and texture turns to paint."""
    n = 2 * r + 1; y, x = np.mgrid[-r:r + 1, -r:r + 1].astype(np.float32)
    g = np.exp(-(x * x + y * y) / (2 * (r * .5) ** 2)); a = np.arctan2(y, x)
    num = np.zeros_like(f); den = np.zeros(f.shape[:2] + (1,), np.float32)
    for k in range(turns):
        d = np.abs((a - k * 2 * np.pi / turns + np.pi) % (2 * np.pi) - np.pi)
        w = g * np.clip(1.25 - d / (np.pi / turns) * .75, 0, 1); w[r, r] = g[r, r]; w /= w.sum()
        m = cv2.filter2D(f, -1, w, borderType=cv2.BORDER_REFLECT); s = cv2.filter2D(f * f, -1, w, borderType=cv2.BORDER_REFLECT) - m * m
        c = 1.0 / (1.0 + (np.sqrt(np.maximum(s, 0)).sum(2, keepdims=True) * 40) ** q)
        num += m * c; den += c
    return num / np.maximum(den, 1e-12)


def lines_out(f, sizes=(5, 9)):
    """Thin dark strokes go; dark shapes stay."""
    out = f
    for n in sizes:
        k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (n, n))
        up = cv2.morphologyEx(out, cv2.MORPH_CLOSE, k)
        L, U = out.mean(2), up.mean(2)
        m = np.clip((U - L - .03) / .10, 0, 1)[..., None]
        out = out * (1 - m) + cv2.GaussianBlur(up, (0, 0), n * .18) * m
    return out


def paint(src, dst):
    name = os.path.splitext(os.path.basename(src))[0]; gain, warm = MOOD[name]
    f = cv2.imread(src)[:, :, ::-1].astype(np.float32) / 255
    f = cv2.resize(f, (1280, 720), interpolation=cv2.INTER_CUBIC)
    f = np.clip(f, 0, 1) ** 2.2
    f = f * gain ** 2.2
    f = np.clip(f / (1 + .35 * f), 0, 1) ** (1 / 2.2)
    face = np.clip((f[..., 0] - f[..., 2] - .06) / .10, 0, 1) * np.clip((f[..., 0] - f[..., 1] - .02) / .05, 0, 1) * np.clip((.24 - (f[..., 0] - f[..., 1])) / .06, 0, 1) * (f[..., 0] > .22)
    face = cv2.morphologyEx(face.astype(np.float32), cv2.MORPH_OPEN, np.ones((5, 5)))
    face = np.clip(cv2.GaussianBlur(cv2.dilate(face, np.ones((13, 13))), (0, 0), 4), 0, 1)[..., None] * (name not in ("end_unowned", "end_republic", "end_federation", "end_window", "end_captured", "still_safehouse"))
    fine = kuwahara(f, 2)
    f = lines_out(f, (5, 9, 17) if name == "end_captured" else (5, 9))
    big = kuwahara(f, 9); mid = kuwahara(f, 5); small = kuwahara(f, 3)
    e = cv2.GaussianBlur(np.abs(cv2.Laplacian(mid.mean(2), cv2.CV_32F, ksize=3)), (0, 0), 4)[..., None]
    t = np.clip(e / .05, 0, 1); f = big * (1 - t) + (mid * .55 + small * .45) * t
    f = f * (1 - face) + fine * face       # a face keeps its eyes
    rng = np.random.default_rng(7)      # bristles, along the shapes
    L = cv2.GaussianBlur(f.mean(2), (0, 0), 3); gx, gy = cv2.Sobel(L, cv2.CV_32F, 1, 0), cv2.Sobel(L, cv2.CV_32F, 0, 1)
    jx, jy = (cv2.GaussianBlur(v, (0, 0), 14) for v in (gx * gx - gy * gy, 2 * gx * gy))
    wander = cv2.GaussianBlur(rng.standard_normal(L.shape).astype(np.float32), (0, 0), 26); wander *= .55 / wander.std()
    ang = wander + .5 * np.arctan2(jy, jx) + np.pi / 2; dx, dy = np.cos(ang), np.sin(ang)
    noise = cv2.GaussianBlur(rng.standard_normal(L.shape).astype(np.float32), (0, 0), 1.1); lic = np.zeros_like(L)
    yy, xx = np.mgrid[0:720, 0:1280].astype(np.float32)
    for k in range(-7, 8, 2): lic += cv2.remap(noise, xx + dx * k, yy + dy * k, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
    lic /= lic.std() + 1e-6
    f = f * (1 + (.020 + .026 * t) * lic[..., None])
    L = (f @ np.array([.30, .59, .11], np.float32))[..., None]
    hot = np.clip((f[..., :1] - f[..., 2:3] - .04) / .22, 0, 1)     # lamplight, brick, skin
    f = L + (f - L) * 1.08
    f = f * (np.array([.86, .98, 1.16], np.float32) * (1 - hot) + np.array([1.10 + .12 * warm, 1.0, .86 - .10 * warm], np.float32) * hot)
    f = f + (1 - L) ** 3 * np.array([.006, .014, .030], np.float32)
    v = 1 - .42 * np.clip(((xx / 1280 - .5) ** 2 * 1.5 + (yy / 720 - .5) ** 2 * 1.9) * 1.9 - .12, 0, 1)
    cv2.imwrite(dst, (np.clip(f * v[..., None], 0, 1)[:, :, ::-1] * 255 + .5).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 90] if dst.endswith("jpg") else [])


if __name__ == "__main__":
    src, out = sys.argv[1:3]
    for n in sys.argv[3:] or sorted(MOOD):
        ext = "jpg" if os.path.exists(f"{src}/{n}.jpg") else "png"
        paint(f"{src}/{n}.{ext}", f"{out}/{n}.{ext}")
