// Stage 2 load of lab 03: people open profiles (with their counters), scroll follower lists, look at how they are
// related to an account, ask for suggestions, read feeds as themselves — and follow and unfollow.
// Started by `./poly load social/03` (see tools/load/lib.js for the environment). Every request has an X-Viewer.
import { samples, pick, chooser, options as opts, get, post, del, ok, feed, handleSummary as summary } from "/work/tools/load/lib.js";

const MIX = {
  profile: 18,         // GET /users/{u}: followers_count, following_count
  followers: 12,       // GET /users/{u}/followers; 30% the next page
  following: 5,        // GET /users/{me}/following
  known: 7,            // GET /users/{u}/known-followers: whom of their followers I follow
  relationship: 12,    // GET /users/{u}/relationship: "followed by anna, bob and 12 others"
  suggestions: 6,      // GET /users/{me}/suggestions: friends of friends
  author_feed: 12,     // GET /users/{u}/posts: half of them a private author read by a follower
  hashtag_feed: 10,    // GET /hashtags/{tag}/posts: visibility per viewer
  follow: 10,          // POST /users/{u}/followers
  unfollow: 5,         // DELETE /users/{u}/followers/{me}
  requests: 3,         // GET /users/{me}/follow-requests: the private accounts with a queue
};
export const options = opts(Object.keys(MIX));
const next = chooser(MIX);
const enc = encodeURIComponent;
const as = (viewer, ...codes) => ({ headers: { "X-Viewer": viewer }, responseCallback: ok(...codes) });

// a viewer and another account (relationship and following yourself are 422)
function pair(list) {
  const v = pick(samples.viewers);
  let u = pick(list);
  if (u === v) u = pick(list);
  return [v, u];
}

export default function () {
  switch (next()) {
    case "profile": { const [v, u] = pair(samples.profiles); return get(`/users/${enc(u)}`, "profile", as(v, 404)); }
    case "followers": { const [v, u] = pair(samples.profiles); return feed(`/users/${enc(u)}/followers`, "followers", 0.3, 20, as(v, 403, 404)); }
    case "following": { const v = pick(samples.viewers); return feed(`/users/${enc(v)}/following`, "following", 0.3, 20, as(v)); }
    case "known": { const [v, u] = pair(samples.profiles); return feed(`/users/${enc(u)}/known-followers`, "known", 0.3, 20, as(v, 403, 404)); }
    case "relationship": { const [v, u] = pair(samples.profiles); return get(`/users/${enc(u)}/relationship`, "relationship", as(v, 404, 422)); }
    case "suggestions": { const v = pick(samples.viewers); return get(`/users/${enc(v)}/suggestions`, "suggestions", as(v)); }
    case "author_feed": {
      if (Math.random() < 0.5 && samples.private_follows.length) {
        const [v, u] = pick(samples.private_follows).split(" ");       // a follower reads a private author
        return feed(`/users/${enc(u)}/posts`, "author_feed", 0.3, 20, as(v, 403, 404));
      }
      const [v, u] = pair(samples.profiles);
      return feed(`/users/${enc(u)}/posts`, "author_feed", 0.3, 20, as(v, 403, 404));
    }
    case "hashtag_feed": { const v = pick(samples.viewers); return feed(`/hashtags/${enc(pick(samples.tags))}/posts`, "hashtag_feed", 0.3, 20, as(v, 404)); }
    case "follow": { const [v, u] = pair(samples.profiles); return post(`/users/${enc(u)}/followers`, {}, "follow", {}, as(v, 404, 409, 422)); }
    case "unfollow": {
      const [f, t] = pick(samples.follows).split(" ");
      return del(`/users/${enc(t)}/followers/${enc(f)}`, "unfollow", as(f, 404));
    }
    case "requests": {
      if (!samples.pending.length) return get(`/users/${enc(pick(samples.viewers))}`, "requests", as(pick(samples.viewers)));
      const v = pick(samples.pending);
      return feed(`/users/${enc(v)}/follow-requests`, "requests", 0.3, 20, as(v));
    }
  }
}

export const handleSummary = summary;
