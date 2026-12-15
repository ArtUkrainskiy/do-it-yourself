// Shared helpers for the stage 2 load scripts (k6). 
//
// The runner starts k6 twice: PHASE=warmup (not measured) and PHASE=measure (steps). Environment:
//   BASE_URL     the service
//   SAMPLES      samples.json of the dataset (tools/data/samples.py)
//   RATES        requests per second of the steps, "100,200,400"
//   STEP         duration of a step, "60s"
//   WARMUP       "60s@50": duration and rate of the warm-up
//   OUT          where handleSummary writes summary.json
//   MAX_VUS      requests in flight at most (50); TIMEOUT per request (10s)
//   LOAD_SEED    seed of Math.random in every VU (1). The mix and the key distribution repeat run after run; the exact
//                sequence does not (which VU takes an iteration depends on how fast the service answers)
//   T0           the import's T0: "the last 30 days" in a query means the data's last 30 days, not the calendar's
//
// One iteration = ONE HTTP request: k6's constant-arrival-rate counts iterations, so a step "40rps" is 40
// requests per second only if no iteration makes two. Scrolling (the next page) is an iteration of its own, with a
// cursor the VU remembered from an earlier page (feed() below).
import http from "k6/http";
import { randomSeed } from "k6";
import { Rate } from "k6/metrics";
import { SharedArray } from "k6/data";

export const BASE = __ENV.BASE_URL || "http://localhost:8080";
// SharedArray: the file is read and parsed ONCE for all VUs (code outside the callback runs in every VU — with
// hundreds of VUs a parsed copy each eats the memory of the machine).
const FILE = __ENV.SAMPLES || "/data/samples.json";
export const samples = {};
for (const k of ["authors", "readers", "tags", "posts", "countries", "viewers", "profiles", "follows", "private_follows", "pending",
                 "hot", "viral", "liked", "commented", "threads"])
  samples[k] = new SharedArray(k, () => JSON.parse(open(FILE))[k] || []);

randomSeed(+(__ENV.LOAD_SEED || 1) * 100003 + __VU);

export const pick = (arr) => arr[Math.floor(Math.random() * arr.length)];

// Weighted choice of an action: mix = { name: weight }.
export function chooser(mix) {
  const names = Object.keys(mix), cum = [];
  let acc = 0;
  for (const n of names) { acc += mix[n]; cum.push(acc); }
  return () => { const r = Math.random() * acc; for (let i = 0; i < cum.length; i++) if (r < cum[i]) return names[i]; return names[names.length - 1]; };
}

// At most this many requests in flight; all of them are allocated before the step (allocating mid-test costs
// the load generator CPU exactly when the service is slow, and shows up as latency). When the service is slower than the rate, k6 does not start more: it
// counts dropped iterations — that is the overload signal, and the machine stays alive.
const MAX_VUS = +(__ENV.MAX_VUS || 50);
const TIMEOUT = __ENV.TIMEOUT || "10s";

function seconds(d) { const m = /^(\d+)(s|m)$/.exec(d); return m ? +m[1] * (m[2] === "m" ? 60 : 1) : 60; }
// Steps do not overlap: after a step, its last requests get TIMEOUT to finish (gracefulStop), and the next step
// starts only then. So MAX_VUS bounds the whole run, not each step.
const GRACE = seconds(TIMEOUT) + 2;                     // > the request timeout: a request in flight finishes, counted
const GAP = GRACE;

