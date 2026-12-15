// ./poly reproduce incidents/02: people on three new posts through both copies of the service, then the counters are
// compared with the lists.
import http from "k6/http";
import { Gauge } from "k6/metrics";

const HOSTS = [__ENV.BASE_URL, __ENV.BASE2_URL], POSTS = 3, PEOPLE = 200;
const FACTS = ["likes", "likers", "people", "comments", "listed"];
const fact = new Gauge("fact"), failed = new Gauge("failed");
const thresholds = { "http_req_failed{scenario:people}": ["rate>=0"], "http_reqs{scenario:people}": ["count>=0"] };
for (let p = 0; p < POSTS; p++) for (const f of FACTS) thresholds[`fact{post:${p},what:${f}}`] = ["value>=-1000000"];
for (const f of ["received", "sum"]) thresholds[`fact{post:author,what:${f}}`] = ["value>=-1000000"];
export const options = {
  thresholds,
  scenarios: { people: { executor: "constant-arrival-rate", rate: 6, timeUnit: "1s", duration: "20s", preAllocatedVUs: 20, maxVUs: 20 } },
};

const as = (u) => ({ headers: { "X-Viewer": u } });
export function setup() {
  const author = `rep${Date.now() % 1e9}`;
  http.post(`${HOSTS[0]}/users`, JSON.stringify({ username: author, display_name: "Author" }));
  const posts = [];
  for (let i = 0; i < POSTS; i++) posts.push(http.post(`${HOSTS[0]}/posts`, JSON.stringify({ text: "a new post" }), as(author)).json("id"));
  return { author, posts };
}

// A popular post: a few people act at the same moment, each on one of the two copies. One of five times somebody's phone sends
// the same tap twice.
export default function (d) {
  const post = `/posts/${d.posts[Math.floor(Math.random() * POSTS)]}`, r = Math.random(), calls = [], first = Math.floor(Math.random() * PEOPLE);
  for (let i = 0; i < 5; i++) {
    const me = as(`user_${1 + ((first + i * 7) % PEOPLE)}`), h = HOSTS[i % 2] + post;
    if (r < 0.6) calls.push(["POST", `${h}/likes`, null, me]);
    else if (r < 0.75) calls.push(["DELETE", `${h}/likes`, null, me]);
    else calls.push(["POST", `${h}/comments`, JSON.stringify({ text: "nice" }), me]);
  }
  if (r < 0.75 && Math.random() < 0.2) calls.push([calls[0][0], HOSTS[1] + post + "/likes", null, calls[0][3]]);
  http.batch(calls);
}

export function teardown(d) {
  let sum = 0;
  d.posts.forEach((id, p) => {
    const post = http.get(`${HOSTS[0]}/posts/${id}`).json(), likers = http.get(`${HOSTS[0]}/posts/${id}/likes`).json("items");
    const put = (what, v) => fact.add(v, { post: String(p), what });
    put("likes", post.like_count); put("likers", likers.length); put("people", new Set(likers.map((x) => x.username)).size);
    put("comments", post.comment_count); put("listed", http.get(`${HOSTS[0]}/posts/${id}/comments`).json("items").length);
    sum += new Set(likers.map((x) => x.username)).size;
  });
  fact.add(http.get(`${HOSTS[0]}/users/${d.author}`).json("likes_received"), { post: "author", what: "received" });
  fact.add(sum, { post: "author", what: "sum" });
}

export function handleSummary(data) {
  const v = (p, f) => { const m = data.metrics[`fact{post:${p},what:${f}}`]; return m ? m.values.value : "?"; };
  const pad = (x, n) => String(x).padStart(n);
  let out = `${"".padEnd(8)}${pad("like_count", 12)}${pad("likes listed", 14)}${pad("people", 9)}   ${pad("comment_count", 14)}${pad("comments listed", 17)}\n`;
  for (let p = 0; p < POSTS; p++) {
    const good = v(p, "likes") === v(p, "people") && v(p, "likers") === v(p, "people") && v(p, "comments") === v(p, "listed");
    out += `post ${p + 1}  ${pad(v(p, "likes"), 12)}${pad(v(p, "likers"), 14)}${pad(v(p, "people"), 9)}   ${pad(v(p, "comments"), 14)}${pad(v(p, "listed"), 17)}   ${good ? "ok" : "WRONG"}\n`;
  }
  out += `\nthe author: likes_received ${v("author", "received")}, people who like the three posts: ${v("author", "sum")}   ${v("author", "received") === v("author", "sum") ? "ok" : "WRONG"}\n`;
  const f = data.metrics["http_req_failed{scenario:people}"], n = data.metrics["http_reqs{scenario:people}"];
  if (f && n) out += `${n.values.count} requests, ${Math.round(f.values.rate * n.values.count)} answered with an error\n`;
  return { stdout: out };
}
