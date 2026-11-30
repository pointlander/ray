# A sphere scene and trees, ray traced through a binary tree of spheres and served as a live page.
# The trunk and branches are conical frustums with bark. Each leaf sits on its
# own stem. The stem begins at the end of its branch and runs out along it.
# The leaves are flat, textured, and translucent. An 8 by 8 fluid blows across one tree, and each
# branch is a bending beam. Six copies of that posed tree stand around the
# spheres, each rotated. Every frame rebuilds the sphere tree from that pose.
# Every pixel, shadow, and reflection walks it.
#
#   ~/.bend/bin/bend main.bend [side]
#
# side is the width and height in pixels, a power of two from 1 to 4096.
# The default is 128. Then open http://127.0.0.1:8080/
# The camera is a player standing on the ground. The mouse looks around.
# Left and right arrows turn. Up and down arrows walk forward and back.
# A click or a held button walks the way you look. Space jumps, and gravity pulls down.
# The player is a capsule and slides off the spheres and the trees.
# The page synthesizes a quiet piano loop and plays it under the scene.
# Each frame is traced in this process and sent to the page. The trees blow between frames.

import Base

# depth is log2(side). The picture is a square of that side.
type Size is Data:
  Size{depth: Nat, side: U32, f: F32}

type Choice is Data:
  Use{size: Size}
  Reject{}

type Pow is Data:
  PowGo{n: U32, acc: Nat}
  PowStop{out: Maybe<&2, Nat>}

def pow_odd(+n: U32, acc: Nat, odd: Bool) -> Pow:
  match odd:
    case True{}:
      PowStop{None{}}
    case False{}:
      PowGo{U32.shrn(n, 1n), 1n+acc}

def pow_go(+n: U32, acc: Nat, one: Bool) -> Pow:
  match one:
    case True{}:
      PowStop{Some{acc}}
    case False{}:
      pow_odd(n, acc, U32.is_eq(U32.and(n, 1), 1))

def pow_depth(fuel: Nat, step: Pow) -> Maybe<&2, Nat>:
  match fuel step:
    case 0n PowStop{out}:
      out
    case 0n PowGo{n, acc}:
      None{}
    case 1n+left PowStop{out}:
      out
    case 1n+left PowGo{+n, acc}:
      pow_depth(left, pow_go(n, acc, U32.is_eq(n, 1)))

def default_size() -> Size:
  Size{7n, 128, {128.0 : F32}}

def choice_of(+n: U32, got: Maybe<&2, Nat>) -> Choice:
  match got:
    case None{}:
      Reject{}
    case Some{depth}:
      Use{Size{depth, n, U32.to_f32(n)}}

# 4096 is 2^12. Anything larger is rejected before the log walk.
def choice_cap(n: U32, got: Maybe<&2, Nat>, big: Bool) -> Choice:
  match big:
    case True{}:
      Reject{}
    case False{}:
      choice_of(n, got)

def choice_read(got: Maybe<&2, U32>) -> Choice:
  match got:
    case None{}:
      Reject{}
    case Some{+n}:
      choice_cap(n, pow_depth(32n, PowGo{n, 0n}), U32.is_lt(4096, n))

def size_tail(tail: List<String>) -> Choice:
  match tail:
    case Nil{}:
      Use{default_size()}
    case a <> _:
      choice_read(U32.read(a))

# argv is the program, then an optional side.
def size_args(args: List<String>) -> Choice:
  match args:
    case Nil{}:
      Use{default_size()}
    case _ <> tail:
      size_tail(tail)

type Vec3 is Data:
  V3{x: F32, y: F32, z: F32}

# t is the ray distance. The normal faces the incoming ray. refl is 0..1.
# thru is 0 on an opaque surface. A leaf lets that fraction of the ray through.
type Hit is Data:
  Miss{}
  Hit{t: F32, px: F32, py: F32, pz: F32, nx: F32, ny: F32, nz: F32, cr: F32, cg: F32, cb: F32, refl: F32, thru: F32}

# Bark or a leaf writes its shaded normal and colour through one of these.
type Tint is Data:
  Tint{nx: F32, ny: F32, nz: F32, cr: F32, cg: F32, cb: F32}

# A conical frustum from a to b, closed by discs. ra is the radius at a, rb at b.
type Cyl is Data:
  Cyl{ax: F32, ay: F32, az: F32, bx: F32, by: F32, bz: F32, ra: F32, rb: F32, cr: F32, cg: F32, cb: F32, refl: F32}

# A two-sided triangle. The normal faces the incoming ray.
type Tri is Data:
  Tri{ax: F32, ay: F32, az: F32, bx: F32, by: F32, bz: F32, cx: F32, cy: F32, cz: F32, cr: F32, cg: F32, cb: F32, refl: F32}

# Perpendicular parts of a ray against a cylinder axis. dv and ov are the axis dots.
# A binary tree of spheres. A tip holds one shape inside its bounding sphere.
# A fork's sphere covers both children. kind 1 on an orb is the grassy floor.
type Shape is Data:
  Orb{cx: F32, cy: F32, cz: F32, rad: F32, cr: F32, cg: F32, cb: F32, refl: F32, kind: U32}
  Beam{cyl: Cyl}
  Blade{tri: Tri}

type Knot is Data:
  Tip{sx: F32, sy: F32, sz: F32, sr: F32, shape: Shape}
  Bin{sx: F32, sy: F32, sz: F32, sr: F32, a: Knot, b: Knot}

type Sphere is Data:
  Sphere{x: F32, y: F32, z: F32, r: F32}

type Perp is Data:
  Perp{dpx: F32, dpy: F32, dpz: F32, opx: F32, opy: F32, opz: F32, dv: F32, ov: F32}

# Pinhole camera. sc is tan(half the vertical field of view).
type Cam is Data:
  Cam{ex: F32, ey: F32, ez: F32, fx: F32, fy: F32, fz: F32, rx: F32, ry: F32, rz: F32, ux: F32, uy: F32, uz: F32, sc: F32}

# One row-major strip of the picture. Each row is R,G,B bytes, top to bottom.
type Rows is Data:
  RNil{}
  RCons{row: List<&2, U32>, rest: Rows}

def pick_f(c: Bool, a: F32, b: F32) -> F32:
  match c:
    case True{}:
      a
    case False{}:
      b

def max0(+a: F32) -> F32:
  pick_f((a > 0.0 : F32), a, 0.0)

def norm3(+x: F32, +y: F32, +z: F32) -> Vec3:
  +len = F32.sqrt((x * x + y * y + z * z : F32))
  V3{(x / len : F32), (y / len : F32), (z / len : F32)}

def mix3(a: Vec3, b: Vec3, +t: F32) -> Vec3:
  match a b:
    case V3{ar, ag, ab} V3{br, bg, bb}:
      +k = (1.0 - t : F32)
      V3{(ar * k + br * t : F32), (ag * k + bg * t : F32), (ab * k + bb * t : F32)}

# --- colour ---------------------------------------------------------------

def channel(+c: F32) -> U32:
  +g = F32.sqrt(F32.clamp(c, 0.0, 1.0))
  F32.to_u32(F32.min((g * 255.0 : F32), 255.0))

def pack(c: Vec3) -> U32:
  match c:
    case V3{r, g, b}:
      +ri = channel(r)
      +gi = channel(g)
      +bi = channel(b)
      U32.or(U32.or(U32.shln(ri, 16n), U32.shln(gi, 8n)), bi)

def bytes3(+c: U32) -> List<&2, U32>:
  +r = U32.shrn(U32.and(c, 16711680), 16n)
  +g = U32.shrn(U32.and(c, 65280), 8n)
  +b = U32.and(c, 255)
  r <> (g <> (b <> Nil{}))

# Horizon is warm, zenith is blue, and a tight disc sits on the sun.
def sky(+dx: F32, +dy: F32, +dz: F32) -> Vec3:
  +t = F32.clamp((dy * 0.55 + 0.50 : F32), 0.0, 1.0)
  +hr = (0.97 + (0.32 - 0.97) * t : F32)
  +hg = (0.80 + (0.52 - 0.80) * t : F32)
  +hb = (0.58 + (0.96 - 0.58) * t : F32)
  +sun = F32.pow(max0((dx * F32.neg(0.31701148) + dy * 0.81014045 + dz * F32.neg(0.49312897) : F32)), 220.0)
  V3{(hr + sun * 1.4 : F32), (hg + sun * 1.15 : F32), (hb + sun * 0.70 : F32)}

# Uneven green, then short blade tips that do not line up in rows. Kind 1 ignores the flat colour.
def grass(+px: F32, +pz: F32) -> Vec3:
  +n1 = F32.sin((px * 0.85 + pz * 1.15 : F32))
  +n2 = F32.sin((px * 2.35 - pz * 1.70 : F32))
  +n3 = F32.sin((px * 5.10 + pz * 4.40 : F32))
  +n4 = F32.sin((pz * 9.30 - px * 7.80 : F32))
  +mottle = (n1 * 0.46 + n2 * 0.28 + n3 * 0.16 + n4 * 0.10 : F32)
  +across = (px * 0.78 + pz * 0.63 : F32)
  +along = (pz * 0.78 - px * 0.63 : F32)
  +seg = max0(F32.sin((along * 8.0 + F32.sin((across * 2.4 : F32)) * 3.5 : F32)))
  +ridge = F32.abs(F32.sin((across * 27.0 + F32.sin((along * 3.1 : F32)) * 4.0 : F32)))
  +tip = (F32.pow(ridge, 8.0) * seg * seg : F32)
  +across2 = (px * 0.22 - pz * 0.97 : F32)
  +along2 = (px * 0.97 + pz * 0.22 : F32)
  +seg2 = max0(F32.sin((along2 * 6.4 + F32.sin((across2 * 1.9 : F32)) * 3.0 : F32)))
  +ridge2 = F32.abs(F32.sin((across2 * 21.0 + F32.sin((along2 * 4.4 : F32)) * 3.6 : F32)))
  +tip2 = (F32.pow(ridge2, 8.0) * seg2 * seg2 : F32)
  +blade = (tip * 0.62 + tip2 * 0.38 : F32)
  +thatch = max0((F32.sin((px * 4.7 + pz * 6.1 : F32)) * F32.sin((pz * 5.3 - px * 3.9 : F32)) - 0.92 : F32))
  +r = (0.12 + mottle * 0.07 + blade * 0.22 + thatch * 2.4 : F32)
  +g = (0.36 + mottle * 0.18 + blade * 0.30 + thatch * 0.8 : F32)
  +b = (0.08 + mottle * 0.04 + blade * 0.04 + thatch * 0.12 : F32)
  V3{F32.clamp(r, 0.0, 1.0), F32.clamp(g, 0.0, 1.0), F32.clamp(b, 0.0, 1.0)}

def color_of(chk: Bool, px: F32, pz: F32, cr: F32, cg: F32, cb: F32) -> Vec3:
  match chk:
    case False{}:
      V3{cr, cg, cb}
    case True{}:
      grass(px, pz)

def surface_color(kind: U32, +px: F32, +pz: F32, cr: F32, cg: F32, cb: F32) -> Vec3:
  color_of(U32.is_eq(kind, 1), px, pz, cr, cg, cb)

# --- rays and spheres -----------------------------------------------------

def near_t(+half_b: F32, +sq: F32) -> F32:
  +t0 = (F32.neg(half_b) - sq : F32)
  +t1 = (F32.neg(half_b) + sq : F32)
  pick_f((t0 > 0.001 : F32), t0, pick_f((t1 > 0.001 : F32), t1, F32.neg(1.0)))

# Nearest positive root of t^2 + 2*half_b*t + c = 0, or -1 on a miss.
def choose_t(+disc: F32, +half_b: F32, neg: Bool) -> F32:
  match neg:
    case True{}:
      F32.neg(1.0)
    case False{}:
      near_t(half_b, F32.sqrt(disc))

def keep_near(
  +t: F32, px: F32, py: F32, pz: F32, nx: F32, ny: F32, nz: F32,
  cr: F32, cg: F32, cb: F32, refl: F32, thru: F32, best: Hit
) -> Hit:
  match best:
    case Miss{}:
      Bool.pick(Hit, (t > 0.001 : F32), Hit{t, px, py, pz, nx, ny, nz, cr, cg, cb, refl, thru}, Miss{})
    case Hit{+bt, bpx, bpy, bpz, bnx, bny, bnz, bcr, bcg, bcb, brefl, bthru}:
      Bool.pick(Hit,
        (t > 0.001 : F32) && (t < bt : F32),
        Hit{t, px, py, pz, nx, ny, nz, cr, cg, cb, refl, thru},
        Hit{bt, bpx, bpy, bpz, bnx, bny, bnz, bcr, bcg, bcb, brefl, bthru})

def use_color(
  col: Vec3, t: F32, px: F32, py: F32, pz: F32, nx: F32, ny: F32, nz: F32, refl: F32, best: Hit
) -> Hit:
  match col:
    case V3{cr, cg, cb}:
      keep_near(t, px, py, pz, nx, ny, nz, cr, cg, cb, refl, 0.0, best)

# kind 0 is a flat colour. kind 1 is grass, and cr/cg/cb are ignored.
def hit_sph(
  +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32,
  +cx: F32, +cy: F32, +cz: F32, +rad: F32,
  cr: F32, cg: F32, cb: F32, refl: F32, kind: U32, best: Hit
) -> Hit:
  +ocx = (ox - cx : F32)
  +ocy = (oy - cy : F32)
  +ocz = (oz - cz : F32)
  +half_b = (ocx * dx + ocy * dy + ocz * dz : F32)
  +c = (ocx * ocx + ocy * ocy + ocz * ocz - rad * rad : F32)
  +disc = (half_b * half_b - c : F32)
  +t = choose_t(disc, half_b, (disc < 0.0 : F32))
  +px = (ox + dx * t : F32)
  +py = (oy + dy * t : F32)
  +pz = (oz + dz * t : F32)
  +inv = (1.0 / rad : F32)
  +nx = ((px - cx) * inv : F32)
  +ny = ((py - cy) * inv : F32)
  +nz = ((pz - cz) * inv : F32)
  use_color(surface_color(kind, px, pz, cr, cg, cb), t, px, py, pz, nx, ny, nz, refl, best)

def sph_blocks(
  +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32,
  +cx: F32, +cy: F32, +cz: F32, +rad: F32
) -> Bool:
  +ocx = (ox - cx : F32)
  +ocy = (oy - cy : F32)
  +ocz = (oz - cz : F32)
  +half_b = (ocx * dx + ocy * dy + ocz * dz : F32)
  +c = (ocx * ocx + ocy * ocy + ocz * ocz - rad * rad : F32)
  +disc = (half_b * half_b - c : F32)
  +t = choose_t(disc, half_b, (disc < 0.0 : F32))
  (t > 0.001 : F32)

# --- frustums and triangles -----------------------------------------------

def nearer(+a: F32, +b: F32) -> F32:
  pick_f((a < 0.0 : F32), b, pick_f((b < 0.0 : F32), a, pick_f((a < b : F32), a, b)))

def accept_axial(+t: F32, +along: F32, +h: F32) -> F32:
  pick_f(
    (t > 0.001 : F32) && (along > F32.neg(0.001) : F32) && (along < (h + 0.001) : F32),
    t, F32.neg(1.0))

def side_pair(+a: F32, +hb: F32, +sq: F32, +dv: F32, +ov: F32, +h: F32) -> F32:
  +inv = (1.0 / a : F32)
  +t0 = ((F32.neg(hb) - sq) * inv : F32)
  +t1 = ((F32.neg(hb) + sq) * inv : F32)
  nearer(
    accept_axial(t0, (ov + (t0 * dv) : F32), h),
    accept_axial(t1, (ov + (t1 * dv) : F32), h))

# bad skips the square root. The quadratic is A t^2 + 2 B t + C = 0.
def side_roots(+a: F32, +hb: F32, +disc: F32, +dv: F32, +ov: F32, +h: F32, bad: Bool) -> F32:
  match bad:
    case True{}:
      F32.neg(1.0)
    case False{}:
      side_pair(a, hb, F32.sqrt(disc), dv, ov, h)

def tiny(+d: F32) -> Bool:
  (d < 0.0001 : F32) && (d > F32.neg(0.0001) : F32)

# One root when the ray runs along the cone, so the t^2 term drops out.
def side_linear(+b: F32, +c: F32, +dv: F32, +ov: F32, +h: F32, flat: Bool) -> F32:
  match flat:
    case True{}:
      F32.neg(1.0)
    case False{}:
      +t = (F32.neg(c) / (b + b) : F32)
      accept_axial(t, (ov + (t * dv) : F32), h)

def side_choose(
  flat: Bool, +a: F32, +b: F32, +c: F32, +disc: F32, +dv: F32, +ov: F32, +h: F32
) -> F32:
  match flat:
    case True{}:
      side_linear(b, c, dv, ov, h, tiny(b))
    case False{}:
      side_roots(a, b, disc, dv, ov, h, (disc < 0.0 : F32))

def cyl_perp(
  +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32,
  +ax: F32, +ay: F32, +az: F32, +vx: F32, +vy: F32, +vz: F32
) -> Perp:
  +ocx = (ox - ax : F32)
  +ocy = (oy - ay : F32)
  +ocz = (oz - az : F32)
  +dv = (dx * vx + dy * vy + dz * vz : F32)
  +ov = (ocx * vx + ocy * vy + ocz * vz : F32)
  Perp{
    (dx - (vx * dv) : F32), (dy - (vy * dv) : F32), (dz - (vz * dv) : F32),
    (ocx - (vx * ov) : F32), (ocy - (vy * ov) : F32), (ocz - (vz * ov) : F32),
    dv, ov
  }

def len3(+x: F32, +y: F32, +z: F32) -> F32:
  F32.sqrt((x * x + y * y + z * z : F32))

# Outward normal. k is dr/ds along the axis, so the normal leans with the taper.
def cone_normal(
  +rx: F32, +ry: F32, +rz: F32, +k: F32, +vx: F32, +vy: F32, +vz: F32
) -> Vec3:
  +rlen = len3(rx, ry, rz)
  +scale = pick_f((rlen < 0.00001 : F32), 1.0, rlen)
  norm3(
    ((rx / scale) - (k * vx) : F32),
    ((ry / scale) - (k * vy) : F32),
    ((rz / scale) - (k * vz) : F32))

# A vertical trunk would zero a cross with world up, so that case uses world X.
def bark_up(steep: Bool) -> Vec3:
  match steep:
    case True{}:
      V3{1.0, 0.0, 0.0}
    case False{}:
      V3{0.0, 1.0, 0.0}

def frame_tan(+vx: F32, +vy: F32, +vz: F32, up: Vec3) -> Vec3:
  match up:
    case V3{+ux, +uy, +uz}:
      norm3(
        (vy * uz - vz * uy : F32),
        (vz * ux - vx * uz : F32),
        (vx * uy - vy * ux : F32))

def frame_bit(+vx: F32, +vy: F32, +vz: F32, tan: Vec3) -> Vec3:
  match tan:
    case V3{+tx, +ty, +tz}:
      V3{
        (vy * tz - vz * ty : F32),
        (vz * tx - vx * tz : F32),
        (vx * ty - vy * tx : F32)
      }

def bark_ang(+rx: F32, +ry: F32, +rz: F32, tan: Vec3, bit: Vec3) -> F32:
  match tan bit:
    case V3{tx, ty, tz} V3{bx, by, bz}:
      F32.atan2(
        (rx * bx + ry * by + rz * bz : F32),
        (rx * tx + ry * ty + rz * tz : F32))

def sign_f(+s: F32) -> F32:
  pick_f((s > 0.0 : F32), 1.0, F32.neg(1.0))

def bark_tone(+plate: F32, +grain: F32) -> F32:
  (0.42 + plate * 0.78 + grain : F32)

# Cracks stay dark and a little redder. Plates are the light ridges. lent are the pores.
def bark_color(+cr: F32, +cg: F32, +cb: F32, +tone: F32, +plate: F32, +lent: F32) -> Vec3:
  V3{
    (cr * tone + (1.0 - plate) * 0.08 + lent * 0.50 : F32),
    (cg * tone + lent * 0.40 : F32),
    (cb * tone * (0.70 + plate * 0.30) + lent * 0.22 : F32)
  }

def bark_n(n: Vec3, bit: Vec3, axis: Vec3, +slope: F32, +rip: F32) -> Vec3:
  match n bit axis:
    case V3{nx, ny, nz} V3{bx, by, bz} V3{vx, vy, vz}:
      norm3(
        (nx + bx * slope + vx * rip : F32),
        (ny + by * slope + vy * rip : F32),
        (nz + bz * slope + vz * rip : F32))

def tint_of(n: Vec3, c: Vec3) -> Tint:
  match n c:
    case V3{nx, ny, nz} V3{cr, cg, cb}:
      Tint{nx, ny, nz, cr, cg, cb}

