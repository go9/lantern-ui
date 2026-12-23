// The marble of agent_avatar.
import { calm } from "./parts.js"

// A glass sphere with colored glass balls that swirl inside. For each pixel a ray bends into the
// sphere, once per color channel so that edges fringe. A ball takes from the light the colors it
// does not have, more where it is thicker. Then the ray leaves into a bright studio.
const FRAGMENT = `
precision highp float;
uniform vec2 u_res;
uniform float u_time;
uniform float u_seed;
uniform vec3 u_bg;
uniform vec3 u_c0;
uniform vec3 u_c1;
uniform vec3 u_c2;
uniform vec3 u_c3;
const int N = 16;
const float CAM = 5.0;
const float FILL = 0.94;
float rnd(float n) { return fract(sin(n * 127.1 + u_seed * 311.7) * 43758.5453); }
vec3 palette(float k) {
  return k < 0.3 ? u_c0 : k < 0.55 ? u_c1 : k < 0.8 ? u_c2 : u_c3;
}
vec3 env(vec3 d) {
  vec3 c = mix(u_bg * 0.86, vec3(1.0), smoothstep(-0.7, 0.75, d.y) * 0.75);
  float box = smoothstep(0.5, 0.0, length((d.xy - vec2(-0.45, 0.62)) * vec2(1.0, 1.7)));
  return c + vec3(box) * 0.35;
}
vec4 ball(float i, float t) {
  float r = mix(0.08, 0.3, pow(rnd(i * 1.7), 1.5));
  float reach = (0.96 - r) * pow(rnd(i * 2.3), 0.45);
  float el = (rnd(i * 3.1) * 2.0 - 1.0) * 1.3;
  float az = rnd(i * 4.7) * 6.2832 + t * (0.25 + 0.45 * (1.0 - reach));
  vec3 c = reach * vec3(cos(el) * cos(az), sin(el) * 0.9, cos(el) * sin(az));
  float tilt = -0.45;
  c.yz = vec2(c.y * cos(tilt) - c.z * sin(tilt), c.y * sin(tilt) + c.z * cos(tilt));
  return vec4(c, r);
}
vec3 trace(vec3 ro, vec3 rd, float t) {
  vec3 T = vec3(1.0);
  vec3 rim = vec3(0.0);
  vec3 glow = vec3(0.0);
  for (int k = 0; k < N; k++) {
    float i = float(k);
    vec4 b = ball(i, t);
    vec3 v = b.xyz - ro;
    float tca = dot(v, rd);
    if (tca < 0.0) continue;
    float d = sqrt(max(dot(v, v) - tca * tca, 0.0));
    float soft = 0.003 + 0.03 * max(0.0, -b.z - 0.35);
    if (d > b.w + soft) continue;
    float cov = smoothstep(b.w + soft, b.w - soft, d);
    vec3 col = palette(rnd(i * 5.3));
    float chord = 2.0 * sqrt(max(b.w * b.w - d * d, 0.0));
    vec3 absorb = pow(max(col, vec3(0.03)), vec3(2.0 * chord / (0.3 + b.w)));
    T *= mix(vec3(1.0), absorb, cov);
    glow += col * (1.0 - absorb) * 0.32 * cov;
    float edge = exp(-pow((b.w - d) / (0.035 * b.w + soft + 0.0015), 2.0));
    rim += mix(col, vec3(1.0), 0.7) * edge * 0.18 * cov;
    vec3 q = ro + rd * (tca - sqrt(max(b.w * b.w - d * d, 0.0)));
    vec3 nb = normalize(q - b.xyz);
    float fb = pow(1.0 - abs(dot(nb, -rd)), 3.0);
    vec3 Lb = normalize(vec3(-0.5, 0.65, 0.6));
    rim += (env(reflect(rd, nb)) * fb * 0.32 + vec3(pow(max(dot(reflect(rd, nb), Lb), 0.0), 70.0)) * 0.45) * cov * T;
  }
  float tb = -dot(ro, rd) + sqrt(max(dot(ro, rd) * dot(ro, rd) - dot(ro, ro) + 1.0, 0.0));
  vec3 pb = ro + rd * tb;
  vec3 out_ = refract(rd, -normalize(pb), 1.8);
  if (dot(out_, out_) < 0.5) out_ = reflect(rd, -normalize(pb));
  vec3 behind = mix(u_bg, env(out_), 0.45);
  return behind * T + glow * T + rim;
}
void main() {
  vec2 uv = (gl_FragCoord.xy - 0.5 * u_res) / (0.5 * u_res.y);
  float screenR = CAM / sqrt(CAM * CAM - 1.0);
  vec2 p = uv * (screenR / FILL);
  float px = 2.0 / u_res.y * (screenR / FILL);
  float alpha = smoothstep(screenR + px, screenR - px, length(p));
  if (alpha <= 0.0) { gl_FragColor = vec4(0.0); return; }
  vec3 ro = vec3(0.0, 0.0, CAM);
  vec2 pc = p * min(1.0, screenR * 0.999 / max(length(p), 1e-5));
  vec3 rd = normalize(vec3(pc, 0.0) - ro);
  float b = dot(ro, rd);
  float th = -b - sqrt(max(b * b - dot(ro, ro) + 1.0, 0.0));
  vec3 p1 = ro + rd * th;
  vec3 n = normalize(p1);
  float facing = max(dot(-rd, n), 0.0);
  vec3 col;
  vec3 rR = refract(rd, n, 1.0 / 1.77);
  vec3 rG = refract(rd, n, 1.0 / 1.8);
  vec3 rB = refract(rd, n, 1.0 / 1.83);
  col.r = trace(p1, rR, u_time).r;
  col.g = trace(p1, rG, u_time).g;
  col.b = trace(p1, rB, u_time).b;
  vec3 refl = env(reflect(rd, n));
  float fres = 0.04 + 0.96 * pow(1.0 - facing, 5.0);
  col = mix(col, refl, fres);
  col += vec3(1.0) * pow(1.0 - facing, 4.0) * 0.55;
  vec3 L = normalize(vec3(-0.5, 0.65, 0.6));
  col += vec3(1.0) * pow(max(dot(reflect(rd, n), L), 0.0), 220.0) * 0.6;
  gl_FragColor = vec4(clamp(col, 0.0, 1.0) * alpha, alpha);
}
`
const VERTEX = "attribute vec2 a_pos; void main() { gl_Position = vec4(a_pos, 0.0, 1.0); }"

