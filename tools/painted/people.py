"""Everybody else's own body: python3 tools/painted/people.py WORKDIR [who...]
The thirteen recruits stand in one of the four light bodies (cast.py). This paints each of them their own skin, hair and
clothes onto that body's picture, by asking the mesh what every texel sits on. Writes assets/painted/cast/WHO_high.png and
WHO_low.png. WORKDIR/BODY_{high,low}.json: the meshes as numbers (people.gd -- dump WORKDIR). Needs numpy, opencv, no Blender."""
import sys, json, os, numpy as np, cv2
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CAST = ROOT + "/assets/painted/cast/"
DARK = (.13, .12, .13)
# body, skin, hair (or what's on the head), top, legs, boots, scarf and armband, stripes, beard, and hand-painted extras
PEOPLE = {
    "ilse":       dict(body="mara", skin=(.84, .67, .58), hair=(.62, .61, .59), top=(.17, .20, .27), legs=(.15, .16, .21), boots=DARK, accent=(.62, .13, .11)),
    "dov":        dict(body="teodor", skin=(.80, .58, .44), hair=(.15, .11, .09), top=(.36, .23, .14), legs=(.22, .21, .22), boots=(.20, .14, .10), accent=(.60, .15, .11), stripe=(.30, .19, .12), beard=(.13, .10, .08)),
    "renata":     dict(body="mara", skin=(.84, .65, .54), hair=(.09, .08, .10), top=(.17, .16, .19), legs=(.17, .15, .17), boots=(.16, .10, .09), accent=(.50, .12, .14), collar=(.70, .67, .60)),
    "sami":       dict(body="kesh", skin=(.76, .54, .39), hair=(.40, .11, .11), fringe=(.10, .08, .08), top=(.20, .25, .33), legs=(.24, .23, .23), boots=(.55, .53, .47), accent=(.62, .15, .12), strap=(.45, .30, .17)),
    "oren":       dict(body="teodor", skin=(.44, .28, .19), hair=(.42, .27, .185), top=(.17, .19, .23), legs=(.14, .16, .22), boots=DARK, accent=(.66, .14, .11), stripe=(.86, .84, .74), beard=(.09, .07, .07)),
    "lida":       dict(body="mara", skin=(.79, .62, .53), hair=(.13, .11, .12), top=(.12, .11, .13), legs=(.15, .13, .15), boots=(.10, .08, .08), accent=(.42, .08, .10), collar=(.48, .09, .11), streak=(.60, .58, .57)),
    "pell":       dict(body="kesh", skin=(.88, .70, .60), hair=(.52, .23, .09), fringe=(.52, .23, .09), top=(.31, .33, .20), legs=(.33, .25, .17), boots=(.24, .17, .12), accent=(.62, .15, .12)),
    "yusra":      dict(body="mara", skin=(.63, .43, .31), hair=(.10, .08, .08), top=(.20, .20, .22), legs=(.30, .28, .24), boots=(.17, .13, .11), accent=(.62, .14, .12), panel=(.55, .14, .12)),
    "brisa":      dict(body="mara", skin=(.38, .24, .165), hair=(.68, .40, .12), top=(.15, .24, .25), legs=(.26, .18, .22), boots=(.18, .13, .11), accent=(.84, .52, .16), apron=(.58, .53, .43), wrap=(.55, .13, .13)),
    "juno":       dict(body="mara", skin=(.80, .60, .47), hair=(.12, .10, .13), top=(.62, .44, .13), legs=(.19, .21, .30), boots=(.50, .49, .47), accent=(.16, .55, .58), streak=(.13, .56, .58)),
    "reyk":       dict(body="teodor", skin=(.90, .70, .59), hair=(.58, .53, .43), top=(.34, .33, .33), legs=(.13, .15, .22), boots=DARK, accent=(.20, .25, .38), stripe=(.31, .30, .30), beard=(.70, .55, .47)),
    "corvina":    dict(body="mara", skin=(.82, .66, .59), hair=(.72, .71, .69), top=(.23, .20, .25), legs=(.09, .09, .11), boots=(.09, .08, .08), accent=(.34, .27, .20), collar=(.80, .79, .75)),
    "pryce_hall": dict(body="duff", iron=.3, skin=(.84, .67, .59), hair=(.33, .25, .19), top=(.19, .20, .25), legs=(.17, .18, .22), boots=(.10, .08, .07), accent=(.45, .10, .13), beard=(.92, .74, .65), shirt=(.70, .71, .74)),
}


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def atlas(d, size):
    """Position, normal and body part of every texel."""
    v, n, uv = (np.array(d[k], np.float32) for k in ("v", "n", "uv"))
    b, w = (np.array(d[k]).reshape(len(v), -1) for k in ("b", "w"))
    names = d["names"]
    part = np.zeros((len(v), 5), np.float32)   # head, torso and arms, legs, feet, hands
    for i, s in enumerate(names):
        k = 0 if ("ead" in s) else 4 if "Hand" in s else 3 if ("Foot" in s or "Toe" in s) else 2 if ("Leg" in s) else 1
        part[:, k] += (w * (b == i)).sum(1)
    data = np.concatenate([v, n, part], 1)
    out = np.zeros((size, size, data.shape[1]), np.float32); got = np.zeros((size, size), bool)
    P = uv * size - .5
    for t in np.array(d["i"]).reshape(-1, 3):
        p = P[t]; lo = np.maximum(np.floor(p.min(0)).astype(int) - 1, 0); hi = np.minimum(np.ceil(p.max(0)).astype(int) + 2, size)
        x, y = np.meshgrid(np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1]))
        a, c, e = p; det = (c[0] - a[0]) * (e[1] - a[1]) - (e[0] - a[0]) * (c[1] - a[1])
        if abs(det) < 1e-9: continue
        u = ((x - a[0]) * (e[1] - a[1]) - (e[0] - a[0]) * (y - a[1])) / det
        q = ((c[0] - a[0]) * (y - a[1]) - (x - a[0]) * (c[1] - a[1])) / det
        m = (u > -.08) & (q > -.08) & (u + q < 1.08)
        out[y[m], x[m]] = (1 - u - q)[m][:, None] * data[t[0]] + u[m][:, None] * data[t[1]] + q[m][:, None] * data[t[2]]; got[y[m], x[m]] = True
    _, lab = cv2.distanceTransformWithLabels((~got).astype(np.uint8), cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL)
    ys, xs = np.nonzero(got); own = np.zeros(lab.max() + 1, int); own[lab[ys, xs]] = np.arange(len(ys))   # the seams' margin
    k = own[lab]
    return out[ys[k], xs[k]]


