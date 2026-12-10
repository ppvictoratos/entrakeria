"""A small rig for authoring exercise animations. Describe a few key poses; get a tiny JSON of joint positions.

Axes: x is the figure's left, y is up, z is the way a standing figure faces. Lengths are in meters.

A pose is a dict (see `pose()`): where the pelvis is, which way the spine points, and one spec per limb:
  ("d", upper_dir, lower_dir)       two bones given by direction
  ("ik", target, pole)              the hand or foot reaches `target`, the elbow or knee bends toward `pole`
  ("body", (l, u, f), pole)         arms only: the hand reaches a point measured from the neck along the
                                    body's left, up (spine) and front, with the elbow bending toward `pole`
Poses are blended by interpolating these specs and then solving each result, so every bone keeps its
length by construction, and anything given an `ik` target stays planted.
"""
import json
import math
import pathlib

THIGH = SHIN = 0.43
TORSO, NECK = 0.50, 0.17
UPPER_ARM, FOREARM = 0.28, 0.26
SHOULDER, HIP, FOOT = 0.19, 0.10, 0.18

JOINTS = ["head", "neck", "pelvis",
          "shoulderL", "shoulderR", "elbowL", "elbowR", "wristL", "wristR",
          "hipL", "hipR", "kneeL", "kneeR", "ankleL", "ankleR", "toeL", "toeR"]

BONES = [["pelvis", "neck"], ["neck", "head"],
         ["neck", "shoulderL"], ["neck", "shoulderR"],
         ["shoulderL", "elbowL"], ["elbowL", "wristL"],
         ["shoulderR", "elbowR"], ["elbowR", "wristR"],
         ["pelvis", "hipL"], ["pelvis", "hipR"],
         ["hipL", "kneeL"], ["kneeL", "ankleL"], ["ankleL", "toeL"],
         ["hipR", "kneeR"], ["kneeR", "ankleR"], ["ankleR", "toeR"]]

OUT_DIR = pathlib.Path(__file__).resolve().parents[2] / "Animations"


# ---- vectors ----------------------------------------------------------------------------------

def rad(d): return math.radians(d)
def add(a, b, s=1.0): return (a[0] + s * b[0], a[1] + s * b[1], a[2] + s * b[2])
def sub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def mul(a, s): return (a[0] * s, a[1] * s, a[2] * s)
def dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def length(a): return math.sqrt(dot(a, a))
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
def norm(a): n = length(a); return (a[0] / n, a[1] / n, a[2] / n)
def lerp(a, b, t): return add(a, sub(b, a), t)
def nlerp(a, b, t): return norm(lerp(norm(a), norm(b), t))


def down(fwd=0, left=0):
    """Straight down, swung `fwd` degrees forward (negative is back) and `left` degrees out to the figure's left."""
    f, l = rad(fwd), rad(left)
    return norm((math.sin(l), -math.cos(l) * math.cos(f), math.cos(l) * math.sin(f)))


def lean(fwd=0, left=0):
    """Straight up, leaning `fwd` degrees forward (negative is back) and `left` degrees to the left."""
    f, l = rad(fwd), rad(left)
    return norm((math.sin(l), math.cos(l) * math.cos(f), math.cos(l) * math.sin(f)))


# ---- limbs ------------------------------------------------------------------------------------

def two_bone(root, target, a, b, pole):
    """(middle, end) of a two-bone limb whose end reaches toward `target` and whose middle bends toward `pole`."""
    d = sub(target, root)
    dist = min(max(length(d), abs(a - b) + 1e-4), a + b - 1e-4)
    u = norm(d)
    along = (a * a - b * b + dist * dist) / (2 * dist)
    height = math.sqrt(max(a * a - along * along, 0))
    p = sub(pole, mul(u, dot(pole, u)))
    p = norm(p) if length(p) > 1e-6 else norm(cross(u, (1, 0, 0)))
    mid = add(add(root, u, along), p, height)
    reach = add(root, u, dist)
    return mid, add(mid, norm(sub(reach, mid)), b)


def solve_limb(root, spec, a, b, origin, frame):
    kind = spec[0]
    if kind == "d":
        mid = add(root, norm(spec[1]), a)
        return mid, add(mid, norm(spec[2]), b)
    left, up, front = frame
    if kind == "ik":
        return two_bone(root, spec[1], a, b, spec[2])
    if kind == "body":
        (l, u, f), pole = spec[1], spec[2]
        target = add(add(add(origin, left, l), up, u), front, f)
        world_pole = add(add(mul(left, pole[0]), up, pole[1]), front, pole[2])
        return two_bone(root, target, a, b, world_pole)
    raise ValueError(kind)