# Six furrows around the limb, wandering along it. The groove is the dark half of the wave.
def bark_finish(
  +ang: F32, +along: F32,
  +cr: F32, +cg: F32, +cb: F32,
  n: Vec3, bit: Vec3, axis: Vec3
) -> Tint:
  +phase = (ang * 6.0 + F32.sin((along * 3.4 : F32)) * 1.3 : F32)
  +s = F32.sin(phase)
  +plate = F32.abs(s)
  +slope = (F32.cos(phase) * sign_f(s) * 0.42 : F32)
  +rip = (F32.cos((along * 52.0 + ang * 2.0 : F32)) * 0.08 : F32)
  +grain = (F32.cos((along * 40.0 : F32)) * 0.15 : F32)
  +lent = max0((F32.sin((ang * 14.0 : F32)) * F32.sin((along * 19.0 : F32)) - 0.62 : F32))
  tint_of(
    bark_n(n, bit, axis, slope, rip),
    bark_color(cr, cg, cb, bark_tone(plate, grain), plate, lent))

def bark_shade(
  +rx: F32, +ry: F32, +rz: F32, +along: F32,
  +vx: F32, +vy: F32, +vz: F32,
  +cr: F32, +cg: F32, +cb: F32,
  n: Vec3, +tan: Vec3
) -> Tint:
  +bit = frame_bit(vx, vy, vz, tan)
  bark_finish(
    bark_ang(rx, ry, rz, tan, bit), along, cr, cg, cb, n, bit, V3{vx, vy, vz})

def bark_tint(
  +rx: F32, +ry: F32, +rz: F32, +along: F32,
  +k: F32, +vx: F32, +vy: F32, +vz: F32,
  +cr: F32, +cg: F32, +cb: F32
) -> Tint:
  bark_shade(
    rx, ry, rz, along, vx, vy, vz, cr, cg, cb,
    cone_normal(rx, ry, rz, k, vx, vy, vz),
    frame_tan(vx, vy, vz, bark_up((F32.abs(vy) > 0.85 : F32))))

def bark_commit(
  +t: F32, +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32,
  tint: Tint, refl: F32, best: Hit
) -> Hit:
  match tint:
    case Tint{nx, ny, nz, cr, cg, cb}:
      keep_near(
        t, (ox + (dx * t) : F32), (oy + (dy * t) : F32), (oz + (dz * t) : F32),
        nx, ny, nz, cr, cg, cb, refl, 0.0, best)

def cone_commit(
  +t: F32, +dpx: F32, +dpy: F32, +dpz: F32, +opx: F32, +opy: F32, +opz: F32,
  +k: F32, +vx: F32, +vy: F32, +vz: F32, +dv: F32, +ov: F32,
  cr: F32, cg: F32, cb: F32, refl: F32,
  +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32, best: Hit
) -> Hit:
  bark_commit(
    t, ox, oy, oz, dx, dy, dz,
    bark_tint(
      (opx + (t * dpx) : F32),
      (opy + (t * dpy) : F32),
      (opz + (t * dpz) : F32),
      (ov + (t * dv) : F32),
      k, vx, vy, vz, cr, cg, cb),
    refl, best)

# Radius along the axis is ra + k * s. k is (rb - ra) / length.
def hit_side_from(
  p: Perp, +h: F32, +ra: F32, +k: F32, +vx: F32, +vy: F32, +vz: F32,
  cr: F32, cg: F32, cb: F32, refl: F32,
  +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32, best: Hit
) -> Hit:
  match p:
    case Perp{+dpx, +dpy, +dpz, +opx, +opy, +opz, +dv, +ov}:
      +ap = (dpx * dpx + dpy * dpy + dpz * dpz : F32)
      +hb = (dpx * opx + dpy * opy + dpz * opz : F32)
      +cp = (opx * opx + opy * opy + opz * opz : F32)
      +m = (ra + (k * ov) : F32)
      +n = (k * dv : F32)
      +a = (ap - (n * n) : F32)
      +b = (hb - (m * n) : F32)
      +c = (cp - (m * m) : F32)
      +disc = (b * b - (a * c) : F32)
      cone_commit(
        side_choose(tiny(a), a, b, c, disc, dv, ov, h),
        dpx, dpy, dpz, opx, opy, opz, k, vx, vy, vz, dv, ov,
        cr, cg, cb, refl, ox, oy, oz, dx, dy, dz, best)

def hit_side(
  +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32,
  +ax: F32, +ay: F32, +az: F32, +vx: F32, +vy: F32, +vz: F32,
  +h: F32, +ra: F32, +k: F32, cr: F32, cg: F32, cb: F32, refl: F32, best: Hit
) -> Hit:
  hit_side_from(
    cyl_perp(ox, oy, oz, dx, dy, dz, ax, ay, az, vx, vy, vz),
    h, ra, k, vx, vy, vz, cr, cg, cb, refl, ox, oy, oz, dx, dy, dz, best)

def div_or(+numer: F32, +denom: F32, skip: Bool) -> F32:
  match skip:
    case True{}:
      F32.neg(1.0)
    case False{}:
      (numer / denom : F32)

def cap_keep(+t: F32, +dd: F32, +r2: F32) -> F32:
  pick_f((t > 0.001 : F32) && (dd <= r2 : F32), t, F32.neg(1.0))

def cap_t(
  +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32,
  +cx: F32, +cy: F32, +cz: F32, +nx: F32, +ny: F32, +nz: F32, +rad: F32
) -> F32:
  +denom = (dx * nx + dy * ny + dz * nz : F32)
  +numer = ((cx - ox) * nx + (cy - oy) * ny + (cz - oz) * nz : F32)
  +t = div_or(numer, denom, tiny(denom))
  +px = (ox + (dx * t) : F32)
  +py = (oy + (dy * t) : F32)
  +pz = (oz + (dz * t) : F32)
  cap_keep(
    t,
    ((px - cx) * (px - cx) + (py - cy) * (py - cy) + (pz - cz) * (pz - cz) : F32),
    (rad * rad : F32))

def cap_commit(
  +t: F32, +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32,
  nx: F32, ny: F32, nz: F32, cr: F32, cg: F32, cb: F32, refl: F32, best: Hit
) -> Hit:
  keep_near(
    t, (ox + (dx * t) : F32), (oy + (dy * t) : F32), (oz + (dz * t) : F32),
    nx, ny, nz, cr, cg, cb, refl, 0.0, best)

def hit_cap(
  +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32,
  +cx: F32, +cy: F32, +cz: F32, +nx: F32, +ny: F32, +nz: F32, +rad: F32,
  cr: F32, cg: F32, cb: F32, refl: F32, best: Hit
) -> Hit:
  cap_commit(
    cap_t(ox, oy, oz, dx, dy, dz, cx, cy, cz, nx, ny, nz, rad),
    ox, oy, oz, dx, dy, dz, nx, ny, nz, cr, cg, cb, refl, best)

def hit_cyl_axis(
  +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32,
  +ax: F32, +ay: F32, +az: F32, +bx: F32, +by: F32, +bz: F32,
  +ra: F32, +rb: F32, +k: F32, +h: F32, axis: Vec3,
  +cr: F32, +cg: F32, +cb: F32, +refl: F32, best: Hit
) -> Hit:
  match axis:
    case V3{+vx, +vy, +vz}:
      hit_cap(
        ox, oy, oz, dx, dy, dz, ax, ay, az, F32.neg(vx), F32.neg(vy), F32.neg(vz), ra,
        cr, cg, cb, refl,
        hit_cap(
          ox, oy, oz, dx, dy, dz, bx, by, bz, vx, vy, vz, rb, cr, cg, cb, refl,
          hit_side(
            ox, oy, oz, dx, dy, dz, ax, ay, az, vx, vy, vz, h, ra, k,
            cr, cg, cb, refl, best)))

def hit_cyl_len(
  +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32,
  +ax: F32, +ay: F32, +az: F32, +bx: F32, +by: F32, +bz: F32,
  +ra: F32, +rb: F32, cr: F32, cg: F32, cb: F32, refl: F32, +h: F32, best: Hit
) -> Hit:
  hit_cyl_axis(
    ox, oy, oz, dx, dy, dz, ax, ay, az, bx, by, bz, ra, rb,
    ((rb - ra) / h : F32), h,
    norm3((bx - ax : F32), (by - ay : F32), (bz - az : F32)),
    cr, cg, cb, refl, best)

def hit_cyl(
  +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32, cyl: Cyl, best: Hit
) -> Hit:
  match cyl:
    case Cyl{+ax, +ay, +az, +bx, +by, +bz, +ra, +rb, cr, cg, cb, refl}:
      hit_cyl_len(
        ox, oy, oz, dx, dy, dz, ax, ay, az, bx, by, bz, ra, rb, cr, cg, cb, refl,
        len3((bx - ax : F32), (by - ay : F32), (bz - az : F32)), best)

def cross3(+ax: F32, +ay: F32, +az: F32, +bx: F32, +by: F32, +bz: F32) -> Vec3:
  V3{
    (ay * bz - az * by : F32),
    (az * bx - ax * bz : F32),
    (ax * by - ay * bx : F32)
  }

def dot3(+ax: F32, +ay: F32, +az: F32, +bx: F32, +by: F32, +bz: F32) -> F32:
  (ax * bx + ay * by + az * bz : F32)

def tri_parallel(+det: F32) -> Bool:
  (det < 0.00001 : F32) && (det > F32.neg(0.00001) : F32)

def tri_ok(+t: F32, +u: F32, +v: F32) -> F32:
  pick_f(
    (t > 0.001 : F32) && (u >= 0.0 : F32) && (v >= 0.0 : F32) && ((u + v) <= 1.0 : F32),
    t, F32.neg(1.0))

def face_pick(back: Bool, +nx: F32, +ny: F32, +nz: F32) -> Vec3:
  match back:
    case True{}:
      V3{F32.neg(nx), F32.neg(ny), F32.neg(nz)}
    case False{}:
      V3{nx, ny, nz}

def face_vec(+nx: F32, +ny: F32, +nz: F32, +dx: F32, +dy: F32, +dz: F32) -> Vec3:
  face_pick((dot3(nx, ny, nz, dx, dy, dz) > 0.0 : F32), nx, ny, nz)

def unit_face(v: Vec3) -> Vec3:
  match v:
    case V3{x, y, z}:
      norm3(x, y, z)

# Half the light goes through a leaf. The blade still reads, and the sky behind it greens.
def leaf_thru() -> F32:
  0.5

# across is 0 on the midrib (u = v) and about 1 at either edge. A tiny span is the stem.
def span_across(+u: F32, +v: F32, skip: Bool) -> F32:
  match skip:
    case True{}:
      0.0
    case False{}:
      ((u - v) / (u + v) : F32)

def leaf_color(
  +u: F32, +v: F32, +px: F32, +py: F32, +pz: F32, +cr: F32, +cg: F32, +cb: F32
) -> Vec3:
  +span = (u + v : F32)
  +w = (1.0 - span : F32)
  +across = span_across(u, v, (span < 0.04 : F32))
  +rib = max0((0.22 - F32.abs(across) : F32))
  +mix = F32.clamp((rib * 5.0 : F32), 0.0, 1.0)
  +edge = F32.min(u, F32.min(v, max0(w)))
  +rim = max0((0.12 - edge : F32))
  +shade = (1.0 - F32.min((rim * 5.0 : F32), 0.72) : F32)
  +mottle = (F32.sin((px * 17.0 + py * 9.0 + pz * 13.0 : F32)) * 0.12 + w * 0.08 : F32)
  +gain = (shade * (1.0 + mottle) : F32)
  +kr = ((1.0 - mix) * cr + mix * 0.72 : F32)
  +kg = ((1.0 - mix) * cg + mix * 0.78 : F32)
  +kb = ((1.0 - mix) * cb + mix * 0.28 : F32)
  V3{(kr * gain : F32), (kg * gain : F32), (kb * gain : F32)}

def leaf_hit(
  col: Vec3, t: F32, px: F32, py: F32, pz: F32, nx: F32, ny: F32, nz: F32, refl: F32, best: Hit
) -> Hit:
  match col:
    case V3{cr, cg, cb}:
      keep_near(t, px, py, pz, nx, ny, nz, cr, cg, cb, refl, leaf_thru(), best)

def tri_shade_f(
  +t: F32, +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32,
  +u: F32, +v: F32, n: Vec3, +cr: F32, +cg: F32, +cb: F32, refl: F32, best: Hit
) -> Hit:
  match n:
    case V3{nx, ny, nz}:
      +px = (ox + (dx * t) : F32)
      +py = (oy + (dy * t) : F32)
      +pz = (oz + (dz * t) : F32)
      leaf_hit(leaf_color(u, v, px, py, pz, cr, cg, cb), t, px, py, pz, nx, ny, nz, refl, best)

def tri_shade(
  +t: F32, +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32,
  +u: F32, +v: F32, raw: Vec3, cr: F32, cg: F32, cb: F32, refl: F32, best: Hit
) -> Hit:
  match raw:
    case V3{+nx, +ny, +nz}:
      tri_shade_f(
        t, ox, oy, oz, dx, dy, dz, u, v,
        unit_face(face_vec(nx, ny, nz, dx, dy, dz)), cr, cg, cb, refl, best)

def tri_q(
  +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32,
  +e1x: F32, +e1y: F32, +e1z: F32, +e2x: F32, +e2y: F32, +e2z: F32,
  +u: F32, +inv: F32, qvec: Vec3, cr: F32, cg: F32, cb: F32, refl: F32, best: Hit
) -> Hit:
  match qvec:
    case V3{+qx, +qy, +qz}:
      +v = (dot3(dx, dy, dz, qx, qy, qz) * inv : F32)
      +t = (dot3(e2x, e2y, e2z, qx, qy, qz) * inv : F32)
      tri_shade(
        tri_ok(t, u, v), ox, oy, oz, dx, dy, dz, u, v,
        cross3(e1x, e1y, e1z, e2x, e2y, e2z), cr, cg, cb, refl, best)

def tri_solve(
  +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32,
  +ax: F32, +ay: F32, +az: F32,
  +e1x: F32, +e1y: F32, +e1z: F32, +e2x: F32, +e2y: F32, +e2z: F32,
  +px: F32, +py: F32, +pz: F32, +inv: F32,
  cr: F32, cg: F32, cb: F32, refl: F32, best: Hit
) -> Hit:
  +tvx = (ox - ax : F32)
  +tvy = (oy - ay : F32)
  +tvz = (oz - az : F32)
  +u = (dot3(tvx, tvy, tvz, px, py, pz) * inv : F32)
  tri_q(
    ox, oy, oz, dx, dy, dz, e1x, e1y, e1z, e2x, e2y, e2z, u, inv,
    cross3(tvx, tvy, tvz, e1x, e1y, e1z), cr, cg, cb, refl, best)

def hit_tri_det(
  +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32,
  +ax: F32, +ay: F32, +az: F32,
  +e1x: F32, +e1y: F32, +e1z: F32, +e2x: F32, +e2y: F32, +e2z: F32,
  +px: F32, +py: F32, +pz: F32, +det: F32, parallel: Bool,
  cr: F32, cg: F32, cb: F32, refl: F32, best: Hit
) -> Hit:
  match parallel:
    case True{}:
      best
    case False{}:
      tri_solve(
        ox, oy, oz, dx, dy, dz, ax, ay, az, e1x, e1y, e1z, e2x, e2y, e2z,
        px, py, pz, (1.0 / det : F32), cr, cg, cb, refl, best)

def hit_tri_p(
  +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32,
  +ax: F32, +ay: F32, +az: F32,
  +e1x: F32, +e1y: F32, +e1z: F32, +e2x: F32, +e2y: F32, +e2z: F32,
  pvec: Vec3, cr: F32, cg: F32, cb: F32, refl: F32, best: Hit
) -> Hit:
  match pvec:
    case V3{+px, +py, +pz}:
      +det = dot3(e1x, e1y, e1z, px, py, pz)
      hit_tri_det(
        ox, oy, oz, dx, dy, dz, ax, ay, az, e1x, e1y, e1z, e2x, e2y, e2z,
        px, py, pz, det, tri_parallel(det), cr, cg, cb, refl, best)

def hit_tri_e(
  +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32,
  +ax: F32, +ay: F32, +az: F32, e1: Vec3, e2: Vec3,
  cr: F32, cg: F32, cb: F32, refl: F32, best: Hit
) -> Hit:
  match e1 e2:
    case V3{+e1x, +e1y, +e1z} V3{+e2x, +e2y, +e2z}:
      hit_tri_p(
        ox, oy, oz, dx, dy, dz, ax, ay, az, e1x, e1y, e1z, e2x, e2y, e2z,
        cross3(dx, dy, dz, e2x, e2y, e2z), cr, cg, cb, refl, best)

def hit_tri(
  +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32, tri: Tri, best: Hit
) -> Hit:
  match tri:
    case Tri{+ax, +ay, +az, +bx, +by, +bz, +cx, +cy, +cz, cr, cg, cb, refl}:
      hit_tri_e(
        ox, oy, oz, dx, dy, dz, ax, ay, az,
        V3{(bx - ax : F32), (by - ay : F32), (bz - az : F32)},
        V3{(cx - ax : F32), (cy - ay : F32), (cz - az : F32)},
        cr, cg, cb, refl, best)

# --- binary tree of spheres ----------------------------------------------
# Each node is a sphere. A tip stores one shape, and that sphere is the shape's
# bound. A fork's sphere covers both children. Missing a sphere skips that side.

def wider(+a: F32, +b: F32) -> F32:
  pick_f((a > b : F32), a, b)

def contained(+dist: F32, +outer: F32, +inner: F32) -> Bool:
  ((dist + inner) <= outer : F32)

# Pad the merged radius a little so a rounding error cannot hide a child.
def merge_grow(
  flat: Bool,
  +ax: F32, +ay: F32, +az: F32, +ar: F32,
  +bx: F32, +by: F32, +bz: F32, +br: F32,
  +dist: F32
) -> Sphere:
  match flat:
    case True{}:
      Sphere{ax, ay, az, (wider(ar, br) + 0.01 : F32)}
    case False{}:
      +rad = (((dist + ar + br) / 2.0) + 0.01 : F32)
      +t = ((rad - ar) / dist : F32)
      Sphere{
        (ax + (bx - ax) * t : F32),
        (ay + (by - ay) * t : F32),
        (az + (bz - az) * t : F32),
        rad
      }

def merge_which(
  a_holds: Bool, b_holds: Bool,
  +ax: F32, +ay: F32, +az: F32, +ar: F32,
  +bx: F32, +by: F32, +bz: F32, +br: F32,
  +dist: F32
) -> Sphere:
  match a_holds b_holds:
    case True{} _:
      Sphere{ax, ay, az, (ar + 0.01 : F32)}
    case False{} True{}:
      Sphere{bx, by, bz, (br + 0.01 : F32)}
    case False{} False{}:
      merge_grow(tiny(dist), ax, ay, az, ar, bx, by, bz, br, dist)

def merge_sph(
  +ax: F32, +ay: F32, +az: F32, +ar: F32,
  +bx: F32, +by: F32, +bz: F32, +br: F32
) -> Sphere:
  +dist = len3((bx - ax : F32), (by - ay : F32), (bz - az : F32))
  merge_which(
    contained(dist, ar, br), contained(dist, br, ar),
    ax, ay, az, ar, bx, by, bz, br, dist)

def opened(node: Knot) -> Sphere & Knot:
  match node:
    case Tip{+sx, +sy, +sz, +sr, shape}:
      (Sphere{sx, sy, sz, sr}, Tip{sx, sy, sz, sr, shape})
    case Bin{+sx, +sy, +sz, +sr, a, b}:
      (Sphere{sx, sy, sz, sr}, Bin{sx, sy, sz, sr, a, b})

def place(s: Sphere, a: Knot, b: Knot) -> Knot:
  match s:
    case Sphere{x, y, z, r}:
      Bin{x, y, z, r, a, b}

def join_sph(sa: Sphere, sb: Sphere, a: Knot, b: Knot) -> Knot:
  match sa sb:
    case Sphere{ax, ay, az, ar} Sphere{bx, by, bz, br}:
      place(merge_sph(ax, ay, az, ar, bx, by, bz, br), a, b)

def join_b(sa: Sphere, a: Knot, gb: Sphere & Knot) -> Knot:
  match gb:
    case (sb, b):
      join_sph(sa, sb, a, b)

def join_ab(ga: Sphere & Knot, gb: Sphere & Knot) -> Knot:
  match ga:
    case (sa, a):
      join_b(sa, a, gb)

def join(a: Knot, b: Knot) -> Knot:
  join_ab(opened(a), opened(b))

def pair_acc(xs: List<&2, Knot>, acc: List<&2, Knot>) -> List<&2, Knot>:
  match xs:
    case Nil{}:
      List.reverse(&2, Knot, acc)
    case a <> Nil{}:
      List.reverse(&2, Knot, a <> acc)
    case a <> (b <> rest):
      pair_acc(rest, join(a, b) <> acc)

