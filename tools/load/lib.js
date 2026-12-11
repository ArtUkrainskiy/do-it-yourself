// Shared helpers for the stage 2 load scripts (k6). See docs/stage2.md.
//
// The runner starts k6 twice: PHASE=warmup (not measured) and PHASE=measure (steps). Environment:
//   BASE_URL     the service
//   SAMPLES      samples.json of the dataset (tools/data/samples.py)
//   RATES        requests per second of the steps, "100,200,400"
//   STEP         duration of a step, "60s"
//   WARMUP       "60s@50": duration and rate of the warm-up
//   OUT          where handleSummary writes summary.json
//   MAX_VUS      requests in flight at most (50); TIMEOUT per request (10s)
import http from "k6/http";
import { SharedArray } from "k6/data";

export const BASE = __ENV.BASE_URL || "http://localhost:8080";
// SharedArray: the file is read and parsed ONCE for all VUs (code outside the callback runs in every VU — with
// hundreds of VUs a parsed copy each eats the memory of the machine).
const FILE = __ENV.SAMPLES || "/data/samples.json";
export const samples = {};
for (const k of ["authors", "readers", "tags", "posts", "countries"])
  samples[k] = new SharedArray(k, () => JSON.parse(open(FILE))[k] || []);

export const pick = (arr) => arr[Math.floor(Math.random() * arr.length)];

// Weighted choice of an action: mix = { name: weight }.
export function chooser(mix) {
  const names = Object.keys(mix), cum = [];
  let acc = 0;
  for (const n of names) { acc += mix[n]; cum.push(acc); }
  return () => { const r = Math.random() * acc; for (let i = 0; i < cum.length; i++) if (r < cum[i]) return names[i]; return names[names.length - 1]; };
}

// At most this many requests in flight. When the service is slower than the rate, k6 does not start more: it
// counts dropped iterations — that is the overload signal, and the machine stays alive.
const MAX_VUS = +(__ENV.MAX_VUS || 50);
const TIMEOUT = __ENV.TIMEOUT || "10s";

function seconds(d) { const m = /^(\d+)(s|m)$/.exec(d); return m ? +m[1] * (m[2] === "m" ? 60 : 1) : 60; }

// Scenarios: one constant-arrival-rate scenario per step, one after another; tagged with the step.
// The dummy thresholds make k6 keep per-step, per-action sub-metrics in the summary.
export function options(actions) {
  const scenarios = {}, thresholds = {};
  if ((__ENV.PHASE || "measure") === "warmup") {
    const [dur, rate] = (__ENV.WARMUP || "60s@50").split("@");
    scenarios.warmup = { executor: "constant-arrival-rate", rate: +rate, timeUnit: "1s", duration: dur,
                         preAllocatedVUs: Math.min(+rate, 50), maxVUs: MAX_VUS, gracefulStop: "10s", tags: { step: "warmup" } };
    return { scenarios, discardResponseBodies: false, summaryTrendStats: ["p(50)", "p(95)", "p(99)", "max"] };
  }
  const rates = (__ENV.RATES || "50,100,200").split(",").map(Number), step = __ENV.STEP || "60s";
  let start = 0;
  rates.forEach((rate, i) => {
    const name = `s${i + 1}_${rate}rps`;
    scenarios[name] = { executor: "constant-arrival-rate", rate, timeUnit: "1s", duration: step, startTime: `${start}s`,
                        preAllocatedVUs: Math.min(rate, 100), maxVUs: MAX_VUS, gracefulStop: "10s", tags: { step: name } };
    start += seconds(step);
    thresholds[`http_req_duration{step:${name}}`] = ["max>=0"];
    thresholds[`http_req_failed{step:${name}}`] = ["rate>=0"];
    thresholds[`dropped_iterations{scenario:${name}}`] = ["count>=0"];
    thresholds[`iterations{scenario:${name}}`] = ["count>=0"];
    thresholds[`http_reqs{step:${name}}`] = ["count>=0"];
    for (const a of actions) {
      thresholds[`http_req_duration{step:${name},action:${a}}`] = ["max>=0"];
      thresholds[`http_req_failed{step:${name},action:${a}}`] = ["rate>=0"];
    }
  });
  return { scenarios, thresholds, summaryTrendStats: ["p(50)", "p(95)", "p(99)", "max", "count"] };
}

export function get(path, action, params = {}) {
  return http.get(BASE + path, Object.assign({ tags: { action }, timeout: TIMEOUT }, params));
}
export function post(path, body, action, headers = {}) {
  return http.post(BASE + path, JSON.stringify(body), { headers: Object.assign({ "Content-Type": "application/json" }, headers),
                                                         tags: { action }, timeout: TIMEOUT });
}

export function handleSummary(data) {
  return { [(__ENV.OUT || "/out") + `/k6-${__ENV.PHASE || "measure"}.json`]: JSON.stringify(data) };
}