// One hidden WebGL canvas draws every marble and copies it to its own canvas: browsers allow only
// about 16 WebGL contexts on a page. `null` until the first marble, `false` without WebGL.
let renderer = null

const start = () => {
  const canvas = document.createElement("canvas")
  const gl = canvas.getContext("webgl", { premultipliedAlpha: true, preserveDrawingBuffer: true, antialias: false })
  if (!gl) return false
  const program = gl.createProgram()
  for (const [type, source] of [[gl.VERTEX_SHADER, VERTEX], [gl.FRAGMENT_SHADER, FRAGMENT]]) {
    const shader = gl.createShader(type)
    gl.shaderSource(shader, source)
    gl.compileShader(shader)
    gl.attachShader(program, shader)
  }
  gl.linkProgram(program)
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) return false
  gl.useProgram(program)
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer())
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW)
  const position = gl.getAttribLocation(program, "a_pos")
  gl.enableVertexAttribArray(position)
  gl.vertexAttribPointer(position, 2, gl.FLOAT, false, 0, 0)
  const at = (name) => gl.getUniformLocation(program, name)

  return ({ canvas: target, seed, colors, time }) => {
    const size = target.width
    if (Math.min(canvas.width, canvas.height) < size) canvas.width = canvas.height = size
    gl.viewport(0, 0, size, size)
    gl.clearColor(0, 0, 0, 0)
    gl.clear(gl.COLOR_BUFFER_BIT)
    gl.uniform2f(at("u_res"), size, size)
    gl.uniform1f(at("u_time"), time)
    gl.uniform1f(at("u_seed"), seed)
    ;["u_bg", "u_c0", "u_c1", "u_c2", "u_c3"].forEach((name, i) => gl.uniform3fv(at(name), colors.slice(i * 3, i * 3 + 3)))
    gl.drawArrays(gl.TRIANGLES, 0, 3)
    const context = target.getContext("2d")
    context.clearRect(0, 0, size, size)
    context.drawImage(canvas, 0, canvas.height - size, size, size, 0, 0, size, size)
    target.className = "drawn"
  }
}

// The browser pauses animation frames while the tab is hidden.
const marbles = new Set()
let frame = 0
let last = 0
const tick = (now) => {
  const passed = Math.min((now - last) / 1000, 0.1)
  last = now
  for (const marble of marbles) {
    marble.time += passed * marble.speed
    if (marble.visible && (marble.speed || marble.dirty)) renderer(marble)
    marble.dirty = false
  }
  frame = marbles.size && requestAnimationFrame(tick)
}

export const LanternAgentAvatar = {
  mounted() {
    renderer ??= start()
    if (!renderer) return
    const canvas = this.el.querySelector("canvas")
    this.marble = { canvas, visible: false }
    this.updated()
    this.marble.time = this.marble.seed * 40
    this.observer = new IntersectionObserver(([entry]) => {
      this.marble.visible = entry.isIntersecting
      this.updated()
    })
    this.observer.observe(canvas)
    marbles.add(this.marble)
    frame ||= requestAnimationFrame(tick)
  },
  updated() {
    if (!this.marble) return
    const { seed, colors, state } = this.el.dataset
    const { canvas } = this.marble
    // It has no size in a closed dialog.
    const size = Math.round(this.el.offsetWidth * Math.min(window.devicePixelRatio || 1, 2))
    if (size && size !== canvas.width) canvas.width = canvas.height = size
    Object.assign(this.marble, {
      seed: Number(seed),
      colors: colors.split(" ").map(Number),
      speed: calm() ? 0 : state === "working" ? 3.2 : 1,
      dirty: true,
    })
  },
  destroyed() {
    this.observer?.disconnect()
    marbles.delete(this.marble)
  },
}