def spare_tip() -> Knot:
  Tip{0.0, F32.neg(100.0), 0.0, 0.0, Orb{0.0, F32.neg(100.0), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0}}

def first_knot(keep: Knot, xs: List<&2, Knot>) -> Knot:
  match xs:
    case Nil{}:
      keep
    case _ <> t:
      first_knot(keep, t)

def first_or_spare(xs: List<&2, Knot>) -> Knot:
  match xs:
    case Nil{}:
      spare_tip()
    case h <> t:
      first_knot(h, t)

# Fuel counts pairing rounds. A singleton list stays a singleton until fuel ends.
def fold_tree(fuel: Nat, xs: List<&2, Knot>) -> Knot:
  match fuel:
    case 0n:
      first_or_spare(xs)
    case 1n+p:
      fold_tree(p, pair_acc(xs, Nil{}))

def orb_tip(
  +cx: F32, +cy: F32, +cz: F32, +rad: F32,
  cr: F32, cg: F32, cb: F32, refl: F32, kind: U32
) -> Knot:
  Tip{cx, cy, cz, rad, Orb{cx, cy, cz, rad, cr, cg, cb, refl, kind}}

def beam_tip(cyl: Cyl) -> Knot:
  match cyl:
    case Cyl{+ax, +ay, +az, +bx, +by, +bz, +ra, +rb, cr, cg, cb, refl}:
      +mx = (((ax + bx : F32) * 0.5) : F32)
      +my = (((ay + by : F32) * 0.5) : F32)
      +mz = (((az + bz : F32) * 0.5) : F32)
      +half = (len3((bx - ax : F32), (by - ay : F32), (bz - az : F32)) * 0.5 : F32)
      +rad = ((half + wider(ra, rb) : F32) + 0.01 : F32)
      Tip{mx, my, mz, rad, Beam{Cyl{ax, ay, az, bx, by, bz, ra, rb, cr, cg, cb, refl}}}

def far3(+a: F32, +b: F32, +c: F32) -> F32:
  wider(a, wider(b, c))

def blade_tip(tri: Tri) -> Knot:
  match tri:
    case Tri{+ax, +ay, +az, +bx, +by, +bz, +cx, +cy, +cz, cr, cg, cb, refl}:
      +mx = ((((ax + bx : F32) + cx : F32) / 3.0) : F32)
      +my = ((((ay + by : F32) + cy : F32) / 3.0) : F32)
      +mz = ((((az + bz : F32) + cz : F32) / 3.0) : F32)
      +rad = (far3(
        len3((ax - mx : F32), (ay - my : F32), (az - mz : F32)),
        len3((bx - mx : F32), (by - my : F32), (bz - mz : F32)),
        len3((cx - mx : F32), (cy - my : F32), (cz - mz : F32))) + 0.01 : F32)
      Tip{mx, my, mz, rad, Blade{Tri{ax, ay, az, bx, by, bz, cx, cy, cz, cr, cg, cb, refl}}}

def beams_of(cs: List<&2, Cyl>) -> List<&2, Knot>:
  match cs:
    case Nil{}:
      Nil{}
    case c <> rest:
      beam_tip(c) <> beams_of(rest)

def blades_of(ts: List<&2, Tri>) -> List<&2, Knot>:
  match ts:
    case Nil{}:
      Nil{}
    case tri <> rest:
      blade_tip(tri) <> blades_of(rest)

def sphere_row() -> List<&2, Knot>:
  orb_tip(F32.neg(1.05), 0.50, 0.15, 0.50, 0.86, 0.16, 0.12, 0.05, 0)
    <> (orb_tip(0.15, 0.50, F32.neg(0.35), 0.50, 0.93, 0.93, 0.95, 0.90, 0)
    <> (orb_tip(1.25, 0.50, 0.25, 0.50, 0.16, 0.32, 0.86, 0.22, 0)
    <> (orb_tip(F32.neg(0.35), 0.22, 1.05, 0.22, 0.96, 0.66, 0.16, 0.38, 0)
    <> (orb_tip(0.85, 0.18, 1.20, 0.18, 0.22, 0.72, 0.32, 0.12, 0)
    <> Nil{}))))

# The floor is a sphere of radius 100 whose top is the plane y = 0.
def ground_tip() -> Knot:
  orb_tip(0.0, F32.neg(100.0), 0.0, 100.0, 0.0, 0.0, 0.0, 0.04, 1)

def hit_shape(
  shape: Shape, +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32, best: Hit
) -> Hit:
  match shape:
    case Orb{cx, cy, cz, rad, cr, cg, cb, refl, kind}:
      hit_sph(ox, oy, oz, dx, dy, dz, cx, cy, cz, rad, cr, cg, cb, refl, kind, best)
    case Beam{cyl}:
      hit_cyl(ox, oy, oz, dx, dy, dz, cyl, best)
    case Blade{tri}:
      hit_tri(ox, oy, oz, dx, dy, dz, tri, best)

def touches(+node: Knot, +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32) -> Bool:
  match node:
    case Tip{+sx, +sy, +sz, +sr, +shape}:
      sph_blocks(ox, oy, oz, dx, dy, dz, sx, sy, sz, sr)
    case Bin{+sx, +sy, +sz, +sr, +a, +b}:
      sph_blocks(ox, oy, oz, dx, dy, dz, sx, sy, sz, sr)

# go is the sphere test for this node. The node itself is the shrinking argument.
def walk(
  node: Knot, go: Bool, +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32, best: Hit
) -> Hit:
  match node go:
    case _ False{}:
      best
    case Tip{+sx, +sy, +sz, +sr, shape} True{}:
      hit_shape(shape, ox, oy, oz, dx, dy, dz, best)
    case Bin{+sx, +sy, +sz, +sr, +a, +b} True{}:
      walk(
        a, touches(a, ox, oy, oz, dx, dy, dz), ox, oy, oz, dx, dy, dz,
        walk(b, touches(b, ox, oy, oz, dx, dy, dz), ox, oy, oz, dx, dy, dz, best))

def closest(+tree: Knot, +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32) -> Hit:
  walk(tree, touches(tree, ox, oy, oz, dx, dy, dz), ox, oy, oz, dx, dy, dz, Miss{})

def branches() -> List<&2, Cyl>:
  Cyl{F32.neg(1.90), F32.neg(0.02), F32.neg(1.25), F32.neg(1.90), 0.46, F32.neg(1.25), 0.155, 0.112, 0.40, 0.24, 0.11, 0.04} <> (Cyl{F32.neg(1.90), 0.46, F32.neg(1.25), F32.neg(1.90), 0.92, F32.neg(1.25), 0.112, 0.070, 0.40, 0.24, 0.11, 0.04} <> (Cyl{F32.neg(1.90), 0.92, F32.neg(1.25), F32.neg(1.90), 1.36, F32.neg(1.25), 0.070, 0.038, 0.40, 0.24, 0.11, 0.04} <> (Cyl{F32.neg(1.87), 0.36, F32.neg(1.13), F32.neg(1.80), 0.68, F32.neg(0.76), 0.056, 0.030, 0.36, 0.22, 0.11, 0.03} <> (Cyl{F32.neg(1.80), 0.68, F32.neg(0.76), F32.neg(1.92), 0.84, F32.neg(0.53), 0.030, 0.028, 0.32, 0.19, 0.10, 0.03} <> (Cyl{F32.neg(1.80), 0.68, F32.neg(0.76), F32.neg(1.55), 0.92, F32.neg(0.57), 0.030, 0.028, 0.32, 0.19, 0.10, 0.03} <> (Cyl{F32.neg(1.80), 0.48, F32.neg(1.20), F32.neg(1.41), 0.86, F32.neg(0.99), 0.051, 0.030, 0.36, 0.22, 0.11, 0.03} <> (Cyl{F32.neg(1.41), 0.86, F32.neg(0.99), F32.neg(1.28), 1.02, F32.neg(0.76), 0.030, 0.028, 0.32, 0.19, 0.10, 0.03} <> (Cyl{F32.neg(1.41), 0.86, F32.neg(0.99), F32.neg(1.08), 1.10, F32.neg(1.03), 0.030, 0.028, 0.32, 0.19, 0.10, 0.03} <> (Cyl{F32.neg(1.81), 0.56, F32.neg(1.30), F32.neg(1.39), 0.90, F32.neg(1.52), 0.047, 0.030, 0.36, 0.22, 0.11, 0.03} <> (Cyl{F32.neg(1.39), 0.90, F32.neg(1.52), F32.neg(1.09), 1.06, F32.neg(1.49), 0.030, 0.028, 0.32, 0.19, 0.10, 0.03} <> (Cyl{F32.neg(1.39), 0.90, F32.neg(1.52), F32.neg(1.24), 1.14, F32.neg(1.78), 0.030, 0.028, 0.32, 0.19, 0.10, 0.03} <> (Cyl{F32.neg(1.88), 0.64, F32.neg(1.34), F32.neg(1.78), 1.06, F32.neg(1.80), 0.044, 0.030, 0.36, 0.22, 0.11, 0.03} <> (Cyl{F32.neg(1.78), 1.06, F32.neg(1.80), F32.neg(1.56), 1.22, F32.neg(1.97), 0.030, 0.028, 0.32, 0.19, 0.10, 0.03} <> (Cyl{F32.neg(1.78), 1.06, F32.neg(1.80), F32.neg(1.92), 1.30, F32.neg(2.06), 0.030, 0.028, 0.32, 0.19, 0.10, 0.03} <> (Cyl{F32.neg(1.95), 0.74, F32.neg(1.32), F32.neg(2.19), 1.10, F32.neg(1.68), 0.040, 0.030, 0.36, 0.22, 0.11, 0.03} <> (Cyl{F32.neg(2.19), 1.10, F32.neg(1.68), F32.neg(2.18), 1.26, F32.neg(1.94), 0.030, 0.028, 0.32, 0.19, 0.10, 0.03} <> (Cyl{F32.neg(2.19), 1.10, F32.neg(1.68), F32.neg(2.51), 1.34, F32.neg(1.78), 0.030, 0.028, 0.32, 0.19, 0.10, 0.03} <> (Cyl{F32.neg(1.98), 0.82, F32.neg(1.26), F32.neg(2.40), 1.22, F32.neg(1.32), 0.040, 0.030, 0.36, 0.22, 0.11, 0.03} <> (Cyl{F32.neg(2.40), 1.22, F32.neg(1.32), F32.neg(2.61), 1.38, F32.neg(1.50), 0.030, 0.028, 0.32, 0.19, 0.10, 0.03} <> (Cyl{F32.neg(2.40), 1.22, F32.neg(1.32), F32.neg(2.70), 1.46, F32.neg(1.19), 0.030, 0.028, 0.32, 0.19, 0.10, 0.03} <> (Cyl{F32.neg(1.95), 0.92, F32.neg(1.20), F32.neg(2.24), 1.36, F32.neg(0.94), 0.040, 0.030, 0.36, 0.22, 0.11, 0.03} <> (Cyl{F32.neg(2.24), 1.36, F32.neg(0.94), F32.neg(2.54), 1.52, F32.neg(0.91), 0.030, 0.028, 0.32, 0.19, 0.10, 0.03} <> (Cyl{F32.neg(2.24), 1.36, F32.neg(0.94), F32.neg(2.32), 1.60, F32.neg(0.66), 0.030, 0.028, 0.32, 0.19, 0.10, 0.03} <> (Cyl{F32.neg(1.87), 1.04, F32.neg(1.20), F32.neg(1.73), 1.50, F32.neg(0.93), 0.040, 0.030, 0.36, 0.22, 0.11, 0.03} <> (Cyl{F32.neg(1.73), 1.50, F32.neg(0.93), F32.neg(1.77), 1.66, F32.neg(0.68), 0.030, 0.028, 0.32, 0.19, 0.10, 0.03} <> (Cyl{F32.neg(1.73), 1.50, F32.neg(0.93), F32.neg(1.43), 1.74, F32.neg(0.80), 0.030, 0.028, 0.32, 0.19, 0.10, 0.03} <> (Nil{})))))))))))))))))))))))))))

