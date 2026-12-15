// ./poly reproduce incidents/03: a few people open their feeds; how long does each kind of reader wait?
// MODE=check (the last step of ./poly check): Monday morning, with limits.
import http from "k6/http";
import exec from "k6/execution";

const CHECK = __ENV.MODE === "check", BASE = __ENV.BASE_URL, LIMIT = 200;
const KINDS = {      // the share of the feeds, the readers, and what they are
  ordinary: [0.35, 10001, 14800, "follows 50 authors"],
  heavy: [0.05, 5001, 5020, "follows 3,000 authors"],
  silent: [0.35, 6001, 6200, "follows 3 authors who no longer write"],
  newcomer: [0.25, 7001, 7999, "follows nobody yet"],
};
const thresholds = {
  http_req_failed: [CHECK ? "rate==0" : "rate>=0"],
  "http_reqs{scenario:feeds}": ["count>=0"], "http_reqs{scenario:profiles}": ["count>=0"],
  dropped_iterations: [CHECK ? "count<10" : "count>=0"],
};
for (const k of [...Object.keys(KINDS), "profile"]) thresholds[`http_req_duration{kind:${k}}`] = [CHECK ? `p(95)<${LIMIT}` : "p(95)>=0"];
const at = (rate, exec) => ({ executor: "constant-arrival-rate", exec, rate, timeUnit: "1s", duration: CHECK ? "15s" : "30s", preAllocatedVUs: CHECK ? 20 : 8, maxVUs: CHECK ? 20 : 8 });
export const options = {
  thresholds, summaryTrendStats: ["med", "p(95)", "max"], setupTimeout: "60s",
  scenarios: { feeds: at(CHECK ? 40 : 1, "feed"), profiles: at(CHECK ? 20 : 1, "profile") },
};

const someone = (from, to) => { const i = from + Math.floor(Math.random() * (to - from + 1)); return `${i % 10 ? "user_" : "User_"}${i}`; };
const open = (path, viewer, kind) => http.get(BASE + path, { headers: { "X-Viewer": viewer }, tags: { kind, name: kind }, timeout: "10s" });

export function setup() { for (const k in KINDS) open("/feed", someone(KINDS[k][1], KINDS[k][2]), "warmup"); }
export function feed() {
  let r = Math.random(), kind = Object.keys(KINDS)[exec.scenario.iterationInTest % 4];      // reproduce: all kinds in turn
  if (CHECK) for (const k in KINDS) { if (r < KINDS[k][0]) { kind = k; break; } r -= KINDS[k][0]; }
  open("/feed", someone(KINDS[kind][1], KINDS[kind][2]), kind);
}
export function profile() { open(`/users/${someone(1, 4000)}`, "user_1", "profile"); }

export function handleSummary(data) {
  const ms = (v) => (!v ? "-" : `${Math.round(v)} ms`).padStart(10);
  let out = `${"".padEnd(52)}${"median".padStart(10)}${"95%".padStart(10)}${"slowest".padStart(10)}\n`;
  for (const [k, what] of [...Object.entries(KINDS).map(([k, v]) => [k, `feed: ${k}, ${v[3]}`]), ["profile", "a profile"]]) {
    const m = data.metrics[`http_req_duration{kind:${k}}`], v = m ? m.values : {};
    out += `${what.padEnd(52)}${ms(v.med)}${ms(v["p(95)"])}${ms(v.max)}${CHECK ? (v["p(95)"] < LIMIT ? "   ok" : "   TOO SLOW") : ""}\n`;
  }
  const f = data.metrics.http_req_failed, n = data.metrics.http_reqs.values.count, d = data.metrics.dropped_iterations;
  const dropped = d ? d.values.count : 0;
  out += `${n} requests, ${Math.round(f.values.rate * n)} answered with an error${dropped ? `; ${dropped} more were not sent: all ${CHECK ? 40 : 16} people were still waiting` : ""}\n`;
  return { stdout: out };
}
