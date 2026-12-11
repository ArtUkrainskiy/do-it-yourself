// Stage 2 load of lab 02: people read author and hashtag feeds, open posts, search, and some of them post.
// Started by `./poly load social/02` (see tools/load/lib.js for the environment).
import { samples, pick, chooser, options as opts, get, post, handleSummary as summary } from "/work/tools/load/lib.js";

// Shares of the actions. Reads dominate, as in any social network.
const MIX = {
  author_feed: 28,     // GET /users/{u}/posts, sometimes the next page
  hashtag_feed: 18,    // GET /hashtags/{tag}/posts
  post: 20,            // GET /posts/{id}
  search: 10,          // GET /posts?tags=... | ?q=..., with a country, media, a period
  autocomplete: 10,    // GET /hashtags?prefix=
  digest: 4,           // GET /hashtag-digest?tags=
  stats: 3,            // GET /users/{u}/stats
  create_post: 7,      // POST /users/{u}/posts
};
export const options = opts(Object.keys(MIX));
const next = chooser(MIX);
const enc = encodeURIComponent;
const PHOTO = { kind: "photo", url: "https://cdn.kadr.example/m/load.jpg", width: 1080, height: 1350 };
const day = (d) => new Date(Date.now() - d * 86400e3).toISOString().slice(0, 10);

function feed(path, action) {
  const r = get(`${path}${path.includes("?") ? "&" : "?"}limit=20`, action);
  if (r.status === 200 && Math.random() < 0.3) {          // scrolls on
    const c = r.json("next_cursor");
    if (c) get(`${path}${path.includes("?") ? "&" : "?"}limit=20&cursor=${enc(c)}`, action);
  }
}

export default function () {
  switch (next()) {
    case "author_feed": return feed(`/users/${enc(pick(samples.authors))}/posts`, "author_feed");
    case "hashtag_feed": return feed(`/hashtags/${enc(pick(samples.tags))}/posts`, "hashtag_feed");
    case "post": return get(`/posts/${pick(samples.posts)}`, "post");
    case "search": {
      const q = [];
      const r = Math.random();
      if (r < 0.5) q.push(`tags=${enc(pick(samples.tags))}`);                                   // one tag
      else if (r < 0.7) q.push(`tags=${enc(pick(samples.tags))},${enc(pick(samples.tags))}`, "tags_mode=any");
      else q.push(`q=${enc(pick(["sunset", "coffee", "the sea", "friends", "music", "morning"]))}`); // a substring
      if (Math.random() < 0.3) q.push(`country=${pick(samples.countries)}`);
      if (Math.random() < 0.2) q.push(`media=video`);
      if (Math.random() < 0.4) q.push(`from=${day(30)}T00:00:00Z`);
      return feed(`/posts?${q.join("&")}`, "search");
    }
    case "autocomplete": return get(`/hashtags?prefix=${enc(pick(samples.tags).slice(0, 1 + Math.floor(Math.random() * 3)))}`, "autocomplete");
    case "digest": return get(`/hashtag-digest?tags=${[1, 2, 3, 4, 5].map(() => enc(pick(samples.tags))).join(",")}`, "digest");
    case "stats": return get(`/users/${enc(pick(samples.authors))}/stats?from=${day(90)}&to=${day(0)}`, "stats");
    case "create_post": {
      const tags = [pick(samples.tags), pick(samples.tags)].map((t) => "#" + t).join(" ");
      return post(`/users/${enc(pick(samples.authors))}/posts`, { text: `posted under load ${tags}`, media: [PHOTO] }, "create_post");
    }
  }
}

export const handleSummary = summary;