// Scenarios: one constant-arrival-rate scenario per step, one after another; tagged with the step.
// The dummy thresholds make k6 keep per-step, per-action sub-metrics in the summary.
export function options(actions) {
  const scenarios = {}, thresholds = {};
  if ((__ENV.PHASE || "measure") === "warmup") {
    const [dur, rate] = (__ENV.WARMUP || "60s@50").split("@");
    scenarios.warmup = { executor: "constant-arrival-rate", rate: +rate, timeUnit: "1s", duration: dur,
                         preAllocatedVUs: MAX_VUS, maxVUs: MAX_VUS, gracefulStop: `${GRACE}s`, tags: { step: "warmup" } };
    return { scenarios, discardResponseBodies: false, summaryTrendStats: ["p(50)", "p(95)", "p(99)", "max"] };
  }
  const rates = (__ENV.RATES || "50,100,200").split(",").map(Number), step = __ENV.STEP || "60s";
  let start = 0;
  rates.forEach((rate, i) => {
    const name = `s${i + 1}_${rate}rps`;
    scenarios[name] = { executor: "constant-arrival-rate", rate, timeUnit: "1s", duration: step, startTime: `${start}s`,
                        preAllocatedVUs: MAX_VUS, maxVUs: MAX_VUS, gracefulStop: `${GRACE}s`, tags: { step: name } };
    start += seconds(step) + GAP;
    thresholds[`http_req_duration{step:${name}}`] = ["max>=0"];
    thresholds[`http_req_failed{step:${name}}`] = ["rate>=0"];
    thresholds[`dropped_iterations{scenario:${name}}`] = ["count>=0"];
    thresholds[`iterations{scenario:${name}}`] = ["count>=0"];
    thresholds[`http_reqs{step:${name}}`] = ["count>=0"];
    for (const a of actions) {
      thresholds[`http_req_duration{step:${name},action:${a}}`] = ["max>=0"];
      thresholds[`http_req_failed{step:${name},action:${a}}`] = ["rate>=0"];
      thresholds[`answered_4xx{step:${name},action:${a}}`] = ["rate>=0"];
    }
  });
  return { scenarios, thresholds, summaryTrendStats: ["p(50)", "p(95)", "p(99)", "max", "count"] };
}

// The share of 4xx answers, per step and action. Many of them are right (a like of a post the viewer may not see is a 404),
// so they are not errors — but a service that answers 404 to everything is fast and wrong: the report shows them.
const answered4xx = new Rate("answered_4xx");
function seen(r, action) { if (r.status) answered4xx.add(r.status >= 400 && r.status < 500, { action }); return r; }

export function get(path, action, params = {}) {
  return seen(http.get(BASE + path, Object.assign({ tags: { action }, timeout: TIMEOUT }, params)), action);
}
export function post(path, body, action, headers = {}, params = {}) {
  return seen(http.post(BASE + path, JSON.stringify(body), Object.assign({ tags: { action }, timeout: TIMEOUT }, params,
                   { headers: Object.assign({ "Content-Type": "application/json" }, headers, params.headers || {}) })), action);
}
export function del(path, action, params = {}) {
  return seen(http.del(BASE + path, null, Object.assign({ tags: { action }, timeout: TIMEOUT }, params)), action);
}
// Answers that are right for the request (a private profile → 403, an unfollow of a relation already gone → 404)
// are not errors: pass `ok(403, 404)` as `responseCallback`.
export const ok = (...codes) => http.expectedStatuses({ min: 200, max: 299 }, ...codes);

// A feed page: the first one, or — with probability `scroll` — the next page of a feed this VU saw before (with
// the same params: the same viewer).
const cursors = {};                                     // per VU: action -> [path, cursor, params]
export function feed(path, action, scroll = 0.3, limit = 20, params = {}) {
  const sep = (p) => (p.includes("?") ? "&" : "?");
  const saved = cursors[action];
  let r;
  if (saved && Math.random() < scroll) {
    delete cursors[action];
    [path, , params] = saved;
    r = get(`${path}${sep(path)}limit=${limit}&cursor=${encodeURIComponent(saved[1])}`, action, params);
  } else {
    r = get(`${path}${sep(path)}limit=${limit}`, action, params);
  }
  if (r.status === 200) {
    const c = r.json("next_cursor");
    if (c) cursors[action] = [path, c, params];
  }
  return r;
}

// The data's "now": T0 of the import (the dataset's times are offsets from it). Without T0, the calendar's now.
const NOW = __ENV.T0 ? Date.parse(__ENV.T0) : Date.now();
export const daysAgo = (d) => new Date(NOW - d * 86400e3);

export function handleSummary(data) {
  return { [(__ENV.OUT || "/out") + `/k6-${__ENV.PHASE || "measure"}.json`]: JSON.stringify(data) };
}
