// ./poly reproduce incidents/01: the app as its users see it, before, during and after a slow push gateway.
// 12 requests a second: mostly reading, a third of them likes and comments.
import http from "k6/http";
import { sleep } from "k6";
import { Trend, Counter } from "k6/metrics";

const BASE = __ENV.BASE_URL, PUSH = __ENV.PUSH_BASE, SLOW_MS = +(__ENV.SLOW_MS || 6000);
const PHASES = [["normal", 10], ["gateway slow", 20], ["normal again", 15]];      // name, seconds
const ACTIONS = ["open a profile", "open a post", "like", "comment"];
const TOTAL = PHASES.reduce((s, p) => s + p[1], 0);
const took = new Trend("took"), bad = new Counter("bad");

const thresholds = {};
for (const [p] of PHASES) for (const a of ACTIONS) {
  thresholds[`took{phase:${p},action:${a}}`] = ["max>=0"];
  thresholds[`bad{phase:${p},action:${a}}`] = ["count>=0"];
}
export const options = {
  thresholds, summaryTrendStats: ["count", "med", "max"],
  scenarios: {
    people: { executor: "constant-arrival-rate", rate: 12, timeUnit: "1s", duration: `${TOTAL}s`, preAllocatedVUs: 50, maxVUs: 50, gracefulStop: "12s" },
    gateway: { executor: "shared-iterations", vus: 1, iterations: 1, exec: "gateway", maxDuration: `${TOTAL + 5}s` },
  },
};

const mode = (m) => http.put(`${PUSH}/_mock/mode`, JSON.stringify(m));
export function setup() {
  mode({});
  const posts = [];
  for (let i = 1; i <= 20; i++) for (const p of http.get(`${BASE}/users/user_${i}/posts`).json("items")) posts.push(p.id);
  return { t0: Date.now(), posts };
}
export function teardown() { mode({}); }

function phase(t0) {
  let s = (Date.now() - t0) / 1000;
  for (const [name, len] of PHASES) { if (s < len) return name; s -= len; }
  return PHASES[PHASES.length - 1][0];
}

export function gateway(d) {
  let last = "";
  while ((Date.now() - d.t0) / 1000 < TOTAL) {
    const p = phase(d.t0);
    if (p !== last) { mode(p === "gateway slow" ? { delay_ms: SLOW_MS } : {}); last = p; }
    sleep(0.2);
  }
}
const rnd = (n) => 1 + Math.floor(Math.random() * n);
export default function (d) {
  const r = Math.random(), tags = { phase: phase(d.t0), action: r < 0.4 ? ACTIONS[0] : r < 0.67 ? ACTIONS[1] : r < 0.95 ? ACTIONS[2] : ACTIONS[3] };
  const who = { headers: { "X-Viewer": `user_${rnd(1000)}` }, timeout: "10s" };
  let res;
  if (tags.action === ACTIONS[0]) res = http.get(`${BASE}/users/user_${rnd(1000)}`, who);
  else {
    const post = `${BASE}/posts/${d.posts[rnd(d.posts.length) - 1]}`;
    if (tags.action === ACTIONS[1]) res = http.get(post, who);
    else if (tags.action === ACTIONS[2]) res = http.post(`${post}/likes`, "{}", who);
    else res = http.post(`${post}/comments`, JSON.stringify({ text: "nice" }), who);
  }
  took.add(res.timings.duration, tags);
  bad.add(res.status >= 200 && res.status < 300 ? 0 : 1, tags);
}

export function handleSummary(data) {
  const v = (m, p, a) => (data.metrics[`${m}{phase:${p},action:${a}}`] || { values: {} }).values;
  const pad = (x, n) => String(x).padStart(n);
  let out = `${"".padEnd(16)}${PHASES.map(([p]) => pad(p, 28)).join("")}\n${"".padEnd(16)}${PHASES.map(() => pad("median", 12) + pad("max", 9) + pad("failed", 7)).join("")}\n`;
  for (const a of ACTIONS)
    out += a.padEnd(16) + PHASES.map(([p]) => {
      const t = v("took", p, a), n = t.count || 0;
      return n ? pad(`${Math.round(t.med)} ms`, 12) + pad(`${Math.round(t.max)} ms`, 9) + pad(`${v("bad", p, a).count || 0}/${n}`, 7) : pad("-", 28);
    }).join("") + "\n";
  const drop = data.metrics.dropped_iterations ? data.metrics.dropped_iterations.values.count : 0;
  if (drop) out += `\n${drop} more requests were never sent: all 50 people were already waiting for an answer.\n`;
  return { stdout: out };
}