def solve(p):
    """All joint positions for one pose."""
    left = norm(p["left"])
    spine = norm(p["spine"])
    pelvis = p["pelvis"]
    neck = add(pelvis, spine, TORSO)
    head = add(neck, norm(p["head"]), NECK)
    front = norm(cross(left, spine))
    frame = (left, spine, front)

    j = {"pelvis": pelvis, "neck": neck, "head": head}
    for side, sign in (("L", 1), ("R", -1)):
        shoulder = add(neck, left, sign * SHOULDER)
        hip = add(pelvis, left, sign * HIP)
        elbow, wrist = solve_limb(shoulder, p["arm" + side], UPPER_ARM, FOREARM, neck, frame)
        knee, ankle = solve_limb(hip, p["leg" + side], THIGH, SHIN, neck, frame)
        shin_dir = norm(sub(ankle, knee))
        foot = p["foot" + side]
        foot_dir = norm(cross(shin_dir, left)) if foot == "perp" else norm(foot)
        j.update({"shoulder" + side: shoulder, "hip" + side: hip, "elbow" + side: elbow, "wrist" + side: wrist,
                  "knee" + side: knee, "ankle" + side: ankle, "toe" + side: add(ankle, foot_dir, FOOT)})
    return j


def pose(**overrides):
    """A relaxed standing pose, with anything you give replacing the default."""
    base = dict(pelvis=(0, 0.94, 0), left=(1, 0, 0), spine=lean(), head=lean(),
                armL=("d", down(), down()), armR=("d", down(), down()),
                legL=("d", down(), down()), legR=("d", down(), down()),
                footL=(0, 0, 1), footR=(0, 0, 1))
    base.update(overrides)
    return base


# ---- blending ---------------------------------------------------------------------------------

def blend_spec(a, b, t):
    if a[0] != b[0]:
        raise ValueError(f"limb kinds differ between key poses: {a[0]} vs {b[0]}")
    if a[0] == "d":
        return ("d", nlerp(a[1], b[1], t), nlerp(a[2], b[2], t))
    return (a[0], lerp(a[1], b[1], t) if a[0] == "ik" else tuple(lerp(a[1], b[1], t)), nlerp(a[2], b[2], t))


def blend(p, q, t):
    out = {"pelvis": lerp(p["pelvis"], q["pelvis"], t)}
    for k in ("left", "spine", "head", "footL", "footR"):
        if isinstance(p[k], str) or isinstance(q[k], str):
            if p[k] != q[k]:
                raise ValueError(f"{k} differs between key poses")
            out[k] = p[k]
        else:
            out[k] = nlerp(p[k], q[k], t)
    for k in ("armL", "armR", "legL", "legR"):
        out[k] = blend_spec(p[k], q[k], t)
    return out


def at(keys, t):
    """The pose `t` (0 to 1) of the way through the list of key poses."""
    if len(keys) == 1:
        return keys[0]
    x = min(max(t, 0), 1) * (len(keys) - 1)
    i = min(int(x), len(keys) - 2)
    return blend(keys[i], keys[i + 1], x - i)


# ---- output -----------------------------------------------------------------------------------

def build(id_, name, keys, cues, timing, *, props=(), plant=None, ground=True, floor=0.02,
          view=35, focus_y=0.86, extent=2.0, samples=24, head_radius=90):
    """Samples the key poses, keeps feet where they belong, and writes Animations/<id_>.json.

    plant:  a joint whose floor position stays where the first pose has it (the standing foot, say).
    ground: slide each pose up or down so its lowest joint rests on the floor.
    view:   the angle, in degrees, the figure is first shown from (0 front, 90 side).
    """
    solved = [solve(at(keys, i / (samples - 1))) for i in range(samples)]
    if plant:
        ax, az = solved[0][plant][0], solved[0][plant][2]
        solved = [{k: (v[0] + ax - s[plant][0], v[1], v[2] + az - s[plant][2]) for k, v in s.items()} for s in solved]
    if ground:
        solved = [{k: (v[0], v[1] + floor - min(w[1] for w in s.values()), v[2]) for k, v in s.items()} for s in solved]

    data = {
        "id": id_, "name": name, "joints": JOINTS, "bones": BONES,
        "head": "head", "headRadius": head_radius,
        "samples": [[round(c * 1000) for n in JOINTS for c in s[n]] for s in solved],
        "timing": timing, "props": list(props), "cues": cues,
        "view": view, "focusY": focus_y, "extent": extent,
    }
    path = OUT_DIR / f"{id_}.json"
    path.write_text(json.dumps(data, separators=(",", ":"), ensure_ascii=False) + "\n")
    return path