def leaves() -> List<&2, Tri>:
  Tri{F32.neg(1.88), 0.69, F32.neg(0.60), F32.neg(1.94), 0.91, F32.neg(0.63), F32.neg(1.96), 1.04, F32.neg(0.43), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(1.88), 0.69, F32.neg(0.60), F32.neg(1.96), 1.04, F32.neg(0.43), F32.neg(1.90), 0.81, F32.neg(0.40), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(1.88), 0.69, F32.neg(0.60), F32.neg(2.04), 0.86, F32.neg(0.57), F32.neg(1.96), 1.04, F32.neg(0.43), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(1.88), 0.69, F32.neg(0.60), F32.neg(1.96), 1.04, F32.neg(0.43), F32.neg(1.80), 0.87, F32.neg(0.46), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(1.88), 0.69, F32.neg(0.60), F32.neg(2.02), 0.81, F32.neg(0.45), F32.neg(1.96), 1.04, F32.neg(0.43), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(1.88), 0.69, F32.neg(0.60), F32.neg(1.96), 1.04, F32.neg(0.43), F32.neg(1.82), 0.92, F32.neg(0.58), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(1.61), 0.77, F32.neg(0.62), F32.neg(1.50), 0.89, F32.neg(0.44), F32.neg(1.46), 1.12, F32.neg(0.50), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(1.61), 0.77, F32.neg(0.62), F32.neg(1.46), 1.12, F32.neg(0.50), F32.neg(1.57), 1.00, F32.neg(0.67), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(1.61), 0.77, F32.neg(0.62), F32.neg(1.42), 0.89, F32.neg(0.54), F32.neg(1.46), 1.12, F32.neg(0.50), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(1.61), 0.77, F32.neg(0.62), F32.neg(1.46), 1.12, F32.neg(0.50), F32.neg(1.65), 1.00, F32.neg(0.57), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(1.61), 0.77, F32.neg(0.62), F32.neg(1.45), 0.94, F32.neg(0.66), F32.neg(1.46), 1.12, F32.neg(0.50), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(1.61), 0.77, F32.neg(0.62), F32.neg(1.46), 1.12, F32.neg(0.50), F32.neg(1.62), 0.95, F32.neg(0.46), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(1.83), 0.45, F32.neg(0.93), F32.neg(1.80), 0.62, F32.neg(0.96), F32.neg(1.81), 0.72, F32.neg(0.81), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(1.83), 0.45, F32.neg(0.93), F32.neg(1.81), 0.72, F32.neg(0.81), F32.neg(1.84), 0.54, F32.neg(0.78), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(1.83), 0.45, F32.neg(0.93), F32.neg(1.92), 0.60, F32.neg(0.89), F32.neg(1.81), 0.72, F32.neg(0.81), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(1.83), 0.45, F32.neg(0.93), F32.neg(1.81), 0.72, F32.neg(0.81), F32.neg(1.72), 0.57, F32.neg(0.86), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(1.32), 0.87, F32.neg(0.83), F32.neg(1.40), 1.06, F32.neg(0.71), F32.neg(1.23), 1.22, F32.neg(0.67), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(1.32), 0.87, F32.neg(0.83), F32.neg(1.23), 1.22, F32.neg(0.67), F32.neg(1.15), 1.03, F32.neg(0.80), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(1.32), 0.87, F32.neg(0.83), F32.neg(1.30), 1.00, F32.neg(0.63), F32.neg(1.23), 1.22, F32.neg(0.67), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(1.32), 0.87, F32.neg(0.83), F32.neg(1.23), 1.22, F32.neg(0.67), F32.neg(1.24), 1.09, F32.neg(0.87), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(1.32), 0.87, F32.neg(0.83), F32.neg(1.18), 0.99, F32.neg(0.68), F32.neg(1.23), 1.22, F32.neg(0.67), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(1.32), 0.87, F32.neg(0.83), F32.neg(1.23), 1.22, F32.neg(0.67), F32.neg(1.36), 1.10, F32.neg(0.82), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(1.16), 0.95, F32.neg(1.02), F32.neg(0.96), 1.06, F32.neg(1.07), F32.neg(0.96), 1.30, F32.neg(1.04), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(1.16), 0.95, F32.neg(1.02), F32.neg(0.96), 1.30, F32.neg(1.04), F32.neg(1.17), 1.19, F32.neg(0.99), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(1.16), 0.95, F32.neg(1.02), F32.neg(1.04), 1.11, F32.neg(1.16), F32.neg(0.96), 1.30, F32.neg(1.04), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(1.16), 0.95, F32.neg(1.02), F32.neg(0.96), 1.30, F32.neg(1.04), F32.neg(1.08), 1.15, F32.neg(0.90), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(1.16), 0.95, F32.neg(1.02), F32.neg(1.15), 1.17, F32.neg(1.12), F32.neg(0.96), 1.30, F32.neg(1.04), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(1.16), 0.95, F32.neg(1.02), F32.neg(0.96), 1.30, F32.neg(1.04), F32.neg(0.98), 1.08, F32.neg(0.95), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(1.59), 0.61, F32.neg(1.09), F32.neg(1.47), 0.70, F32.neg(0.98), F32.neg(1.47), 0.88, F32.neg(1.02), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(1.59), 0.61, F32.neg(1.09), F32.neg(1.47), 0.88, F32.neg(1.02), F32.neg(1.59), 0.79, F32.neg(1.12), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(1.59), 0.61, F32.neg(1.09), F32.neg(1.46), 0.73, F32.neg(1.12), F32.neg(1.47), 0.88, F32.neg(1.02), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(1.59), 0.61, F32.neg(1.09), F32.neg(1.47), 0.88, F32.neg(1.02), F32.neg(1.60), 0.76, F32.neg(0.99), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(1.18), 0.91, F32.neg(1.50), F32.neg(1.02), 1.05, F32.neg(1.37), F32.neg(0.97), 1.26, F32.neg(1.48), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(1.18), 0.91, F32.neg(1.50), F32.neg(0.97), 1.26, F32.neg(1.48), F32.neg(1.13), 1.12, F32.neg(1.60), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(1.18), 0.91, F32.neg(1.50), F32.neg(0.96), 1.02, F32.neg(1.48), F32.neg(0.97), 1.26, F32.neg(1.48), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(1.18), 0.91, F32.neg(1.50), F32.neg(0.97), 1.26, F32.neg(1.48), F32.neg(1.19), 1.15, F32.neg(1.49), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(1.18), 0.91, F32.neg(1.50), F32.neg(1.01), 1.06, F32.neg(1.60), F32.neg(0.97), 1.26, F32.neg(1.48), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(1.18), 0.91, F32.neg(1.50), F32.neg(0.97), 1.26, F32.neg(1.48), F32.neg(1.14), 1.11, F32.neg(1.38), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(1.28), 0.99, F32.neg(1.71), F32.neg(1.30), 1.14, F32.neg(1.90), F32.neg(1.18), 1.35, F32.neg(1.87), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(1.28), 0.99, F32.neg(1.71), F32.neg(1.18), 1.35, F32.neg(1.87), F32.neg(1.16), 1.20, F32.neg(1.68), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(1.28), 0.99, F32.neg(1.71), F32.neg(1.36), 1.20, F32.neg(1.80), F32.neg(1.18), 1.35, F32.neg(1.87), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(1.28), 0.99, F32.neg(1.71), F32.neg(1.18), 1.35, F32.neg(1.87), F32.neg(1.10), 1.14, F32.neg(1.78), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(1.28), 0.99, F32.neg(1.71), F32.neg(1.29), 1.23, F32.neg(1.69), F32.neg(1.18), 1.35, F32.neg(1.87), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(1.28), 0.99, F32.neg(1.71), F32.neg(1.18), 1.35, F32.neg(1.87), F32.neg(1.17), 1.11, F32.neg(1.89), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(1.58), 0.67, F32.neg(1.42), F32.neg(1.50), 0.76, F32.neg(1.55), F32.neg(1.45), 0.93, F32.neg(1.49), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(1.58), 0.67, F32.neg(1.42), F32.neg(1.45), 0.93, F32.neg(1.49), F32.neg(1.53), 0.83, F32.neg(1.36), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(1.58), 0.67, F32.neg(1.42), F32.neg(1.60), 0.83, F32.neg(1.48), F32.neg(1.45), 0.93, F32.neg(1.49), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(1.58), 0.67, F32.neg(1.42), F32.neg(1.45), 0.93, F32.neg(1.49), F32.neg(1.43), 0.76, F32.neg(1.43), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(1.63), 1.07, F32.neg(1.92), F32.neg(1.45), 1.18, F32.neg(2.03), F32.neg(1.47), 1.42, F32.neg(2.04), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(1.63), 1.07, F32.neg(1.92), F32.neg(1.47), 1.42, F32.neg(2.04), F32.neg(1.65), 1.31, F32.neg(1.93), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(1.63), 1.07, F32.neg(1.92), F32.neg(1.55), 1.20, F32.neg(2.10), F32.neg(1.47), 1.42, F32.neg(2.04), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(1.63), 1.07, F32.neg(1.92), F32.neg(1.47), 1.42, F32.neg(2.04), F32.neg(1.55), 1.28, F32.neg(1.86), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(1.63), 1.07, F32.neg(1.92), F32.neg(1.66), 1.27, F32.neg(2.05), F32.neg(1.47), 1.42, F32.neg(2.04), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(1.63), 1.07, F32.neg(1.92), F32.neg(1.47), 1.42, F32.neg(2.04), F32.neg(1.44), 1.22, F32.neg(1.91), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(1.88), 1.15, F32.neg(1.99), F32.neg(2.02), 1.34, F32.neg(1.99), F32.neg(1.97), 1.51, F32.neg(2.15), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(1.88), 1.15, F32.neg(1.99), F32.neg(1.97), 1.51, F32.neg(2.15), F32.neg(1.83), 1.31, F32.neg(2.16), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(1.88), 1.15, F32.neg(1.99), F32.neg(1.90), 1.38, F32.neg(1.96), F32.neg(1.97), 1.51, F32.neg(2.15), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(1.88), 1.15, F32.neg(1.99), F32.neg(1.97), 1.51, F32.neg(2.15), F32.neg(1.95), 1.27, F32.neg(2.19), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(1.88), 1.15, F32.neg(1.99), F32.neg(1.81), 1.37, F32.neg(2.04), F32.neg(1.97), 1.51, F32.neg(2.15), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(1.88), 1.15, F32.neg(1.99), F32.neg(1.97), 1.51, F32.neg(2.15), F32.neg(2.04), 1.29, F32.neg(2.11), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(1.83), 0.80, F32.neg(1.60), F32.neg(1.91), 0.95, F32.neg(1.64), F32.neg(1.80), 1.07, F32.neg(1.73), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(1.83), 0.80, F32.neg(1.60), F32.neg(1.80), 1.07, F32.neg(1.73), F32.neg(1.72), 0.91, F32.neg(1.68), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(1.83), 0.80, F32.neg(1.60), F32.neg(1.79), 0.97, F32.neg(1.57), F32.neg(1.80), 1.07, F32.neg(1.73), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(1.83), 0.80, F32.neg(1.60), F32.neg(1.80), 1.07, F32.neg(1.73), F32.neg(1.84), 0.89, F32.neg(1.75), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(2.19), 1.11, F32.neg(1.86), F32.neg(2.26), 1.24, F32.neg(2.05), F32.neg(2.18), 1.46, F32.neg(2.04), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(2.19), 1.11, F32.neg(1.86), F32.neg(2.18), 1.46, F32.neg(2.04), F32.neg(2.11), 1.33, F32.neg(1.85), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(2.19), 1.11, F32.neg(1.86), F32.neg(2.31), 1.29, F32.neg(1.94), F32.neg(2.18), 1.46, F32.neg(2.04), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(2.19), 1.11, F32.neg(1.86), F32.neg(2.18), 1.46, F32.neg(2.04), F32.neg(2.05), 1.28, F32.neg(1.96), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(2.19), 1.11, F32.neg(1.86), F32.neg(2.24), 1.34, F32.neg(1.84), F32.neg(2.18), 1.46, F32.neg(2.04), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(2.19), 1.11, F32.neg(1.86), F32.neg(2.18), 1.46, F32.neg(2.04), F32.neg(2.13), 1.23, F32.neg(2.05), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(2.43), 1.19, F32.neg(1.76), F32.neg(2.45), 1.42, F32.neg(1.70), F32.neg(2.62), 1.54, F32.neg(1.82), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(2.43), 1.19, F32.neg(1.76), F32.neg(2.62), 1.54, F32.neg(1.82), F32.neg(2.60), 1.31, F32.neg(1.88), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(2.43), 1.19, F32.neg(1.76), F32.neg(2.41), 1.42, F32.neg(1.82), F32.neg(2.62), 1.54, F32.neg(1.82), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(2.43), 1.19, F32.neg(1.76), F32.neg(2.62), 1.54, F32.neg(1.82), F32.neg(2.64), 1.31, F32.neg(1.75), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(2.43), 1.19, F32.neg(1.76), F32.neg(2.49), 1.37, F32.neg(1.91), F32.neg(2.62), 1.54, F32.neg(1.82), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(2.43), 1.19, F32.neg(1.76), F32.neg(2.62), 1.54, F32.neg(1.82), F32.neg(2.56), 1.37, F32.neg(1.66), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(2.08), 0.86, F32.neg(1.52), F32.neg(2.06), 1.04, F32.neg(1.50), F32.neg(2.16), 1.13, F32.neg(1.63), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(2.08), 0.86, F32.neg(1.52), F32.neg(2.16), 1.13, F32.neg(1.63), F32.neg(2.18), 0.95, F32.neg(1.64), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(2.08), 0.86, F32.neg(1.52), F32.neg(2.04), 0.99, F32.neg(1.64), F32.neg(2.16), 1.13, F32.neg(1.63), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(2.08), 0.86, F32.neg(1.52), F32.neg(2.16), 1.13, F32.neg(1.63), F32.neg(2.20), 1.00, F32.neg(1.51), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(2.55), 1.23, F32.neg(1.44), F32.neg(2.72), 1.40, F32.neg(1.41), F32.neg(2.70), 1.58, F32.neg(1.56), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(2.55), 1.23, F32.neg(1.44), F32.neg(2.70), 1.58, F32.neg(1.56), F32.neg(2.53), 1.41, F32.neg(1.59), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(2.55), 1.23, F32.neg(1.44), F32.neg(2.60), 1.45, F32.neg(1.39), F32.neg(2.70), 1.58, F32.neg(1.56), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(2.55), 1.23, F32.neg(1.44), F32.neg(2.70), 1.58, F32.neg(1.56), F32.neg(2.64), 1.35, F32.neg(1.62), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(2.55), 1.23, F32.neg(1.44), F32.neg(2.51), 1.46, F32.neg(1.48), F32.neg(2.70), 1.58, F32.neg(1.56), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(2.55), 1.23, F32.neg(1.44), F32.neg(2.70), 1.58, F32.neg(1.56), F32.neg(2.74), 1.35, F32.neg(1.53), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(2.62), 1.31, F32.neg(1.22), F32.neg(2.63), 1.55, F32.neg(1.26), F32.neg(2.80), 1.66, F32.neg(1.14), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(2.62), 1.31, F32.neg(1.22), F32.neg(2.80), 1.66, F32.neg(1.14), F32.neg(2.79), 1.43, F32.neg(1.10), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(2.62), 1.31, F32.neg(1.22), F32.neg(2.74), 1.50, F32.neg(1.31), F32.neg(2.80), 1.66, F32.neg(1.14), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(2.62), 1.31, F32.neg(1.22), F32.neg(2.80), 1.66, F32.neg(1.14), F32.neg(2.68), 1.47, F32.neg(1.05), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(2.62), 1.31, F32.neg(1.22), F32.neg(2.82), 1.44, F32.neg(1.23), F32.neg(2.80), 1.66, F32.neg(1.14), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(2.62), 1.31, F32.neg(1.22), F32.neg(2.80), 1.66, F32.neg(1.14), F32.neg(2.60), 1.53, F32.neg(1.13), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(2.21), 0.96, F32.neg(1.29), F32.neg(2.23), 1.11, F32.neg(1.39), F32.neg(2.33), 1.24, F32.neg(1.31), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(2.21), 0.96, F32.neg(1.29), F32.neg(2.33), 1.24, F32.neg(1.31), F32.neg(2.31), 1.09, F32.neg(1.21), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(2.21), 0.96, F32.neg(1.29), F32.neg(2.35), 1.06, F32.neg(1.35), F32.neg(2.33), 1.24, F32.neg(1.31), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(2.21), 0.96, F32.neg(1.29), F32.neg(2.33), 1.24, F32.neg(1.31), F32.neg(2.19), 1.14, F32.neg(1.26), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(2.45), 1.37, F32.neg(0.92), F32.neg(2.48), 1.58, F32.neg(0.82), F32.neg(2.66), 1.72, F32.neg(0.90), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(2.45), 1.37, F32.neg(0.92), F32.neg(2.66), 1.72, F32.neg(0.90), F32.neg(2.63), 1.50, F32.neg(1.01), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(2.45), 1.37, F32.neg(0.92), F32.neg(2.45), 1.61, F32.neg(0.94), F32.neg(2.66), 1.72, F32.neg(0.90), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(2.45), 1.37, F32.neg(0.92), F32.neg(2.66), 1.72, F32.neg(0.90), F32.neg(2.66), 1.48, F32.neg(0.88), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(2.45), 1.37, F32.neg(0.92), F32.neg(2.52), 1.57, F32.neg(1.04), F32.neg(2.66), 1.72, F32.neg(0.90), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(2.45), 1.37, F32.neg(0.92), F32.neg(2.66), 1.72, F32.neg(0.90), F32.neg(2.59), 1.52, F32.neg(0.79), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(2.30), 1.45, F32.neg(0.73), F32.neg(2.42), 1.65, F32.neg(0.73), F32.neg(2.34), 1.81, F32.neg(0.56), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(2.30), 1.45, F32.neg(0.73), F32.neg(2.34), 1.81, F32.neg(0.56), F32.neg(2.22), 1.60, F32.neg(0.57), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(2.30), 1.45, F32.neg(0.73), F32.neg(2.44), 1.60, F32.neg(0.61), F32.neg(2.34), 1.81, F32.neg(0.56), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(2.30), 1.45, F32.neg(0.73), F32.neg(2.34), 1.81, F32.neg(0.56), F32.neg(2.20), 1.66, F32.neg(0.68), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(2.30), 1.45, F32.neg(0.73), F32.neg(2.34), 1.57, F32.neg(0.53), F32.neg(2.34), 1.81, F32.neg(0.56), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(2.30), 1.45, F32.neg(0.73), F32.neg(2.34), 1.81, F32.neg(0.56), F32.neg(2.29), 1.68, F32.neg(0.76), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(2.11), 1.09, F32.neg(1.06), F32.neg(2.22), 1.23, F32.neg(1.10), F32.neg(2.20), 1.37, F32.neg(0.98), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(2.11), 1.09, F32.neg(1.06), F32.neg(2.20), 1.37, F32.neg(0.98), F32.neg(2.09), 1.23, F32.neg(0.94), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(2.11), 1.09, F32.neg(1.06), F32.neg(2.23), 1.19, F32.neg(0.96), F32.neg(2.20), 1.37, F32.neg(0.98), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(2.11), 1.09, F32.neg(1.06), F32.neg(2.20), 1.37, F32.neg(0.98), F32.neg(2.08), 1.27, F32.neg(1.08), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(1.76), 1.51, F32.neg(0.75), F32.neg(1.74), 1.74, F32.neg(0.78), F32.neg(1.79), 1.86, F32.neg(0.58), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(1.76), 1.51, F32.neg(0.75), F32.neg(1.79), 1.86, F32.neg(0.58), F32.neg(1.80), 1.63, F32.neg(0.55), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(1.76), 1.51, F32.neg(0.75), F32.neg(1.87), 1.72, F32.neg(0.75), F32.neg(1.79), 1.86, F32.neg(0.58), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(1.76), 1.51, F32.neg(0.75), F32.neg(1.79), 1.86, F32.neg(0.58), F32.neg(1.68), 1.65, F32.neg(0.58), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(1.76), 1.51, F32.neg(0.75), F32.neg(1.90), 1.66, F32.neg(0.64), F32.neg(1.79), 1.86, F32.neg(0.58), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(1.76), 1.51, F32.neg(0.75), F32.neg(1.79), 1.86, F32.neg(0.58), F32.neg(1.65), 1.71, F32.neg(0.69), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(1.50), 1.59, F32.neg(0.84), F32.neg(1.43), 1.75, F32.neg(0.67), F32.neg(1.32), 1.94, F32.neg(0.76), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(1.50), 1.59, F32.neg(0.84), F32.neg(1.32), 1.94, F32.neg(0.76), F32.neg(1.40), 1.79, F32.neg(0.93), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(1.50), 1.59, F32.neg(0.84), F32.neg(1.32), 1.70, F32.neg(0.73), F32.neg(1.32), 1.94, F32.neg(0.76), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(1.50), 1.59, F32.neg(0.84), F32.neg(1.32), 1.94, F32.neg(0.76), F32.neg(1.50), 1.83, F32.neg(0.87), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(1.50), 1.59, F32.neg(0.84), F32.neg(1.31), 1.72, F32.neg(0.86), F32.neg(1.32), 1.94, F32.neg(0.76), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(1.50), 1.59, F32.neg(0.84), F32.neg(1.32), 1.94, F32.neg(0.76), F32.neg(1.52), 1.81, F32.neg(0.74), 0.20, 0.52, 0.17, 0.05} <> (Tri{F32.neg(1.79), 1.22, F32.neg(1.05), F32.neg(1.87), 1.37, F32.neg(0.97), F32.neg(1.75), 1.51, F32.neg(0.97), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(1.79), 1.22, F32.neg(1.05), F32.neg(1.75), 1.51, F32.neg(0.97), F32.neg(1.68), 1.36, F32.neg(1.05), 0.08, 0.32, 0.11, 0.05} <> (Tri{F32.neg(1.79), 1.22, F32.neg(1.05), F32.neg(1.74), 1.33, F32.neg(0.92), F32.neg(1.75), 1.51, F32.neg(0.97), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(1.79), 1.22, F32.neg(1.05), F32.neg(1.75), 1.51, F32.neg(0.97), F32.neg(1.81), 1.39, F32.neg(1.10), 0.24, 0.56, 0.19, 0.05} <> (Tri{F32.neg(1.91), 1.27, F32.neg(1.25), F32.neg(1.93), 1.46, F32.neg(1.39), F32.neg(1.89), 1.65, F32.neg(1.25), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(1.91), 1.27, F32.neg(1.25), F32.neg(1.89), 1.65, F32.neg(1.25), F32.neg(1.87), 1.46, F32.neg(1.11), 0.15, 0.46, 0.14, 0.05} <> (Tri{F32.neg(1.91), 1.27, F32.neg(1.25), F32.neg(2.03), 1.47, F32.neg(1.29), F32.neg(1.89), 1.65, F32.neg(1.25), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(1.91), 1.27, F32.neg(1.25), F32.neg(1.89), 1.65, F32.neg(1.25), F32.neg(1.77), 1.45, F32.neg(1.21), 0.10, 0.36, 0.12, 0.05} <> (Tri{F32.neg(1.91), 1.27, F32.neg(1.25), F32.neg(2.00), 1.46, F32.neg(1.16), F32.neg(1.89), 1.65, F32.neg(1.25), 0.12, 0.40, 0.13, 0.05} <> (Tri{F32.neg(1.91), 1.27, F32.neg(1.25), F32.neg(1.89), 1.65, F32.neg(1.25), F32.neg(1.80), 1.46, F32.neg(1.34), 0.12, 0.40, 0.13, 0.05} <> (Nil{}))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))

# Wind is an 8 by 8 incompressible fluid in the horizontal plane: semi-Lagrangian
# advection, one diffusion pass, then a Jacobi pressure projection. The west edge
# is the inlet. Each branch is a beam with lumped mass and bending stiffness
# 3 E I / L^3. Drag is 1/2 rho |v_rel| v_rel on the projected area, and the
# canopy pushes that momentum back into the cell it occupies. Leaves are light
# plates pinned to the twig, so the free corners follow the local wind.

type Joint is Data:
  Joint{parent: U32, x: F32, y: F32, z: F32, k: F32, mass: F32, damp: F32, area: F32, fixed: U32}

type Flex is Data:
  Flex{x: F32, y: F32, z: F32, vx: F32, vy: F32, vz: F32}

type Bone is Data:
  Bone{a: U32, b: U32}

type Advance is Data:
  Advance{flex: Flex, at: Vec3}

type Solved is Data:
  Solved{flex: List<&2, Flex>, at: List<&2, Vec3>}

type Wind is Data:
  Wind{t: F32, clock: F32, flow: List<&2, Vec3>, joints: List<&2, Joint>, flex: List<&2, Flex>, at: List<&2, Vec3>, anchors: List<&2, U32>}

def joints() -> List<&2, Joint>:
  Joint{0, F32.neg(1.90000), F32.neg(0.02000), F32.neg(1.25000), 40.0000, 2.0000, 20.0000, 0.02000, 1} <> (Joint{0, F32.neg(1.90000), 0.46000, F32.neg(1.25000), 4.0229, 12.2953, 11.9561, 0.10752, 0} <> (Joint{1, F32.neg(1.90000), 0.92000, F32.neg(1.25000), 1.6000, 4.6027, 4.6134, 0.06440, 0} <> (Joint{2, F32.neg(1.90000), 1.36000, F32.neg(1.25000), 1.6000, 1.2974, 2.4493, 0.03344, 0} <> (Joint{1, F32.neg(1.87000), 0.36000, F32.neg(1.13000), 6.9098, 1.0186, 4.5100, 0.01781, 0} <> (Joint{4, F32.neg(1.80000), 0.68000, F32.neg(0.76000), 1.6000, 0.9082, 2.0493, 0.02965, 0} <> (Joint{5, F32.neg(1.92000), 0.84000, F32.neg(0.53000), 1.6000, 0.4880, 1.5021, 0.01707, 0} <> (Joint{5, F32.neg(1.55000), 0.92000, F32.neg(0.57000), 1.6000, 0.6327, 1.7105, 0.02213, 0} <> (Joint{1, F32.neg(1.80000), 0.48000, F32.neg(1.20000), 13.0554, 0.6033, 4.7708, 0.01200, 0} <> (Joint{8, F32.neg(1.41000), 0.86000, F32.neg(0.99000), 1.6000, 1.0726, 2.2270, 0.03502, 0} <> (Joint{9, F32.neg(1.28000), 1.02000, F32.neg(0.76000), 1.6000, 0.4945, 1.5121, 0.01730, 0} <> (Joint{9, F32.neg(1.08000), 1.10000, F32.neg(1.03000), 1.6000, 0.6564, 1.7422, 0.02296, 0} <> (Joint{1, F32.neg(1.81000), 0.56000, F32.neg(1.30000), 4.6664, 0.6474, 2.9549, 0.01349, 0} <> (Joint{12, F32.neg(1.39000), 0.90000, F32.neg(1.52000), 1.6000, 1.0723, 2.2267, 0.03501, 0} <> (Joint{13, F32.neg(1.09000), 1.06000, F32.neg(1.49000), 1.6000, 0.5464, 1.5896, 0.01911, 0} <> (Joint{13, F32.neg(1.24000), 1.14000, F32.neg(1.78000), 1.6000, 0.6153, 1.6867, 0.02152, 0} <> (Joint{1, F32.neg(1.88000), 0.64000, F32.neg(1.34000), 1.6000, 0.7995, 1.9228, 0.01780, 0} <> (Joint{16, F32.neg(1.78000), 1.06000, F32.neg(1.80000), 1.6000, 1.1594, 2.3154, 0.03785, 0} <> (Joint{17, F32.neg(1.56000), 1.22000, F32.neg(1.97000), 1.6000, 0.5136, 1.5410, 0.01796, 0} <> (Joint{17, F32.neg(1.92000), 1.30000, F32.neg(2.06000), 1.6000, 0.6092, 1.6784, 0.02131, 0} <> (Joint{2, F32.neg(1.95000), 0.74000, F32.neg(1.32000), 1.6000, 0.6518, 1.7361, 0.01596, 0} <> (Joint{20, F32.neg(2.19000), 1.10000, F32.neg(1.68000), 1.6000, 1.0344, 2.1870, 0.03377, 0} <> (Joint{21, F32.neg(2.18000), 1.26000, F32.neg(1.94000), 1.6000, 0.4890, 1.5037, 0.01711, 0} <> (Joint{21, F32.neg(2.51000), 1.34000, F32.neg(1.78000), 1.6000, 0.6601, 1.7471, 0.02309, 0} <> (Joint{2, F32.neg(1.98000), 0.82000, F32.neg(1.26000), 3.4151, 0.4500, 2.1075, 0.01200, 0} <> (Joint{24, F32.neg(2.40000), 1.22000, F32.neg(1.32000), 1.6000, 1.0716, 2.2260, 0.03499, 0} <> (Joint{25, F32.neg(2.61000), 1.38000, F32.neg(1.50000), 1.6000, 0.5116, 1.5380, 0.01789, 0} <> (Joint{25, F32.neg(2.70000), 1.46000, F32.neg(1.19000), 1.6000, 0.6493, 1.7328, 0.02271, 0} <> (Joint{2, F32.neg(1.95000), 0.92000, F32.neg(1.20000), 20.4728, 0.4500, 5.1599, 0.01200, 0} <> (Joint{28, F32.neg(2.24000), 1.36000, F32.neg(0.94000), 1.6000, 1.0800, 2.2347, 0.03526, 0} <> (Joint{29, F32.neg(2.54000), 1.52000, F32.neg(0.91000), 1.6000, 0.5464, 1.5896, 0.01911, 0} <> (Joint{29, F32.neg(2.32000), 1.60000, F32.neg(0.66000), 1.6000, 0.6041, 1.6714, 0.02113, 0} <> (Joint{2, F32.neg(1.87000), 1.04000, F32.neg(1.20000), 3.0479, 0.4500, 1.9909, 0.01200, 0} <> (Joint{32, F32.neg(1.73000), 1.50000, F32.neg(0.93000), 1.6000, 1.0135, 2.1648, 0.03309, 0} <> (Joint{33, F32.neg(1.77000), 1.66000, F32.neg(0.68000), 1.6000, 0.4795, 1.4890, 0.01677, 0} <> (Joint{33, F32.neg(1.43000), 1.74000, F32.neg(0.80000), 1.6000, 0.6493, 1.7328, 0.02271, 0} <> Nil{})))))))))))))))))))))))))))))))))))

def bones() -> List<&2, Bone>:
  Bone{0, 1} <> (Bone{1, 2} <> (Bone{2, 3} <> (Bone{4, 5} <> (Bone{5, 6} <> (Bone{5, 7} <> (Bone{8, 9} <> (Bone{9, 10} <> (Bone{9, 11} <> (Bone{12, 13} <> (Bone{13, 14} <> (Bone{13, 15} <> (Bone{16, 17} <> (Bone{17, 18} <> (Bone{17, 19} <> (Bone{20, 21} <> (Bone{21, 22} <> (Bone{21, 23} <> (Bone{24, 25} <> (Bone{25, 26} <> (Bone{25, 27} <> (Bone{28, 29} <> (Bone{29, 30} <> (Bone{29, 31} <> (Bone{32, 33} <> (Bone{33, 34} <> (Bone{33, 35} <> Nil{}))))))))))))))))))))))))))

def fill_v(n: Nat, +v: Vec3) -> List<&2, Vec3>:
  match n:
    case 0n:
      Nil{}
    case 1n+p:
      v <> fill_v(p, v)

def fill_f(n: Nat, +v: F32) -> List<&2, F32>:
  match n:
    case 0n:
      Nil{}
    case 1n+p:
      v <> fill_f(p, v)

def fill_flex(n: Nat) -> List<&2, Flex>:
  match n:
    case 0n:
      Nil{}
    case 1n+p:
      Flex{0.0, 0.0, 0.0, 0.0, 0.0, 0.0} <> fill_flex(p)

def vec_at(xs: List<&2, Vec3>, +n: U32) -> Vec3:
  match xs:
    case Nil{}:
      V3{0.0, 0.0, 0.0}
    case h <> t:
      Bool.pick(Vec3, U32.is_eq(n, 0), h, vec_at(t, U32.sub(n, 1)))

def at_f(xs: List<&2, F32>, +n: U32) -> F32:
  match xs:
    case Nil{}:
      0.0
    case h <> t:
      pick_f(U32.is_eq(n, 0), h, at_f(t, U32.sub(n, 1)))

def u32_at(xs: List<&2, U32>, +n: U32) -> U32:
  match xs:
    case Nil{}:
      0
    case h <> t:
      Bool.pick(U32, U32.is_eq(n, 0), h, u32_at(t, U32.sub(n, 1)))

def gidx(i: U32, k: U32) -> U32:
  U32.add(i, U32.mul(k, 8))

def cell_i(+x: F32) -> U32:
  F32.to_u32(F32.clamp(((x + 3.30 : F32) / 0.35 : F32), 0.0, 7.0))

def cell_k(+z: F32) -> U32:
  F32.to_u32(F32.clamp(((z + 2.60 : F32) / 0.35 : F32), 0.0, 7.0))

def i_west(+i: U32) -> U32:
  Bool.pick(U32, U32.is_eq(i, 0), 0, U32.sub(i, 1))

def i_east(i: U32) -> U32:
  U32.min(U32.add(i, 1), 7)

def k_south(+k: U32) -> U32:
  Bool.pick(U32, U32.is_eq(k, 0), 0, U32.sub(k, 1))

def k_north(k: U32) -> U32:
  U32.min(U32.add(k, 1), 7)

def comp_x(v: Vec3) -> F32:
  match v:
    case V3{x, y, z}:
      x

def comp_y(v: Vec3) -> F32:
  match v:
    case V3{x, y, z}:
      y

def comp_z(v: Vec3) -> F32:
  match v:
    case V3{x, y, z}:
      z

def at_ik(+src: List<&2, Vec3>, i: U32, k: U32) -> Vec3:
  vec_at(src, gidx(i, k))

def joint_at(js: List<&2, Joint>, +n: U32) -> Joint:
  match js:
    case Nil{}:
      Joint{0, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0, 0.01, 1}
    case h <> t:
      Bool.pick(Joint, U32.is_eq(n, 0), h, joint_at(t, U32.sub(n, 1)))

def joint_parent(js: List<&2, Joint>, +n: U32) -> U32:
  match js:
    case Nil{}:
      0
    case Joint{parent, x, y, z, k, mass, damp, area, fixed} <> t:
      Bool.pick(U32, U32.is_eq(n, 0), parent, joint_parent(t, U32.sub(n, 1)))

def joint_fixed(js: List<&2, Joint>, +n: U32) -> U32:
  match js:
    case Nil{}:
      1
    case Joint{parent, x, y, z, k, mass, damp, area, fixed} <> t:
      Bool.pick(U32, U32.is_eq(n, 0), fixed, joint_fixed(t, U32.sub(n, 1)))

def joint_xyz(js: List<&2, Joint>, +n: U32) -> Vec3:
  match js:
    case Nil{}:
      V3{0.0, 0.0, 0.0}
    case Joint{parent, x, y, z, k, mass, damp, area, fixed} <> t:
      Bool.pick(Vec3, U32.is_eq(n, 0), V3{x, y, z}, joint_xyz(t, U32.sub(n, 1)))

def flex_at(xs: List<&2, Flex>, +n: U32) -> Flex:
  match xs:
    case Nil{}:
      Flex{0.0, 0.0, 0.0, 0.0, 0.0, 0.0}
    case h <> t:
      Bool.pick(Flex, U32.is_eq(n, 0), h, flex_at(t, U32.sub(n, 1)))

def flex_e(xs: List<&2, Flex>, +n: U32) -> Vec3:
  match xs:
    case Nil{}:
      V3{0.0, 0.0, 0.0}
    case Flex{x, y, z, vx, vy, vz} <> t:
      Bool.pick(Vec3, U32.is_eq(n, 0), V3{x, y, z}, flex_e(t, U32.sub(n, 1)))

def flex_v(xs: List<&2, Flex>, +n: U32) -> Vec3:
  match xs:
    case Nil{}:
      V3{0.0, 0.0, 0.0}
    case Flex{x, y, z, vx, vy, vz} <> t:
      Bool.pick(Vec3, U32.is_eq(n, 0), V3{vx, vy, vz}, flex_v(t, U32.sub(n, 1)))

def bone_a(bs: List<&2, Bone>, +n: U32) -> U32:
  match bs:
    case Nil{}:
      0
    case Bone{a, b} <> t:
      Bool.pick(U32, U32.is_eq(n, 0), a, bone_a(t, U32.sub(n, 1)))

def bone_b(bs: List<&2, Bone>, +n: U32) -> U32:
  match bs:
    case Nil{}:
      0
    case Bone{a, b} <> t:
      Bool.pick(U32, U32.is_eq(n, 0), b, bone_b(t, U32.sub(n, 1)))

def add3(a: Vec3, b: Vec3) -> Vec3:
  match a b:
    case V3{ax, ay, az} V3{bx, by, bz}:
      V3{(ax + bx : F32), (ay + by : F32), (az + bz : F32)}

def sub3(a: Vec3, b: Vec3) -> Vec3:
  match a b:
    case V3{ax, ay, az} V3{bx, by, bz}:
      V3{(ax - bx : F32), (ay - by : F32), (az - bz : F32)}

def chain_u(fuel: Nat, hold: Bool, +joints: List<&2, Joint>, +flexes: List<&2, Flex>, +i: U32) -> Vec3:
  match fuel hold:
    case 0n True{}:
      V3{0.0, 0.0, 0.0}
    case 0n False{}:
      V3{0.0, 0.0, 0.0}
    case 1n+p True{}:
      V3{0.0, 0.0, 0.0}
    case 1n+p False{}:
      +par = joint_parent(joints, i)
      add3(flex_e(flexes, i), chain_u(p, U32.is_eq(joint_fixed(joints, par), 1), joints, flexes, par))

def gust_vec(+t: F32) -> Vec3:
  +s = (2.2 + (F32.sin((t * 0.80 : F32)) * 1.6 : F32) + (F32.sin((t * 1.70 : F32)) * 0.7 : F32) : F32)
  +z = (F32.sin((t * 0.45 : F32)) * 1.1 : F32)
  V3{s, (F32.sin((t * 1.30 : F32)) * 0.35 : F32), z}

def parent_vel(hold: Bool, +flexes: List<&2, Flex>, +parent: U32) -> Vec3:
  match hold:
    case True{}:
      V3{0.0, 0.0, 0.0}
    case False{}:
      flex_v(flexes, parent)

def limit_over(+x: F32, +y: F32, +z: F32, +vx: F32, +vy: F32, +vz: F32, +len: F32, over: Bool) -> Flex:
  match over:
    case False{}:
      Flex{x, y, z, vx, vy, vz}
    case True{}:
      +s = (0.26 / len : F32)
      Flex{(x * s : F32), (y * s : F32), (z * s : F32), 0.0, 0.0, 0.0}

def limit_flex(+x: F32, +y: F32, +z: F32, +vx: F32, +vy: F32, +vz: F32) -> Flex:
  +len = len3(x, y, z)
  limit_over(x, y, z, vx, vy, vz, len, (len > 0.26 : F32))

def bend_step(
  +ex: F32, +ey: F32, +ez: F32, +vx: F32, +vy: F32, +vz: F32,
  +fx: F32, +fy: F32, +fz: F32, +k: F32, +mass: F32, +damp: F32, +dt: F32
) -> Flex:
  +den = (1.0 + ((damp * dt) / mass : F32) : F32)
  +nvx = (((vx + ((((fx - (k * ex : F32)) / mass : F32) * dt : F32) : F32) : F32) / den) : F32)
  +nvy = (((vy + ((((fy - (k * ey : F32)) / mass : F32) * dt : F32) : F32) : F32) / den) : F32)
  +nvz = (((vz + ((((fz - (k * ez : F32)) / mass : F32) * dt : F32) : F32) : F32) / den) : F32)
  limit_flex((ex + (nvx * dt) : F32), (ey + (nvy * dt) : F32), (ez + (nvz * dt) : F32), nvx, nvy, nvz)

def posed(f: Flex, +x: F32, +y: F32, +z: F32, +ux: F32, +uy: F32, +uz: F32) -> Advance:
  match f:
    case Flex{+ex, +ey, +ez, vx, vy, vz}:
      Advance{
        Flex{ex, ey, ez, vx, vy, vz},
        V3{(x + (ux + ex : F32) : F32), (y + (uy + ey : F32) : F32), (z + (uz + ez : F32) : F32)}}

def take_force(
  force: Vec3, +x: F32, +y: F32, +z: F32, +ux: F32, +uy: F32, +uz: F32,
  +ex: F32, +ey: F32, +ez: F32, +vx: F32, +vy: F32, +vz: F32,
  +k: F32, +mass: F32, +damp: F32, +dt: F32
) -> Advance:
  match force:
    case V3{fx, fy, fz}:
      posed(
        bend_step(ex, ey, ez, vx, vy, vz, fx, fy, fz, k, mass, damp, dt),
        x, y, z, ux, uy, uz)

def drag_of(
  w: Vec3, +fac: F32, +area: F32, +x: F32, +y: F32, +z: F32,
  +ux: F32, +uy: F32, +uz: F32, +ex: F32, +ey: F32, +ez: F32,
  +vx: F32, +vy: F32, +vz: F32, +pvx: F32, +pvy: F32, +pvz: F32,
  +k: F32, +mass: F32, +damp: F32, +dt: F32
) -> Advance:
  match w:
    case V3{wx, wy, wz}:
      +rx = ((wx * fac) - (vx + pvx : F32) : F32)
      +ry = ((wy * fac) - (vy + pvy : F32) : F32)
      +rz = ((wz * fac) - (vz + pvz : F32) : F32)
      +scale = (2.4 * area * len3(rx, ry, rz) : F32)
      take_force(V3{(rx * scale : F32), (ry * scale : F32), (rz * scale : F32)}, x, y, z, ux, uy, uz, ex, ey, ez, vx, vy, vz, k, mass, damp, dt)

def with_wind(
  up: Vec3, pv: Vec3, +x: F32, +y: F32, +z: F32, +k: F32, +mass: F32, +damp: F32, +area: F32,
  +ex: F32, +ey: F32, +ez: F32, +vx: F32, +vy: F32, +vz: F32,
  +flow: List<&2, Vec3>, +dt: F32
) -> Advance:
  match up pv:
    case V3{+ux, +uy, +uz} V3{pvx, pvy, pvz}:
      +px = (x + (ux + ex : F32) : F32)
      +py = (y + (uy + ey : F32) : F32)
      +pz = (z + (uz + ez : F32) : F32)
      +fac = (0.35 + (0.65 * F32.clamp((py / 1.50 : F32), 0.0, 1.0) : F32) : F32)
      drag_of(at_ik(flow, cell_i(px), cell_k(pz)), fac, area, x, y, z, ux, uy, uz, ex, ey, ez, vx, vy, vz, pvx, pvy, pvz, k, mass, damp, dt)

def advance_free(
  +parent: U32, +x: F32, +y: F32, +z: F32, +k: F32, +mass: F32, +damp: F32, +area: F32,
  +ex: F32, +ey: F32, +ez: F32, +vx: F32, +vy: F32, +vz: F32,
  +done: List<&2, Flex>, +allj: List<&2, Joint>, +flow: List<&2, Vec3>, +dt: F32
) -> Advance:
  +held = U32.is_eq(joint_fixed(allj, parent), 1)
  with_wind(chain_u(8n, held, allj, done, parent), parent_vel(held, done, parent), x, y, z, k, mass, damp, area, ex, ey, ez, vx, vy, vz, flow, dt)

def advance_hold(
  hold: Bool, +parent: U32, +x: F32, +y: F32, +z: F32, +k: F32, +mass: F32, +damp: F32, +area: F32,
  +ex: F32, +ey: F32, +ez: F32, +vx: F32, +vy: F32, +vz: F32,
  +done: List<&2, Flex>, +allj: List<&2, Joint>, +flow: List<&2, Vec3>, +dt: F32
) -> Advance:
  match hold:
    case True{}:
      Advance{Flex{0.0, 0.0, 0.0, 0.0, 0.0, 0.0}, V3{x, y, z}}
    case False{}:
      advance_free(parent, x, y, z, k, mass, damp, area, ex, ey, ez, vx, vy, vz, done, allj, flow, dt)

def advance(j: Joint, f: Flex, +done: List<&2, Flex>, +allj: List<&2, Joint>, +flow: List<&2, Vec3>, +dt: F32) -> Advance:
  match j f:
    case Joint{parent, x, y, z, k, mass, damp, area, fixed} Flex{ex, ey, ez, vx, vy, vz}:
      advance_hold(U32.is_eq(fixed, 1), parent, x, y, z, k, mass, damp, area, ex, ey, ez, vx, vy, vz, done, allj, flow, dt)

def append_flex(done: List<&2, Flex>, got: Advance) -> List<&2, Flex>:
  match got:
    case Advance{flex, at}:
      List.append(&2, Flex, done, flex <> Nil{})

def append_at(done: List<&2, Vec3>, got: Advance) -> List<&2, Vec3>:
  match got:
    case Advance{flex, at}:
      List.append(&2, Vec3, done, at <> Nil{})

def solve(
  n: Nat, +i: U32, +allj: List<&2, Joint>, +old: List<&2, Flex>, +flow: List<&2, Vec3>, +dt: F32,
  +done_f: List<&2, Flex>, +done_a: List<&2, Vec3>
) -> Solved:
  match n:
    case 0n:
      Solved{done_f, done_a}
    case 1n+p:
      +got = advance(joint_at(allj, i), flex_at(old, i), done_f, allj, flow, dt)
      solve(p, U32.add(i, 1), allj, old, flow, dt, append_flex(done_f, got), append_at(done_a, got))

def poke(xs: List<&2, Vec3>, +n: U32, +v: Vec3) -> List<&2, Vec3>:
  match xs:
    case Nil{}:
      Nil{}
    case h <> +t:
      Bool.pick(List<&2, Vec3>, U32.is_eq(n, 0), v <> t, h <> poke(t, U32.sub(n, 1), v))

def slow_with(+x: F32, +y: F32, +z: F32, f: Flex) -> Vec3:
  match f:
    case Flex{ex, ey, ez, vx, vy, vz}:
      V3{(x * 0.72 + vx * 0.12 : F32), (y * 0.90 : F32), (z * 0.72 + vz * 0.12 : F32)}

def slow_at(v: Vec3, f: Flex) -> Vec3:
  match v:
    case V3{x, y, z}:
      slow_with(x, y, z, f)

def canopy_poke(+flow: List<&2, Vec3>, p: Vec3, f: Flex) -> List<&2, Vec3>:
  match p:
    case V3{x, y, z}:
      +ix = gidx(cell_i(x), cell_k(z))
      poke(flow, ix, slow_at(vec_at(flow, ix), f))

def canopy(ats: List<&2, Vec3>, +i: U32, +flow: List<&2, Vec3>, +flex: List<&2, Flex>) -> List<&2, Vec3>:
  match ats:
    case Nil{}:
      flow
    case p <> t:
      canopy(t, U32.add(i, 1), canopy_poke(flow, p, flex_at(flex, i)), flex)

def advect_back(+src: List<&2, Vec3>, +cx: F32, +cz: F32, +dt: F32, v: Vec3) -> Vec3:
  match v:
    case V3{x, y, z}:
      at_ik(src, cell_i((cx - (x * dt) : F32)), cell_k((cz - (z * dt) : F32)))

def advect_cell(+src: List<&2, Vec3>, +i: U32, +dt: F32) -> Vec3:
  advect_back(src, (F32.neg(3.30) + ((U32.to_f32(U32.mod(i, 8)) + 0.5 : F32) * 0.35 : F32) : F32), (F32.neg(2.60) + ((U32.to_f32(U32.div(i, 8)) + 0.5 : F32) * 0.35 : F32) : F32), dt, vec_at(src, i))

def advect(n: Nat, +i: U32, +src: List<&2, Vec3>, +dt: F32) -> List<&2, Vec3>:
  match n:
    case 0n:
      Nil{}
    case 1n+p:
      advect_cell(src, i, dt) <> advect(p, U32.add(i, 1), src, dt)

def mix_diff(s: Vec3, e: Vec3, w: Vec3, n: Vec3, so: Vec3) -> Vec3:
  match s e w n so:
    case V3{sx, sy, sz} V3{ex, ey, ez} V3{wx, wy, wz} V3{nx, ny, nz} V3{ox, oy, oz}:
      V3{
        (sx * 0.68 + (ex + wx + nx + ox : F32) * 0.08 : F32),
        (sy * 0.68 + (ey + wy + ny + oy : F32) * 0.08 : F32),
        (sz * 0.68 + (ez + wz + nz + oz : F32) * 0.08 : F32)}

def diffuse_cell(+src: List<&2, Vec3>, +i: U32) -> Vec3:
  +a = U32.mod(i, 8)
  +c = U32.div(i, 8)
  +s = at_ik(src, a, c)
  +e = at_ik(src, i_east(a), c)
  +w = at_ik(src, i_west(a), c)
  +n = at_ik(src, a, k_north(c))
  +so = at_ik(src, a, k_south(c))
  mix_diff(s, e, w, n, so)

def diffuse(n: Nat, +i: U32, +src: List<&2, Vec3>) -> List<&2, Vec3>:
  match n:
    case 0n:
      Nil{}
    case 1n+p:
      diffuse_cell(src, i) <> diffuse(p, U32.add(i, 1), src)

def diverge_cell(+src: List<&2, Vec3>, +i: U32) -> F32:
  +a = U32.mod(i, 8)
  +c = U32.div(i, 8)
  +ue = comp_x(at_ik(src, i_east(a), c))
  +uw = comp_x(at_ik(src, i_west(a), c))
  +zn = comp_z(at_ik(src, a, k_north(c)))
  +zs = comp_z(at_ik(src, a, k_south(c)))
  (((ue - uw : F32) + (zn - zs : F32) : F32) / 0.70 : F32)

def diverge(n: Nat, +i: U32, +src: List<&2, Vec3>) -> List<&2, F32>:
  match n:
    case 0n:
      Nil{}
    case 1n+p:
      diverge_cell(src, i) <> diverge(p, U32.add(i, 1), src)

def jacobi_cell(+prev: List<&2, F32>, +divs: List<&2, F32>, +i: U32) -> F32:
  +a = U32.mod(i, 8)
  +c = U32.div(i, 8)
  +sum = (at_f(prev, gidx(i_east(a), c)) + at_f(prev, gidx(i_west(a), c)) + at_f(prev, gidx(a, k_north(c))) + at_f(prev, gidx(a, k_south(c))) : F32)
  ((sum - (at_f(divs, i) * 0.1225 : F32) : F32) / 4.0 : F32)

def jacobi(n: Nat, +i: U32, +prev: List<&2, F32>, +divs: List<&2, F32>) -> List<&2, F32>:
  match n:
    case 0n:
      Nil{}
    case 1n+p:
      jacobi_cell(prev, divs, i) <> jacobi(p, U32.add(i, 1), prev, divs)

def relax(n: Nat, +prev: List<&2, F32>, +divs: List<&2, F32>) -> List<&2, F32>:
  match n:
    case 0n:
      prev
    case 1n+k:
      relax(k, jacobi(64n, 0, prev, divs), divs)

def correct_v(v: Vec3, +gx: F32, +gz: F32) -> Vec3:
  match v:
    case V3{x, y, z}:
      V3{(x - gx : F32), y, (z - gz : F32)}

def correct_cell(+src: List<&2, Vec3>, +press: List<&2, F32>, +i: U32) -> Vec3:
  +a = U32.mod(i, 8)
  +c = U32.div(i, 8)
  +gx = (((at_f(press, gidx(i_east(a), c)) - at_f(press, gidx(i_west(a), c)) : F32) / 0.70) : F32)
  +gz = (((at_f(press, gidx(a, k_north(c))) - at_f(press, gidx(a, k_south(c))) : F32) / 0.70) : F32)
  correct_v(at_ik(src, a, c), gx, gz)

def correct(n: Nat, +i: U32, +src: List<&2, Vec3>, +press: List<&2, F32>) -> List<&2, Vec3>:
  match n:
    case 0n:
      Nil{}
    case 1n+p:
      correct_cell(src, press, i) <> correct(p, U32.add(i, 1), src, press)

def project(+src: List<&2, Vec3>) -> List<&2, Vec3>:
  +divs = diverge(64n, 0, src)
  correct(64n, 0, src, relax(4n, fill_f(64n, 0.0), divs))

def inlet_cell(edge: Bool, +old: Vec3, +t: F32) -> Vec3:
  match edge:
    case True{}:
      gust_vec(t)
    case False{}:
      old

def inlet_at(+src: List<&2, Vec3>, +i: U32, +t: F32) -> Vec3:
  inlet_cell(U32.is_eq(U32.mod(i, 8), 0), vec_at(src, i), t)

def inlet(n: Nat, +i: U32, +src: List<&2, Vec3>, +t: F32) -> List<&2, Vec3>:
  match n:
    case 0n:
      Nil{}
    case 1n+p:
      inlet_at(src, i, t) <> inlet(p, U32.add(i, 1), src, t)

def step_flow(+flow: List<&2, Vec3>, +dt: F32, +t: F32) -> List<&2, Vec3>:
  inlet(64n, 0, project(diffuse(64n, 0, advect(64n, 0, flow, dt))), t)

def rest_at(js: List<&2, Joint>) -> List<&2, Vec3>:
  match js:
    case Nil{}:
      Nil{}
    case Joint{parent, x, y, z, k, mass, damp, area, fixed} <> t:
      V3{x, y, z} <> rest_at(t)

def best_joint(js: List<&2, Joint>, +i: U32, best_i: U32, +best_d: F32, +x: F32, +y: F32, +z: F32) -> U32:
  match js:
    case Nil{}:
      best_i
    case Joint{parent, jx, jy, jz, k, mass, damp, area, fixed} <> t:
      +d = len3((x - jx : F32), (y - jy : F32), (z - jz : F32))
      +near = (d < best_d : F32)
      best_joint(t, U32.add(i, 1), Bool.pick(U32, near, i, best_i), pick_f(near, d, best_d), x, y, z)

def leaf_anchors(ts: List<&2, Tri>, +js: List<&2, Joint>) -> List<&2, U32>:
  match ts:
    case Nil{}:
      Nil{}
    case Tri{ax, ay, az, bx, by, bz, cx, cy, cz, cr, cg, cb, refl} <> t:
      best_joint(js, 0, 0, 10000.0, ax, ay, az) <> leaf_anchors(t, js)

def wind_new(+clock: F32) -> Wind:
  +js = joints()
  Wind{0.0, clock, fill_v(64n, gust_vec(0.0)), js, fill_flex(36n), rest_at(js), leaf_anchors(leaves(), js)}

def elapsed(+prev: F32, +now: F32) -> F32:
  F32.clamp(((now - prev) / 1000.0 : F32), 0.012, 0.04)

def gust_pack(+t: F32, +now: F32, got: Solved, +joints: List<&2, Joint>, +anchors: List<&2, U32>, +flow: List<&2, Vec3>) -> Wind:
  match got:
    case Solved{+flex, +at}:
      Wind{t, now, canopy(at, 0, flow, flex), joints, flex, at, anchors}

def gust(w: Wind, +now: F32) -> Wind:
  match w:
    case Wind{t, clock, flow, +joints, flex, at, anchors}:
      +dt = elapsed(clock, now)
      +t2 = (t + dt : F32)
      +flow1 = step_flow(flow, dt, t2)
      gust_pack(t2, now, solve(36n, 0, joints, flex, flow1, dt, Nil{}, Nil{}), joints, anchors, flow1)

def place_cyl(c: Cyl, pa: Vec3, pb: Vec3) -> Cyl:
  match c pa pb:
    case Cyl{ax, ay, az, bx, by, bz, ra, rb, cr, cg, cb, refl} V3{px, py, pz} V3{qx, qy, qz}:
      Cyl{px, py, pz, qx, qy, qz, ra, rb, cr, cg, cb, refl}

def blow_cyls(cs: List<&2, Cyl>, +i: U32, +bs: List<&2, Bone>, +at: List<&2, Vec3>) -> List<&2, Cyl>:
  match cs:
    case Nil{}:
      Nil{}
    case c <> t:
      place_cyl(c, vec_at(at, bone_a(bs, i)), vec_at(at, bone_b(bs, i))) <> blow_cyls(t, U32.add(i, 1), bs, at)

def still_tri(
  +ax: F32, +ay: F32, +az: F32, +bx: F32, +by: F32, +bz: F32, +cx: F32, +cy: F32, +cz: F32,
  cr: F32, cg: F32, cb: F32, refl: F32, +ux: F32, +uy: F32, +uz: F32
) -> Tri:
  Tri{
    (ax + ux : F32), (ay + uy : F32), (az + uz : F32),
    (bx + ux : F32), (by + uy : F32), (bz + uz : F32),
    (cx + ux : F32), (cy + uy : F32), (cz + uz : F32),
    cr, cg, cb, refl}

def flutter_tri(
  +ax: F32, +ay: F32, +az: F32, +bx: F32, +by: F32, +bz: F32, +cx: F32, +cy: F32, +cz: F32,
  cr: F32, cg: F32, cb: F32, refl: F32, +ux: F32, +uy: F32, +uz: F32,
  +wx: F32, +wy: F32, +wz: F32, +sp: F32, +amp: F32
) -> Tri:
  +s = (amp / sp : F32)
  +fx = (wx * s : F32)
  +fy = ((wy * s) - (amp * 0.35) : F32)
  +fz = (wz * s : F32)
  Tri{
    (ax + ux : F32), (ay + uy : F32), (az + uz : F32),
    (bx + (ux + fx : F32) : F32), (by + (uy + fy : F32) : F32), (bz + (uz + fz : F32) : F32),
    (cx + (ux + fx : F32) : F32), (cy + (uy + fy : F32) : F32), (cz + (uz + fz : F32) : F32),
    cr, cg, cb, refl}

def blow_flutter(
  +ax: F32, +ay: F32, +az: F32, +bx: F32, +by: F32, +bz: F32, +cx: F32, +cy: F32, +cz: F32,
  cr: F32, cg: F32, cb: F32, refl: F32, +ux: F32, +uy: F32, +uz: F32,
  +wx: F32, +wy: F32, +wz: F32, +sp: F32, +amp: F32, tiny: Bool
) -> Tri:
  match tiny:
    case True{}:
      still_tri(ax, ay, az, bx, by, bz, cx, cy, cz, cr, cg, cb, refl, ux, uy, uz)
    case False{}:
      flutter_tri(ax, ay, az, bx, by, bz, cx, cy, cz, cr, cg, cb, refl, ux, uy, uz, wx, wy, wz, sp, amp)

def blow_tri(tri: Tri, u: Vec3, w: Vec3) -> Tri:
  match tri u w:
    case Tri{ax, ay, az, bx, by, bz, cx, cy, cz, cr, cg, cb, refl} V3{ux, uy, uz} V3{+wx, +wy, +wz}:
      +sp = len3(wx, wy, wz)
      blow_flutter(ax, ay, az, bx, by, bz, cx, cy, cz, cr, cg, cb, refl, ux, uy, uz, wx, wy, wz, sp, F32.min((sp * 0.09 : F32), 0.22), (sp < 0.0001 : F32))

def blow_one(tri: Tri, +i: U32, +joints: List<&2, Joint>, +at: List<&2, Vec3>, +flow: List<&2, Vec3>) -> Tri:
  +p = vec_at(at, i)
  blow_tri(tri, sub3(p, joint_xyz(joints, i)), at_ik(flow, cell_i(comp_x(p)), cell_k(comp_z(p))))

def blow_leaves(
  ts: List<&2, Tri>, +i: U32, +ans: List<&2, U32>, +joints: List<&2, Joint>, +at: List<&2, Vec3>, +flow: List<&2, Vec3>
) -> List<&2, Tri>:
  match ts:
    case Nil{}:
      Nil{}
    case tri <> t:
      blow_one(tri, u32_at(ans, i), joints, at, flow) <> blow_leaves(t, U32.add(i, 1), ans, joints, at, flow)

# Spin a point around the original trunk. yaw 0 leaves the tree as it stands.
def yaw_dx(+co: F32, +sn: F32, +x: F32, +z: F32) -> F32:
  +dx = (x - F32.neg(1.90) : F32)
  +dz = (z - F32.neg(1.25) : F32)
  (co * dx - sn * dz : F32)

def yaw_dz(+co: F32, +sn: F32, +x: F32, +z: F32) -> F32:
  +dx = (x - F32.neg(1.90) : F32)
  +dz = (z - F32.neg(1.25) : F32)
  (sn * dx + co * dz : F32)

def spin_cyl(c: Cyl, +co: F32, +sn: F32, +nx: F32, +nz: F32) -> Cyl:
  match c:
    case Cyl{+ax, ay, +az, +bx, by, +bz, ra, rb, cr, cg, cb, refl}:
      Cyl{
        (nx + yaw_dx(co, sn, ax, az) : F32), ay, (nz + yaw_dz(co, sn, ax, az) : F32),
        (nx + yaw_dx(co, sn, bx, bz) : F32), by, (nz + yaw_dz(co, sn, bx, bz) : F32),
        ra, rb, cr, cg, cb, refl}

def spin_cyls(cs: List<&2, Cyl>, +co: F32, +sn: F32, +nx: F32, +nz: F32) -> List<&2, Cyl>:
  match cs:
    case Nil{}:
      Nil{}
    case c <> t:
      spin_cyl(c, co, sn, nx, nz) <> spin_cyls(t, co, sn, nx, nz)

def spin_tri(tri: Tri, +co: F32, +sn: F32, +nx: F32, +nz: F32) -> Tri:
  match tri:
    case Tri{+ax, ay, +az, +bx, by, +bz, +cx, cy, +cz, cr, cg, cb, refl}:
      Tri{
        (nx + yaw_dx(co, sn, ax, az) : F32), ay, (nz + yaw_dz(co, sn, ax, az) : F32),
        (nx + yaw_dx(co, sn, bx, bz) : F32), by, (nz + yaw_dz(co, sn, bx, bz) : F32),
        (nx + yaw_dx(co, sn, cx, cz) : F32), cy, (nz + yaw_dz(co, sn, cx, cz) : F32),
        cr, cg, cb, refl}

def spin_tris(ts: List<&2, Tri>, +co: F32, +sn: F32, +nx: F32, +nz: F32) -> List<&2, Tri>:
  match ts:
    case Nil{}:
      Nil{}
    case tri <> t:
      spin_tri(tri, co, sn, nx, nz) <> spin_tris(t, co, sn, nx, nz)

# One copy: yaw about the trunk, then the trunk stands at (x, z).
type Grove is Data:
  Grove{yaw: F32, x: F32, z: F32}

# Six turns of the same tree, ringed around the spheres.
def grove() -> List<&2, Grove>:
  Grove{F32.neg(0.4636), 2.5500, F32.neg(1.1500)}
    <> (Grove{F32.neg(1.6914), F32.neg(0.3500), F32.neg(3.2000)}
    <> (Grove{F32.neg(2.5158), F32.neg(4.0600), F32.neg(2.8700)}
    <> (Grove{3.0503, F32.neg(3.9900), 0.4700}
    <> (Grove{2.3340, F32.neg(2.1500), 2.4000}
    <> (Grove{0.5569, 2.7000, 1.7500}
    <> Nil{})))))

def turned_beams(gs: List<&2, Grove>, +cs: List<&2, Cyl>) -> List<&2, Knot>:
  match gs:
    case Nil{}:
      Nil{}
    case Grove{+yaw, x, z} <> t:
      +co = F32.cos(yaw)
      +sn = F32.sin(yaw)
      List.append(&2, Knot, beams_of(spin_cyls(cs, co, sn, x, z)), turned_beams(t, cs))

def turned_blades(gs: List<&2, Grove>, +ts: List<&2, Tri>) -> List<&2, Knot>:
  match gs:
    case Nil{}:
      Nil{}
    case Grove{+yaw, x, z} <> t:
      +co = F32.cos(yaw)
      +sn = F32.sin(yaw)
      List.append(&2, Knot, blades_of(spin_tris(ts, co, sn, x, z)), turned_blades(t, ts))

# Middle of the four outer corners of a two-triangle leaf.
def blade_mid(a: Tri, b: Tri) -> Vec3:
  match a b:
    case Tri{ax, ay, az, bx, by, bz, cx, cy, cz, cr, cg, cb, refl} Tri{dx, dy, dz, ex, ey, ez, fx, fy, fz, dr, dg, db, dref}:
      V3{
        ((bx + cx + ex + fx : F32) * 0.25 : F32),
        ((by + cy + ey + fy : F32) * 0.25 : F32),
        ((bz + cz + ez + fz : F32) * 0.25 : F32)}

# The branch a leaf sits on: its axis, and how far the leaf base is from that axis.
type Near is Data:
  Near{d: F32, ax: F32, ay: F32, az: F32, bx: F32, by: F32, bz: F32, ra: F32, rb: F32}

# Where the stem begins and where the leaf's base sits.
type Seat is Data:
  Seat{sx: F32, sy: F32, sz: F32, ex: F32, ey: F32, ez: F32}

def near_far() -> Near:
  Near{10000.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.03, 0.03}

def seg_near(c: Cyl, +px: F32, +py: F32, +pz: F32) -> Near:
  match c:
    case Cyl{+ax, +ay, +az, +bx, +by, +bz, ra, rb, cr, cg, cb, refl}:
      +abx = (bx - ax : F32)
      +aby = (by - ay : F32)
      +abz = (bz - az : F32)
      +len2 = (abx * abx + aby * aby + abz * abz : F32)
      +t = F32.clamp((((px - ax : F32) * abx + (py - ay : F32) * aby + (pz - az : F32) * abz : F32) / len2 : F32), 0.0, 1.0)
      +qx = (ax + (abx * t : F32) : F32)
      +qy = (ay + (aby * t : F32) : F32)
      +qz = (az + (abz * t : F32) : F32)
      +dx = (px - qx : F32)
      +dy = (py - qy : F32)
      +dz = (pz - qz : F32)
      Near{
        F32.sqrt((dx * dx + dy * dy + dz * dz : F32)),
        ax, ay, az, bx, by, bz, ra, rb}

def pick_near(a: Near, b: Near) -> Near:
  match a b:
    case Near{+da, aax, aay, aaz, abx, aby, abz, ara, arb} Near{+db, bax, bay, baz, bbx, bby, bbz, bra, brb}:
      Bool.pick(
        Near,
        (da < db : F32),
        Near{da, aax, aay, aaz, abx, aby, abz, ara, arb},
        Near{db, bax, bay, baz, bbx, bby, bbz, bra, brb})

def hunt(cs: List<&2, Cyl>, best: Near, +px: F32, +py: F32, +pz: F32) -> Near:
  match cs:
    case Nil{}:
      best
    case c <> t:
      hunt(t, pick_near(best, seg_near(c, px, py, pz)), px, py, pz)

# True when the blade hangs past this branch's end.
def went_past(n: Near, +mx: F32, +my: F32, +mz: F32) -> Bool:
  match n:
    case Near{d, ax, ay, az, +bx, +by, +bz, ra, rb}:
      (((mx - bx : F32) * (bx - ax : F32) + (my - by : F32) * (by - ay : F32) + (mz - bz : F32) * (bz - az : F32) : F32) > 0.0 : F32)

# Stem from the branch end, along the branch, fanning out toward this leaf.
def seat_tip_axis(axis: Vec3, +bx: F32, +by: F32, +bz: F32, +mx: F32, +my: F32, +mz: F32) -> Seat:
  match axis:
    case V3{+dx, +dy, +dz}:
      +along = (((mx - bx : F32) * dx + (my - by : F32) * dy + (mz - bz : F32) * dz : F32))
      Seat{
        bx, by, bz,
        (bx + (dx * 0.14 : F32) + ((mx - bx : F32) - (dx * along : F32) : F32) : F32),
        (by + (dy * 0.14 : F32) + ((my - by : F32) - (dy * along : F32) : F32) : F32),
        (bz + (dz * 0.14 : F32) + ((mz - bz : F32) - (dz * along : F32) : F32) : F32)}

def seat_tip(n: Near, +mx: F32, +my: F32, +mz: F32) -> Seat:
  match n:
    case Near{d, ax, ay, az, +bx, +by, +bz, ra, rb}:
      seat_tip_axis(norm3((bx - ax : F32), (by - ay : F32), (bz - az : F32)), bx, by, bz, mx, my, mz)

# A leaf beside a limb: the stem begins on the bark and runs along the branch.
def seat_side_axis(radial: Vec3, axis: Vec3, +qx: F32, +qy: F32, +qz: F32, +rad: F32) -> Seat:
  match radial axis:
    case V3{+rx, +ry, +rz} V3{dx, dy, dz}:
      +sx = (qx + (rx * rad : F32) : F32)
      +sy = (qy + (ry * rad : F32) : F32)
      +sz = (qz + (rz * rad : F32) : F32)
      Seat{
        sx, sy, sz,
        (sx + (dx * 0.14 : F32) + (rx * 0.05 : F32) : F32),
        (sy + (dy * 0.14 : F32) + (ry * 0.05 : F32) : F32),
        (sz + (dz * 0.14 : F32) + (rz * 0.05 : F32) : F32)}

def seat_side(n: Near, +px: F32, +py: F32, +pz: F32) -> Seat:
  match n:
    case Near{d, +ax, +ay, +az, +bx, +by, +bz, +ra, +rb}:
      +abx = (bx - ax : F32)
      +aby = (by - ay : F32)
      +abz = (bz - az : F32)
      +len2 = (abx * abx + aby * aby + abz * abz : F32)
      +t = F32.clamp((((px - ax : F32) * abx + (py - ay : F32) * aby + (pz - az : F32) * abz : F32) / len2 : F32), 0.0, 1.0)
      +qx = (ax + (abx * t : F32) : F32)
      +qy = (ay + (aby * t : F32) : F32)
      +qz = (az + (abz * t : F32) : F32)
      +rad = (ra + ((rb - ra : F32) * t : F32) : F32)
      seat_side_axis(
        norm3((px - qx : F32), (py - qy : F32), (pz - qz : F32)),
        norm3(abx, aby, abz),
        qx, qy, qz, rad)

def seat_pick(+n: Near, +px: F32, +py: F32, +pz: F32, +mx: F32, +my: F32, +mz: F32) -> Seat:
  Bool.pick(Seat, went_past(n, mx, my, mz), seat_tip(n, mx, my, mz), seat_side(n, px, py, pz))

def seat_from(a: Tri, mid: Vec3) -> Seat:
  match a mid:
    case Tri{+ax, +ay, +az, bx, by, bz, cx, cy, cz, cr, cg, cb, refl} V3{mx, my, mz}:
      seat_pick(hunt(branches(), near_far(), ax, ay, az), ax, ay, az, mx, my, mz)

def seat_of(+a: Tri, b: Tri) -> Seat:
  seat_from(a, blade_mid(a, b))

def shift_tri(tri: Tri, v: Vec3) -> Tri:
  match tri v:
    case Tri{ax, ay, az, bx, by, bz, cx, cy, cz, cr, cg, cb, refl} V3{+vx, +vy, +vz}:
      Tri{
        (ax + vx : F32), (ay + vy : F32), (az + vz : F32),
        (bx + vx : F32), (by + vy : F32), (bz + vz : F32),
        (cx + vx : F32), (cy + vy : F32), (cz + vz : F32),
        cr, cg, cb, refl}

def lift_with(a: Tri, b: Tri, v: Vec3) -> List<&2, Tri>:
  match v:
    case V3{+vx, +vy, +vz}:
      shift_tri(a, V3{vx, vy, vz}) <> (shift_tri(b, V3{vx, vy, vz}) <> Nil{})

def stem_of(seat: Seat) -> Cyl:
  match seat:
    case Seat{sx, sy, sz, ex, ey, ez}:
      Cyl{sx, sy, sz, ex, ey, ez, 0.024, 0.014, 0.30, 0.42, 0.14, 0.03}

# Move the shared base onto the stem's far end. The blade comes with it.
def leaf_shift(a: Tri, seat: Seat) -> Vec3:
  match a seat:
    case Tri{ax, ay, az, bx, by, bz, cx, cy, cz, cr, cg, cb, refl} Seat{sx, sy, sz, ex, ey, ez}:
      V3{(ex - ax : F32), (ey - ay : F32), (ez - az : F32)}

# One leaf waiting for its partner, and a stem list beside the lifted blades.
type Petal is Data:
  Bare{}
  Got{tri: Tri}

type Sprig is Data:
  Sprig{stems: List<&2, Cyl>, blades: List<&2, Tri>}

def sprig_nil() -> Sprig:
  Sprig{Nil{}, Nil{}}

def cat_sprig(part: Sprig, rest: Sprig) -> Sprig:
  match part rest:
    case Sprig{sa, ba} Sprig{sb, bb}:
      Sprig{List.append(&2, Cyl, sa, sb), List.append(&2, Tri, ba, bb)}

def emit_at(+prev: Tri, +a: Tri, +seat: Seat) -> Sprig:
  Sprig{stem_of(seat) <> Nil{}, lift_with(prev, a, leaf_shift(prev, seat))}

def emit(+prev: Tri, +a: Tri) -> Sprig:
  emit_at(prev, a, seat_of(prev, a))

# Leaves are stored in pairs that share a base. Each pair grows one stem.
def sprout(ts: List<&2, Tri>, hold: Petal) -> Sprig:
  match ts hold:
    case Nil{} Bare{}:
      sprig_nil()
    case Nil{} Got{tri}:
      Sprig{Nil{}, tri <> Nil{}}
    case (a <> t) Bare{}:
      sprout(t, Got{a})
    case (a <> t) Got{prev}:
      cat_sprig(emit(prev, a), sprout(t, Bare{}))

def anchor_of(ans: List<&2, U32>) -> U32:
  match ans:
    case Nil{}:
      0
    case h <> t:
      h

def drop1(ans: List<&2, U32>) -> List<&2, U32>:
  match ans:
    case Nil{}:
      Nil{}
    case h <> t:
      t

def joint_disp(+i: U32, +joints: List<&2, Joint>, +at: List<&2, Vec3>) -> Vec3:
  sub3(vec_at(at, i), joint_xyz(joints, i))

def move_cyl(c: Cyl, u: Vec3) -> Cyl:
  match c u:
    case Cyl{ax, ay, az, bx, by, bz, ra, rb, cr, cg, cb, refl} V3{+ux, +uy, +uz}:
      Cyl{
        (ax + ux : F32), (ay + uy : F32), (az + uz : F32),
        (bx + ux : F32), (by + uy : F32), (bz + uz : F32),
        ra, rb, cr, cg, cb, refl}

# A stem follows the joint of the first triangle in its pair.
def blow_stems(
  cs: List<&2, Cyl>, +ans: List<&2, U32>, +joints: List<&2, Joint>, +at: List<&2, Vec3>
) -> List<&2, Cyl>:
  match cs:
    case Nil{}:
      Nil{}
    case c <> t:
      move_cyl(c, joint_disp(anchor_of(ans), joints, at)) <> blow_stems(t, drop1(drop1(ans)), joints, at)

def grow_parts(
  sprig: Sprig, +cs: List<&2, Cyl>, +gs: List<&2, Grove>,
  +anchors: List<&2, U32>, +joints: List<&2, Joint>, +at: List<&2, Vec3>, flow: List<&2, Vec3>
) -> Knot:
  match sprig:
    case Sprig{stems, blades}:
      +ss = blow_stems(stems, anchors, joints, at)
      +ts = blow_leaves(blades, 0, anchors, joints, at, flow)
      join(
        fold_tree(
          32n,
          List.append(&2, Knot,
            sphere_row(),
            List.append(&2, Knot,
              beams_of(cs),
              List.append(&2, Knot,
                beams_of(ss),
                List.append(&2, Knot,
                  blades_of(ts),
                  List.append(&2, Knot,
                    turned_beams(gs, cs),
                    List.append(&2, Knot, turned_beams(gs, ss), turned_blades(gs, ts)))))))),
        ground_tip())

# Ground sphere beside the cluster of spheres and the blown, rotated trees.
def grown(w: Wind) -> Knot:
  match w:
    case Wind{t, clock, flow, +joints, flex, +at, +anchors}:
      grow_parts(
        sprout(leaves(), Bare{}),
        blow_cyls(branches(), 0, bones(), at),
        grove(),
        anchors, joints, at, flow)

# A leaf in front of the light lets its thru fraction through. Anything solid blocks.
def saw_vis(h: Hit) -> F32:
  match h:
    case Miss{}:
      1.0
    case Hit{t, px, py, pz, nx, ny, nz, cr, cg, cb, refl, +thru}:
      pick_f((thru > 0.02 : F32), thru, 0.0)

def light_vis(
  +tree: Knot, +ox: F32, +oy: F32, +oz: F32, +dx: F32, +dy: F32, +dz: F32
) -> F32:
  saw_vis(closest(tree, ox, oy, oz, dx, dy, dz))

# Sun from the upper right, fill from the upper left. spec rides on the sun only.
# A leaf also glows when the sun is behind it and nothing solid blocks that side.
def surface(
  +px: F32, +py: F32, +pz: F32, +nx: F32, +ny: F32, +nz: F32,
  +cr: F32, +cg: F32, +cb: F32, +dx: F32, +dy: F32, +dz: F32,
  +thru: F32, +tree: Knot
) -> Vec3:
  +eps = {0.02 : F32}
  +ox = (px + (nx * eps) : F32)
  +oy = (py + (ny * eps) : F32)
  +oz = (pz + (nz * eps) : F32)
  +bx = (px - (nx * eps) : F32)
  +by = (py - (ny * eps) : F32)
  +bz = (pz - (nz * eps) : F32)
  +lx = {F32.neg(0.31701148) : F32}
  +ly = {0.81014045 : F32}
  +lz = {F32.neg(0.49312897) : F32}
  +nl = (nx * lx + ny * ly + nz * lz : F32)
  +ndotl = max0(nl)
  +ndotf = max0((nx * 0.57543534 + ny * 0.51789180 + nz * 0.63297887 : F32))
  +vis = light_vis(tree, ox, oy, oz, lx, ly, lz)
  +bvis = light_vis(tree, bx, by, bz, lx, ly, lz)
  +glow = (max0(F32.neg(nl)) * bvis * pick_f((thru > 0.02 : F32), 1.35, 0.0) : F32)
  +rx = ((ndotl * (nx * 2.0)) - lx : F32)
  +ry = ((ndotl * (ny * 2.0)) - ly : F32)
  +rz = ((ndotl * (nz * 2.0)) - lz : F32)
  +vd = max0((rx * F32.neg(dx) + ry * F32.neg(dy) + rz * F32.neg(dz) : F32))
  +spec = (F32.pow(vd, 56.0) * ndotl * vis : F32)
  +lit = (0.11 + ndotl * vis * 1.10 + ndotf * 0.24 : F32)
  V3{
    (cr * lit + spec * 0.90 + glow * 0.85 : F32),
    (cg * lit + spec * 0.86 + glow * 1.05 : F32),
    (cb * lit + spec * 0.76 + glow * 0.25 : F32)
  }

# Green the light that has passed through a leaf. An opaque bounce stays as it is.
def beer_tint(+cr: F32, +cg: F32, +cb: F32, far: Vec3) -> Vec3:
  match far:
    case V3{rr, rg, rb}:
      V3{
        (rr * (0.45 + (cr * 0.8) : F32) : F32),
        (rg * (0.35 + (cg * 0.9) : F32) : F32),
        (rb * (0.25 + (cb * 0.55) : F32) : F32)
      }

def beer(leaf: Bool, +cr: F32, +cg: F32, +cb: F32, far: Vec3) -> Vec3:
  match leaf:
    case True{}:
      beer_tint(cr, cg, cb, far)
    case False{}:
      far

def shade_bounce(
  leaf: Bool, +cr: F32, +cg: F32, +cb: F32, lit: Vec3, far: Vec3, +w: F32
) -> Vec3:
  mix3(lit, beer(leaf, cr, cg, cb, far), w)

# Go fires a ray. Saw has already intersected it. Folding both into one def
# keeps the bounce recursive without a second function calling back.
# Two steps of n make one bounce, so trace starts at 6n: three hits, then sky.
# A leaf continues the ray through the blade. Anything else reflects.
type Step is Data:
  Go{ox: F32, oy: F32, oz: F32, dx: F32, dy: F32, dz: F32}
  Saw{hit: Hit, dx: F32, dy: F32, dz: F32}

def trace(+n: Nat, step: Step, +tree: Knot) -> Vec3:
  match n step:
    case 0n Go{ox, oy, oz, dx, dy, dz}:
      sky(dx, dy, dz)
    case 0n Saw{Miss{}, dx, dy, dz}:
      sky(dx, dy, dz)
    case 0n Saw{Hit{t, px, py, pz, nx, ny, nz, cr, cg, cb, refl, thru}, dx, dy, dz}:
      sky(dx, dy, dz)
    case 1n+p Go{ox, oy, oz, +dx, +dy, +dz}:
      trace(p, Saw{closest(tree, ox, oy, oz, dx, dy, dz), dx, dy, dz}, tree)
    case 1n+p Saw{Miss{}, dx, dy, dz}:
      sky(dx, dy, dz)
    case 1n+p Saw{Hit{t, +px, +py, +pz, +nx, +ny, +nz, +cr, +cg, +cb, refl, +thru}, +dx, +dy, +dz}:
      +leaf = (thru > 0.02 : F32)
      +eps = {0.02 : F32}
      +ox = pick_f(leaf, (px + (dx * 0.05) - (nx * 0.02) : F32), (px + (nx * eps) : F32))
      +oy = pick_f(leaf, (py + (dy * 0.05) - (ny * 0.02) : F32), (py + (ny * eps) : F32))
      +oz = pick_f(leaf, (pz + (dz * 0.05) - (nz * 0.02) : F32), (pz + (nz * eps) : F32))
      +nd = (dx * nx + dy * ny + dz * nz : F32)
      +k = (nd * 2.0 : F32)
      +rdx = pick_f(leaf, dx, (dx - (k * nx) : F32))
      +rdy = pick_f(leaf, dy, (dy - (k * ny) : F32))
      +rdz = pick_f(leaf, dz, (dz - (k * nz) : F32))
      shade_bounce(
        leaf, cr, cg, cb,
        surface(px, py, pz, nx, ny, nz, cr, cg, cb, dx, dy, dz, thru, tree),
        trace(p, Go{ox, oy, oz, rdx, rdy, rdz}, tree),
        pick_f(leaf, thru, refl))

# --- camera and pixels ----------------------------------------------------

# Right is cross(forward, world up). Up of the camera is cross(right, forward).
def cam_axes(
  +ex: F32, +ey: F32, +ez: F32, +fx: F32, +fy: F32, +fz: F32, +sc: F32, right: Vec3
) -> Cam:
  match right:
    case V3{+rx, +ry, +rz}:
      Cam{
        ex, ey, ez,
        fx, fy, fz,
        rx, ry, rz,
        (ry * fz - rz * fy : F32),
        (rz * fx - rx * fz : F32),
        (rx * fy - ry * fx : F32),
        sc
      }

def cam_from_fwd(+ex: F32, +ey: F32, +ez: F32, +sc: F32, fwd: Vec3) -> Cam:
  match fwd:
    case V3{+fx, +fy, +fz}:
      cam_axes(ex, ey, ez, fx, fy, fz, sc, norm3(F32.neg(fz), 0.0, fx))

# Look from the eye toward the target. World up is +Y.
def look_at(
  +ex: F32, +ey: F32, +ez: F32, +tx: F32, +ty: F32, +tz: F32, +sc: F32
) -> Cam:
  cam_from_fwd(ex, ey, ez, sc, norm3((tx - ex : F32), (ty - ey : F32), (tz - ez : F32)))

# yaw 0 looks down -Z. Positive yaw turns toward +X. Positive pitch looks up.
def player_cam(+yaw: F32, +pitch: F32, +x: F32, +y: F32, +z: F32) -> Cam:
  +p = F32.clamp(pitch, F32.neg(1.45), {1.45 : F32})
  +cp = F32.cos(p)
  +sp = F32.sin(p)
  look_at(
    x, y, z,
    (x + (F32.sin(yaw) * cp) : F32),
    (y + sp : F32),
    (z - (F32.cos(yaw) * cp) : F32),
    {0.44 : F32})

def shoot(ex: F32, ey: F32, ez: F32, dir: Vec3, tree: Knot) -> U32:
  match dir:
    case V3{dx, dy, dz}:
      pack(trace(6n, Go{ex, ey, ez, dx, dy, dz}, tree))

def aim(
  +x: U32, +y: U32, +side: F32,
  ex: F32, ey: F32, ez: F32, fx: F32, fy: F32, fz: F32,
  rx: F32, ry: F32, rz: F32, ux: F32, uy: F32, uz: F32, +sc: F32,
  tree: Knot
) -> U32:
  +u = ((U32.to_f32(x) + 0.5) / side - 0.5 : F32)
  +v = (0.5 - (U32.to_f32(y) + 0.5) / side : F32)
  +su = (u * (sc * 2.0) : F32)
  +sv = (v * (sc * 2.0) : F32)
  shoot(ex, ey, ez, norm3(
    (fx + rx * su + ux * sv : F32),
    (fy + ry * su + uy * sv : F32),
    (fz + rz * su + uz * sv : F32)), tree)

def pixel(+x: U32, +y: U32, +side: F32, cam: Cam, tree: Knot) -> U32:
  match cam:
    case Cam{ex, ey, ez, fx, fy, fz, rx, ry, rz, ux, uy, uz, sc}:
      aim(x, y, side, ex, ey, ez, fx, fy, fz, rx, ry, rz, ux, uy, uz, sc, tree)

# --- picture --------------------------------------------------------------

def zip_rows(a: Rows, b: Rows) -> Rows:
  match a b:
    case RNil{} RNil{}:
      RNil{}
    case RCons{lr, lt} RCons{rr, rt}:
      RCons{List.append(&2, U32, lr, rr), zip_rows(lt, rt)}
    case RNil{} RCons{row, rest}:
      RNil{}
    case RCons{row, rest} RNil{}:
      RNil{}

def cat_rows(a: Rows, b: Rows) -> Rows:
  match a:
    case RNil{}:
      b
    case RCons{row, rest}:
      RCons{row, cat_rows(rest, b)}

# The square at (x, y) with side s = 2^k. Forks four ways down to a pixel.
def block(+k: Nat, +x: U32, +y: U32, +s: U32, +side: F32, +cam: Cam, +tree: Knot) -> Rows:
  match k:
    case 0n:
      RCons{bytes3(pixel(x, y, side, cam, tree)), RNil{}}
    case 1n+p:
      +h = U32.shrn(s, 1n)
      +x2 = (x + h : U32)
      +y2 = (y + h : U32)
      a b c d = block(p, x, y, h, side, cam, tree) block(p, x2, y, h, side, cam, tree) block(p, x, y2, h, side, cam, tree) block(p, x2, y2, h, side, cam, tree)
      cat_rows(zip_rows(a, b), zip_rows(c, d))

def onto(xs: List<&2, U32>, acc: List<&2, U32>) -> List<&2, U32>:
  match xs:
    case Nil{}:
      acc
    case h <> t:
      onto(t, h <> acc)

def flatten(rows: Rows, acc: List<&2, U32>) -> List<&2, U32>:
  match rows:
    case RNil{}:
      acc
    case RCons{row, rest}:
      flatten(rest, onto(row, acc))

def render(depth: Nat, side: U32, f: F32, cam: Cam, tree: Knot) -> List<&2, U32>:
  List.reverse(&2, U32, flatten(block(depth, 0, 0, side, f, cam, tree), Nil{}))

# --- view -----------------------------------------------------------------
# The page asks for /f then five signed magnitudes:
# yaw and pitch are 4 digits of thousandths, x y z are 5.
# A sign byte of 1 means negative. The eye is the player.

type View is Data:
  View{yaw: F32, pitch: F32, x: F32, y: F32, z: F32}

def num_step(n: Nat, s: String, acc: U32) -> U32 & String:
  match n s:
    case 0n rest:
      (acc, rest)
    case 1n+p SCon{Chr{c}, t}:
      num_step(p, t, ((acc * 10 + (c - 48)) : U32))
    case _ rest:
      (acc, rest)

def thou_of(sign: U32, mag: U32) -> F32:
  +v = (U32.to_f32(mag) / 1000.0 : F32)
  pick_f(U32.is_eq(sign, 49), F32.neg(v), v)

# Standing on the ground, south of the spheres, looking slightly down.
def spawn_view() -> View:
  View{{0.0 : F32}, F32.neg(0.18), {0.0 : F32}, {0.8 : F32}, {4.2 : F32}}

def view_z(+yaw: F32, +pitch: F32, +x: F32, +y: F32, sign: U32, got: U32 & String) -> View:
  match got:
    case (mag, rest):
      View{yaw, pitch, x, y, thou_of(sign, mag)}

def view_z_sign(+yaw: F32, +pitch: F32, +x: F32, +y: F32, rest: String) -> View:
  match rest:
    case SCon{Chr{s}, t}:
      view_z(yaw, pitch, x, y, s, num_step(5n, t, 0))
    case _:
      spawn_view()

def view_y(+yaw: F32, +pitch: F32, +x: F32, sign: U32, got: U32 & String) -> View:
  match got:
    case (mag, rest):
      view_z_sign(yaw, pitch, x, thou_of(sign, mag), rest)

def view_y_sign(+yaw: F32, +pitch: F32, +x: F32, rest: String) -> View:
  match rest:
    case SCon{Chr{s}, t}:
      view_y(yaw, pitch, x, s, num_step(5n, t, 0))
    case _:
      spawn_view()

def view_x(+yaw: F32, +pitch: F32, sign: U32, got: U32 & String) -> View:
  match got:
    case (mag, rest):
      view_y_sign(yaw, pitch, thou_of(sign, mag), rest)

def view_x_sign(+yaw: F32, +pitch: F32, rest: String) -> View:
  match rest:
    case SCon{Chr{s}, t}:
      view_x(yaw, pitch, s, num_step(5n, t, 0))
    case _:
      spawn_view()

def view_pitch(+yaw: F32, sign: U32, got: U32 & String) -> View:
  match got:
    case (mag, rest):
      view_x_sign(yaw, thou_of(sign, mag), rest)

def view_pitch_sign(+yaw: F32, rest: String) -> View:
  match rest:
    case SCon{Chr{s}, t}:
      view_pitch(yaw, s, num_step(4n, t, 0))
    case _:
      spawn_view()

def view_yaw(sign: U32, got: U32 & String) -> View:
  match got:
    case (mag, rest):
      view_pitch_sign(thou_of(sign, mag), rest)

def view_of(sign: U32, s: String) -> View:
  view_yaw(sign, num_step(4n, s, 0))

def cam_of(v: View) -> Cam:
  match v:
    case View{yaw, pitch, x, y, z}:
      player_cam(yaw, pitch, x, y, z)

# --- http -----------------------------------------------------------------

def body_len(+side: U32) -> U32:
  (side * side * 3 : U32)

def prepend_str(s: String, acc: List<&2, U32>) -> List<&2, U32>:
  match s:
    case SNil{}:
      acc
    case SCon{Chr{c}, t}:
      prepend_str(t, c <> acc)

def str_bytes(s: String) -> List<&2, U32>:
  List.reverse(&2, U32, prepend_str(s, Nil{}))

def with_header(header: String, body: List<&2, U32>) -> List<&2, U32>:
  List.append(&2, U32, str_bytes(header), body)

def frame_header(side: U32) -> String:
  "HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\nCache-Control: no-store\r\nContent-Length: "
    ++ U32.show(body_len(side))
    ++ "\r\nConnection: close\r\n\r\n"

def text_header(kind: String, n: Nat) -> String:
  "HTTP/1.1 200 OK\r\nContent-Type: " ++ kind ++ "\r\nCache-Control: no-store\r\nContent-Length: "
    ++ Nat.show(n)
    ++ "\r\nConnection: close\r\n\r\n"

def not_found() -> String:
  "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"

def html_body(+side: U32) -> String:
  "<!doctype html><html><head><meta charset='utf-8'><title>Sphere tree</title><style>"
    ++ "html,body{margin:0;height:100%;background:#12141a;color:#e8e6e1;font:15px sans-serif;}"
    ++ "body{display:flex;flex-direction:column;align-items:center;justify-content:center;gap:14px;user-select:none;}"
    ++ "canvas{background:#000;cursor:crosshair;touch-action:none;}"
    ++ "p{margin:0;letter-spacing:.02em;opacity:.85;}"
    ++ "</style></head><body><canvas id='view' width='"
    ++ U32.show(side)
    ++ "' height='"
    ++ U32.show(side)
    ++ "'></canvas><p id='hud'>mouse looks, arrows turn and walk, click or hold to move, space jumps, a piano plays, the trees are in the wind</p><script>"
    ++ "const side = "
    ++ U32.show(side)
    ++ "; const canvas = document.getElementById('view');"
    ++ "const ctx = canvas.getContext('2d', {alpha:false});"
    ++ "const hud = document.getElementById('hud');"
    ++ "let yaw = 0; let pitch = -0.18; let x = 0; let y = 0.8; let z = 4.2; let vy = 0;"
    ++ "let held = 0; let owed = 0; let pressT = 0; let applied = 0;"
    ++ "let kLeft = 0; let kRight = 0; let kUp = 0; let kDown = 0;"
    ++ "let audio = null; let armed = 0; let pianoBus = null; let hammerBuf = null;"
    ++ "const eye = 0.8; const grav = 9.8; const walk = 3.6; const jump = 4.2;"
    ++ "function dig(n, w){const neg = n < 0; let v = Math.round(Math.abs(n) * 1000);"
    ++ "const max = w === 4 ? 9999 : 99999; if (v > max) v = max; const s = String(v);"
    ++ "const pad = w === 4 ? '0000' : '00000'; return (neg ? '1' : '0') + pad.slice(s.length) + s;}"
    ++ "function wrap(a){const t = Math.PI * 2; a = a % t; if (a > Math.PI) a -= t; if (a < -Math.PI) a += t; return a;}"
    ++ "function path(){yaw = wrap(yaw); if (pitch > 1.45) pitch = 1.45; if (pitch < -1.45) pitch = -1.45;"
    ++ "return '/f' + dig(yaw, 4) + dig(pitch, 4) + dig(x, 5) + dig(y, 5) + dig(z, 5);}"
    ++ "function separate(dx, dy, dz, min){const d = Math.hypot(dx, dy, dz); if (d >= min) return;"
    ++ "if (d < 0.0001){x += min; return;} const s = (min - d) / d;"
    ++ "x += dx * s; y += dy * s; z += dz * s; if (dy > d * 0.55 && vy < 0) vy = 0;}"
    ++ "function hitSphere(sx, sy, sz, sr){const y0 = y - 0.58; const y1 = y - 0.08;"
    ++ "const py = Math.max(y0, Math.min(y1, sy));"
    ++ "separate(x - sx, py - sy, z - sz, sr + 0.22);}"
    ++ "function hitTrunk(sx, sz){const feet = y - 0.80; const head = y + 0.14;"
    ++ "if (head < 0 || feet > 1.90) return; let dx = x - sx; let dz = z - sz;"
    ++ "const d = Math.hypot(dx, dz); const min = 0.97; if (d >= min) return;"
    ++ "if (d < 0.0001){x += min; return;} const s = (min - d) / d; x += dx * s; z += dz * s;}"
    ++ "function collide(){for (let n = 0; n < 4; n++){"
    ++ "hitSphere(-1.05, 0.50, 0.15, 0.50); hitSphere(0.15, 0.50, -0.35, 0.50);"
    ++ "hitSphere(1.25, 0.50, 0.25, 0.50); hitSphere(-0.35, 0.22, 1.05, 0.22);"
    ++ "hitSphere(0.85, 0.18, 1.20, 0.18);"
    ++ "hitTrunk(-1.90, -1.25); hitTrunk(2.55, -1.15); hitTrunk(-0.35, -3.20);"
    ++ "hitTrunk(-4.06, -2.87); hitTrunk(-3.99, 0.47); hitTrunk(-2.15, 2.40); hitTrunk(2.70, 1.75);}"
    ++ "if (y < eye){y = eye; if (vy < 0) vy = 0;}}"
    ++ "function step(dt){if (kRight) yaw += 1.8 * dt; if (kLeft) yaw -= 1.8 * dt;"
    ++ "let move = owed; owed = 0; if (held){move += dt; applied += dt;}"
    ++ "if (move > 0.3) move = 0.3; const sy = Math.sin(yaw); const cy = Math.cos(yaw);"
    ++ "if (move > 0){const cp = Math.cos(pitch); const sp = Math.sin(pitch);"
    ++ "x += walk * move * sy * cp; y += walk * move * sp; z -= walk * move * cy * cp;}"
    ++ "let slide = (kUp ? 1 : 0) - (kDown ? 1 : 0);"
    ++ "if (slide !== 0){x += walk * slide * dt * sy; z -= walk * slide * dt * cy;}"
    ++ "vy -= grav * dt; y += vy * dt; collide();"
    ++ "if (x > 80) x = 80; if (x < -80) x = -80; if (z > 80) z = 80; if (z < -80) z = -80;"
    ++ "if (y > 30){y = 30; if (vy > 0) vy = 0;}}"
    ++ "let prevX = 0; let prevY = 0; let havePos = 0;"
    ++ "function onLook(e){if (!havePos){prevX = e.clientX; prevY = e.clientY; havePos = 1; return;}"
    ++ "let mx = e.clientX - prevX; let my = e.clientY - prevY; prevX = e.clientX; prevY = e.clientY;"
    ++ "if (mx === 0 && my === 0){mx = Number(e.movementX) || 0; my = Number(e.movementY) || 0;}"
    ++ "if (mx === 0 && my === 0) return;"
    ++ "yaw += mx * 0.0032; pitch -= my * 0.0032;}"
    ++ "document.addEventListener('pointermove', onLook, true);"
    ++ "document.addEventListener('pointerdown', function(e){startPiano(); if (e.button !== 0) return;"
    ++ "held = 1; pressT = performance.now(); applied = 0;}, true);"
    ++ "window.addEventListener('pointerup', function(e){if (e.button !== 0 || !held) return;"
    ++ "let dur = (performance.now() - pressT) / 1000; let want = dur < 0.2 ? Math.max(dur, 0.12) : dur;"
    ++ "let extra = want - applied; if (extra > 0) owed += extra; held = 0;});"
    ++ "window.addEventListener('blur', function(){held = 0; kLeft = 0; kRight = 0; kUp = 0; kDown = 0;});"
    ++ "function arrowHeld(e, down){const c = e.code || ''; const k = e.key || '';"
    ++ "if (c === 'ArrowLeft' || k === 'ArrowLeft'){kLeft = down; return 1;}"
    ++ "if (c === 'ArrowRight' || k === 'ArrowRight'){kRight = down; return 1;}"
    ++ "if (c === 'ArrowUp' || k === 'ArrowUp'){kUp = down; return 1;}"
    ++ "if (c === 'ArrowDown' || k === 'ArrowDown'){kDown = down; return 1;}"
    ++ "return 0;}"
    ++ "window.addEventListener('keydown', function(e){startPiano(); if (arrowHeld(e, 1)){e.preventDefault(); return;}"
    ++ "if (e.code !== 'Space' && e.key !== ' ') return;"
    ++ "e.preventDefault(); if (y <= eye + 0.05 && vy <= 0.3) vy = jump;});"
    ++ "window.addEventListener('keyup', function(e){arrowHeld(e, 0);});"
    ++ "const song = ["
    ++ "[0.00, 36, 1.9, 0.20],[0.00, 43, 1.9, 0.12],[0.00, 52, 1.6, 0.10],[0.00, 55, 1.6, 0.10],[0.00, 59, 1.6, 0.09],"
    ++ "[0.20, 64, 0.8, 0.16],[0.75, 67, 0.7, 0.15],[1.30, 72, 0.9, 0.14],"
    ++ "[2.00, 45, 1.9, 0.20],[2.00, 52, 1.9, 0.11],[2.00, 57, 1.6, 0.10],[2.00, 60, 1.6, 0.10],[2.00, 64, 1.6, 0.09],"
    ++ "[2.20, 69, 0.8, 0.16],[2.80, 72, 0.7, 0.14],[3.35, 76, 0.8, 0.13],"
    ++ "[4.00, 41, 1.9, 0.20],[4.00, 48, 1.9, 0.11],[4.00, 53, 1.6, 0.10],[4.00, 57, 1.6, 0.10],[4.00, 60, 1.6, 0.09],"
    ++ "[4.20, 65, 0.8, 0.16],[4.85, 69, 0.8, 0.15],[5.40, 72, 0.8, 0.13],"
    ++ "[6.00, 43, 1.9, 0.22],[6.00, 50, 1.9, 0.11],[6.00, 55, 1.6, 0.10],[6.00, 59, 1.6, 0.10],[6.00, 62, 1.6, 0.09],"
    ++ "[6.15, 67, 0.7, 0.16],[6.70, 71, 0.7, 0.15],[7.25, 74, 0.7, 0.16]];"
    ++ "function tone(time, freq, dur, vel){"
    ++ "for (let i = 1; i <= 6; i++){const o = audio.createOscillator(); o.type = 'sine';"
    ++ "const stretch = 1 + 0.00025 * i * i; o.frequency.setValueAtTime(freq * i * stretch, time);"
    ++ "const g = audio.createGain(); const amp = vel * 0.55 / i; const life = dur * (1.15 - i * 0.12);"
    ++ "const end = time + Math.max(0.28, life);"
    ++ "g.gain.setValueAtTime(0.0001, time);"
    ++ "g.gain.exponentialRampToValueAtTime(amp, time + 0.012);"
    ++ "g.gain.exponentialRampToValueAtTime(amp * 0.32, time + 0.16);"
    ++ "g.gain.exponentialRampToValueAtTime(0.0001, end);"
    ++ "o.connect(g); g.connect(pianoBus); o.start(time); o.stop(end + 0.04);}"
    ++ "const src = audio.createBufferSource(); src.buffer = hammerBuf;"
    ++ "const bp = audio.createBiquadFilter(); bp.type = 'highpass'; bp.frequency.setValueAtTime(800 + freq * 0.4, time);"
    ++ "const hg = audio.createGain(); hg.gain.setValueAtTime(vel * 0.18, time);"
    ++ "hg.gain.exponentialRampToValueAtTime(0.0001, time + 0.04);"
    ++ "src.connect(bp); bp.connect(hg); hg.connect(pianoBus); src.start(time); src.stop(time + 0.05);}"
    ++ "function arm(when){const t0 = Math.max(when, audio.currentTime + 0.03);"
    ++ "for (let i = 0; i < song.length; i++){const n = song[i];"
    ++ "tone(t0 + n[0], 440 * Math.pow(2, (n[1] - 69) / 12), n[2], n[3]);}"
    ++ "const wait = (t0 + 8 - audio.currentTime - 0.4) * 1000;"
    ++ "setTimeout(function(){ arm(t0 + 8); }, Math.max(40, wait));}"
    ++ "function buildPiano(){const AC = window.AudioContext || window.webkitAudioContext; if (!AC) return;"
    ++ "audio = new AC(); pianoBus = audio.createGain(); pianoBus.gain.value = 1;"
    ++ "const nlen = Math.floor(audio.sampleRate * 0.08); hammerBuf = audio.createBuffer(1, nlen, audio.sampleRate);"
    ++ "const nd = hammerBuf.getChannelData(0); for (let i = 0; i < nlen; i++) nd[i] = Math.random() * 2 - 1;"
    ++ "const hallLen = Math.floor(audio.sampleRate * 1.4); const impulse = audio.createBuffer(2, hallLen, audio.sampleRate);"
    ++ "for (let ch = 0; ch < 2; ch++){const d = impulse.getChannelData(ch);"
    ++ "for (let i = 0; i < hallLen; i++) d[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / hallLen, 2.6);}"
    ++ "const hall = audio.createConvolver(); hall.buffer = impulse;"
    ++ "const shape = audio.createBiquadFilter(); shape.type = 'lowpass'; shape.frequency.value = 2800;"
    ++ "const dry = audio.createGain(); dry.gain.value = 0.82;"
    ++ "const wet = audio.createGain(); wet.gain.value = 0.30;"
    ++ "const master = audio.createGain(); master.gain.value = 0.42;"
    ++ "pianoBus.connect(shape); shape.connect(dry); dry.connect(master); shape.connect(hall); hall.connect(wet); wet.connect(master);"
    ++ "const meter = audio.createAnalyser(); meter.fftSize = 1024; master.connect(meter); meter.connect(audio.destination);"
    ++ "window.pianoCtx = audio; window.pianoLevel = function(){const a = new Float32Array(meter.fftSize);"
    ++ "meter.getFloatTimeDomainData(a); let s = 0; for (let i = 0; i < a.length; i++) s += a[i] * a[i];"
    ++ "return Math.sqrt(s / a.length);};}"
    ++ "function startPiano(){try{if (!audio) buildPiano(); if (!audio) return;"
    ++ "const begin = function(){if (armed || audio.state !== 'running') return; armed = 1; arm(audio.currentTime + 0.06);};"
    ++ "if (audio.state === 'running') begin(); else audio.resume().then(begin);} catch (err) {}}"
    ++ "const img = ctx.createImageData(side, side);"
    ++ "let frames = 0; let t0 = performance.now(); let last = t0;"
    ++ "async function loop(){for(;;){"
    ++ "const now = performance.now(); let acc = now - last; last = now; if (acc > 250) acc = 250;"
    ++ "while (acc > 0){const ms = acc > 50 ? 50 : acc; step(ms / 1000); acc -= ms;}"
    ++ "let buf; try { const res = await fetch(path(), {cache:'no-store'}); buf = new Uint8Array(await res.arrayBuffer()); }"
    ++ "catch(e){ await new Promise(function(r){ setTimeout(r, 200); }); continue; }"
    ++ "if (buf.length !== side*side*3) continue;"
    ++ "const d = img.data; let j = 0;"
    ++ "for (let i = 0; i < buf.length; i += 3){ d[j++] = buf[i]; d[j++] = buf[i+1]; d[j++] = buf[i+2]; d[j++] = 255; }"
    ++ "ctx.putImageData(img, 0, 0); frames++;"
    ++ "const t = performance.now();"
    ++ "if (t - t0 >= 500){ const fps = (frames * 1000 / (t - t0)).toFixed(1);"
    ++ "hud.textContent = fps + ' fps  -  mouse looks, arrows turn and walk, click or hold to move, space jumps, a piano plays, the trees are in the wind';"
    ++ "frames = 0; t0 = t; } } }"
    ++ "startPiano(); loop();</script></body></html>"

def page_of(+side: U32) -> String:
  +body = html_body(side)
  text_header("text/html; charset=utf-8", String.length(body)) ++ body

def page(size: Size) -> String:
  match size:
    case Size{depth, side, f}:
      page_of(side)

# A sent socket is closed, then the accept loop continues with the wind it is given.
def apply_wind(step: Wind -> IO(Unit), +wind: Wind) -> IO(Unit):
  step(wind)

def next_go(next: Listener -> (Wind -> IO(Unit)), listener: Listener, +wind: Wind) -> IO(Unit):
  apply_wind(next(listener), wind)

def sent_then(
  sent: Socket & Result<&1, &1, (U32 & String) & List<&2, U32>, Unit>,
  listener: Listener, next: Listener -> (Wind -> IO(Unit)), +wind: Wind
) -> IO(Unit):
  match sent:
    case (sock, Done{v}):
      do IO<Unit>:
        Unit <- Socket.close(sock)
        next_go(next, listener, wind)
    case (sock, Fail{err}):
      do IO<Unit>:
        Unit <- Socket.close(sock)
        next_go(next, listener, wind)

def send_text(
  listener: Listener, sock: Socket, text: String, next: Listener -> (Wind -> IO(Unit)), +wind: Wind
) -> IO(Unit):
  do IO<Unit>:
    sent : Socket & Result<&1, &1, (U32 & String) & List<&2, U32>, Unit> <- TCP.send(sock, text)
    sent_then(sent, listener, next, wind)

def send_rendered(
  depth: Nat, +side: U32, f: F32,
  listener: Listener, sock: Socket, view: View, next: Listener -> (Wind -> IO(Unit)),
  +wind: Wind
) -> IO(Unit):
  do IO<Unit>:
    now : Nat <- IO.now()
    body : List<&2, U32> = render(depth, side, f, cam_of(view), grown(wind))
    sent : Socket & Result<&1, &1, (U32 & String) & List<&2, U32>, Unit> <- TCP.send_bytes(sock, with_header(frame_header(side), body))
    sent_then(sent, listener, next, gust(wind, F32.from_nat(now)))

def send_frame(
  size: Size, listener: Listener, sock: Socket, view: View, next: Listener -> (Wind -> IO(Unit)), +wind: Wind
) -> IO(Unit):
  match size:
    case Size{depth, +side, f}:
      send_rendered(depth, side, f, listener, sock, view, next, wind)

def route(
  size: Size, path: String, listener: Listener, sock: Socket, next: Listener -> (Wind -> IO(Unit)), +wind: Wind
) -> IO(Unit):
  match path:
    case SCon{Chr{47}, SCon{Chr{102}, SCon{Chr{48}, rest}}}:
      send_frame(size, listener, sock, view_of(48, rest), next, wind)
    case SCon{Chr{47}, SCon{Chr{102}, SCon{Chr{49}, rest}}}:
      send_frame(size, listener, sock, view_of(49, rest), next, wind)
    case SCon{Chr{47}, SCon{Chr{32}, _}}:
      send_text(listener, sock, page(size), next, wind)
    case _:
      send_text(listener, sock, not_found(), next, wind)

def got_req(
  size: Size, listener: Listener, got: Socket & Result<&1, &1, U32 & String, Maybe<&1, String>>,
  next: Listener -> (Wind -> IO(Unit)), +wind: Wind
) -> IO(Unit):
  match got:
    case (sock, Done{Some{text}}):
      route(size, String.drop(text, 4n), listener, sock, next, wind)
    case (sock, Done{None{}}):
      do IO<Unit>:
        Unit <- Socket.close(sock)
        next_go(next, listener, wind)
    case (sock, Fail{err}):
      do IO<Unit>:
        Unit <- Socket.close(sock)
        next_go(next, listener, wind)

def read_one(
  size: Size, listener: Listener, sock: Socket, next: Listener -> (Wind -> IO(Unit)), +wind: Wind
) -> IO(Unit):
  do IO<Unit>:
    got : Socket & Result<&1, &1, U32 & String, Maybe<&1, String>> <- TCP.recv(sock, 8192)
    got_req(size, listener, got, next, wind)

def accepted(
  size: Size, got: Listener & Result<&1, &1, U32 & String, Socket>, next: Listener -> (Wind -> IO(Unit)), +wind: Wind
) -> IO(Unit):
  match got:
    case (listener, Done{sock}):
      read_one(size, listener, sock, next, wind)
    case (listener, Fail{err}):
      do IO<Unit>:
        IO.print("accept ended")
        Listener.close(listener)

def accept_one(
  size: Size, listener: Listener, next: Listener -> (Wind -> IO(Unit)), +wind: Wind
) -> IO(Unit):
  do IO<Unit>:
    got : Listener & Result<&1, &1, U32 & String, Socket> <- TCP.accept(listener)
    accepted(size, got, next, wind)

def serve(fuel: Nat, +size: Size, listener: Listener, +wind: Wind) -> IO(Unit):
  match fuel:
    case 0n:
      do IO<Unit>:
        IO.print("stopping")
        Listener.close(listener)
    case 1n+left:
      accept_one(size, listener, l => w => serve(left, size, l, w), wind)

def side_of(size: Size) -> U32:
  match size:
    case Size{depth, side, f}:
      side

def listen(+size: Size) -> IO(Unit):
  do IO<Unit>:
    IO.print("raising the tree in the wind")
    now : Nat <- IO.now()
    wind : Wind = wind_new(F32.from_nat(now))
    IO.print("ray tracer at http://127.0.0.1:8080/  side " ++ U32.show(side_of(size)))
    listener : Listener <- IO.try(Listener, TCP.listen("127.0.0.1", 8080))
    serve(4294967295n, size, listener, wind)

def run(picked: Choice) -> IO(Unit):
  match picked:
    case Reject{}:
      do IO<Unit>:
        IO.print_err("side must be a power of two from 1 to 4096, for example 128")
        IO.exit(1)
    case Use{size}:
      listen(size)

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    run(size_args(args))