def paint(who, kind, work):
    c = PEOPLE[who]; body = c["body"]
    im = cv2.imread(f"{CAST}{body}_{kind}.png")[:, :, 2::-1].astype(np.float32) / 255
    A = atlas(json.load(open(f"{work}/{body}_{kind}.json")), im.shape[0])
    x, y, z = A[..., 0], A[..., 1], A[..., 2]
    head, torso, legs, feet, hands = (A[..., 6 + i] for i in range(5))
    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    L = im @ np.array([.30, .59, .11], np.float32); sat = im.max(2) - im.min(2)
    red = smooth(.10, .22, r - np.maximum(g, b)) * smooth(.14, .02, g - b) * smooth(.40, .28, g)
    skin = smooth(.42, .58, r) * smooth(.09, .17, r - b) * smooth(.30, .42, g) * (1 - red)
    if body == "duff":     # his hair and jacket are light too; and his ink stays his own
        blond = smooth(.62, .50, r / np.maximum(r + g + b, .01) * 1.55) * head
        skin = skin * (1 - blond * smooth(1.60, 1.66, y))
        skin = np.where(hands + smooth(.5, .7, A[..., 10]) > .5, 1, skin)
    white = smooth(.50, .62, L) * smooth(.16, .08, sat) * (1 - skin)
    band = cv2.morphologyEx((red * (head < .5) * (y > 1.05)).astype(np.float32), cv2.MORPH_CLOSE, np.ones((im.shape[0] // 30,) * 2))
    if who != "oren" and body == "mara": red = np.maximum(red, band * (np.abs(x) > .15))   # Mara's armband without her medic's cross
    denim = np.maximum(smooth(-.01, .02, b - g), smooth(.62, .55, y) if body == "mara" else smooth(.95, .91, y))   # trousers, not the coat or the bag hanging over them
    out = np.zeros_like(im)

    def lay(mask, col, soft=.8, lo=.45, hi=1.55):
        """The new colour, with the old picture's folds and strands in it."""
        nonlocal out
        m = np.clip(mask, 0, 1)
        if m.sum() < 8: return
        mid = max(float(np.median(L[m > .6])) if (m > .6).any() else .3, .03)
        shade = np.clip((L + .02) / (mid + .02), lo, hi) ** soft
        out = out * (1 - m[..., None]) + (np.array(col, np.float32) * shade[..., None]) * m[..., None]

    lay(np.ones_like(L), c["top"], .8, .70)
    lay(((legs > .5) & (y < .98)).astype(np.float32) * denim, c["legs"], c.get("iron", .8))
    lay((feet > .5).astype(np.float32) + (y < .10), c["boots"])
    lay(white * (head < .5) * (feet < .5), c.get("stripe", c["top"]), .4)
    onhead = (head > .5).astype(np.float32)
    lay(onhead * (1 - skin), c["hair"])
    if "fringe" in c:      # Kesh's beanie on top, hair under it
        lay(onhead * (1 - skin) * smooth(1.665, 1.650, y), c["fringe"])
    if "beard" in c and body == "teodor":
        lay(onhead * (1 - skin) * smooth(1.625, 1.605, y), c["beard"])
    if "streak" in c:
        lay(onhead * (1 - skin) * smooth(1.60, 1.64, y) * smooth(.045, .025, np.abs(x + .045)), c["streak"], .5)
    if "wrap" in c:        # a headwrap's folds
        lay(onhead * (1 - skin) * smooth(.3, .6, np.sin((y * 1.0 + z * .45) * 150)), c["wrap"], .5)
    if body == "duff":     # a deputy minister: no armband, no scarf, sleeves down
        lay(np.maximum(red, (torso > .5) * (np.abs(x) > .16)), c["top"], .25)
        lay(((y > 1.36) & (torso + head > .5) & (np.abs(x) < .09)).astype(np.float32) * np.maximum(red, (y < 1.50) & (z > 0)), c["shirt"], .2)
    else:
        lay(red, c["accent"])
        if body == "mara": lay(red * (np.abs(x) > .15) * (y > 1.05), c["accent"], .15)
    if "collar" in c:
        lay(((y > 1.40) & (y < 1.50) & (z > -.02) & (np.abs(x) < .062) & (head < .8)).astype(np.float32) * (1 - skin * .4), c["collar"], .4)
    if "shirt" in c:
        front = ((np.abs(x) < .055) & (y > 1.05) & (y < 1.47) & (z > .02)).astype(np.float32)
        lay(front * (head < .5), c["shirt"], .3)
        lay(((np.abs(x) < .016) & (y > 1.05) & (y < 1.46) & (z > .02)).astype(np.float32), c["accent"], .3)
    if "apron" in c:
        lay(((np.abs(x) < .135) & (y > .60) & (y < 1.33) & (A[..., 5] > .1) & (z > 0) & (hands < .3)).astype(np.float32), c["apron"], .8)
    if "panel" in c:       # a vest's shoulder panels
        lay(((y > 1.36) & (np.abs(x) > .09) & (head < .5) & (torso > .5)).astype(np.float32), c["panel"])
    if "strap" in c:
        lay(((np.abs(x * .9 + (y - 1.2)) < .028) & (torso > .5) & (y > .95) & (np.abs(x) < .2)).astype(np.float32), c["strap"], .4)
    hand = np.where(hands > .5, np.maximum(skin, smooth(.30, .45, r) * (r > b)), 0)
    lay(np.maximum(skin * (np.maximum(head, smooth(1.36, 1.40, y)) > .4), hand), c["skin"], .9, .30)
    if body == "duff": lay((hands > .5).astype(np.float32), c["skin"], .12)   # nobody else has Duff's hands
    if body == "duff":     # his beard
        lay(onhead * smooth(1.60, 1.585, y) * (z > .02) * (L < .60), c["beard"], .25)
    grey = out @ np.array([.30, .59, .11], np.float32)      # everybody lives in the same grey city
    out = np.clip(grey[..., None] + (out - grey[..., None]) * np.where(skin * onhead + hands > .5, .92, .74)[..., None], 0, 1)
    cv2.imwrite(f"{CAST}{who}_{kind}.png", (out[..., ::-1] * 255 + .5).astype(np.uint8))


if __name__ == "__main__":
    for who in sys.argv[2:] or PEOPLE:
        for kind in ("high", "low"): paint(who, kind, sys.argv[1])
        print("PEOPLE", who)
