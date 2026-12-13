// Stage 2 load of lab 04: posts are read with their counters everywhere, the hot posts get liked — one of them is
// viral and gets a like every few requests — people read who liked, read and write comments, open "hot".
// Started by `./poly load social/04` (see tools/load/lib.js for the environment). Every request has an X-Viewer.
import { samples, pick, chooser, options as opts, get, post, del, ok, feed, daysAgo, handleSummary as summary } from "/work/tools/load/lib.js";

const MIX = {
  post: 14,            // GET /posts/{id}: a hot post, with like_count, comment_count, liked_by_me
  author_feed: 12,     // GET /users/{u}/posts: 20 posts, 20 sets of counters
  hashtag_feed: 6,     // GET /hashtags/{tag}/posts
  like: 14,            // POST /posts/{id}/likes on a hot post
  viral_like: 10,      // POST /posts/{id}/likes on one of the 3 viral posts: the same counter over and over
  unlike: 5,           // DELETE /posts/{id}/likes: a like that exists
  likers: 6,           // GET /posts/{id}/likes: who liked a hot post (often the viral one); 30% the next page
  comments: 10,        // GET /posts/{id}/comments; 30% the next page
  replies: 5,          // GET /comments/{id}/replies
  comment: 6,          // POST /posts/{id}/comments: a comment or a reply
  hot: 12,             // GET /posts/hot over the last day, week or month
};
export const options = opts(Object.keys(MIX));
const next = chooser(MIX);
const enc = encodeURIComponent;
const as = (viewer, ...codes) => ({ headers: { "X-Viewer": viewer }, responseCallback: ok(...codes) });
const viewer = () => pick(samples.viewers);
const hotPost = () => (Math.random() < 0.3 && samples.viral.length ? pick(samples.viral) : pick(samples.hot));
const T0 = daysAgo(0).toISOString();

export default function () {
  switch (next()) {
    case "post": { const v = viewer(); return get(`/posts/${hotPost()}`, "post", as(v, 404)); }
    case "author_feed": { const v = viewer(); return feed(`/users/${enc(pick(samples.authors))}/posts`, "author_feed", 0.3, 20, as(v, 403, 404)); }
    case "hashtag_feed": { const v = viewer(); return feed(`/hashtags/${enc(pick(samples.tags))}/posts`, "hashtag_feed", 0.3, 20, as(v, 404)); }
    case "like": { const v = viewer(); return post(`/posts/${pick(samples.hot)}/likes`, {}, "like", {}, as(v, 404)); }
    case "viral_like": { const v = viewer(); return post(`/posts/${pick(samples.viral)}/likes`, {}, "viral_like", {}, as(v, 404)); }
    case "unlike": { const [v, p] = pick(samples.liked).split(" "); return del(`/posts/${p}/likes`, "unlike", as(v, 404)); }
    case "likers": { const v = viewer(); return feed(`/posts/${hotPost()}/likes`, "likers", 0.3, 20, as(v, 404)); }
    case "comments": { const v = viewer(); return feed(`/posts/${pick(samples.commented)}/comments`, "comments", 0.3, 20, as(v, 404)); }
    case "replies": { const v = viewer(); return feed(`/comments/${pick(samples.threads).split(" ")[0]}/replies`, "replies", 0.3, 20, as(v, 404)); }
    case "comment": {
      const v = viewer();
      if (Math.random() < 0.4 && samples.threads.length) {      // a reply in a thread
        const [c, p] = pick(samples.threads).split(" ");
        return post(`/posts/${p}/comments`, { text: "agreed", reply_to_id: c }, "comment", {}, as(v, 404, 422));
      }
      return post(`/posts/${pick(samples.commented)}/comments`, { text: "nice one" }, "comment", {}, as(v, 404));
    }
    case "hot": {
      const r = Math.random(), d = r < 0.5 ? 1 : r < 0.85 ? 7 : 30;
      return get(`/posts/hot?from=${enc(daysAgo(d).toISOString())}&to=${enc(T0)}&limit=20`, "hot", as(viewer()));
    }
  }
}

export const handleSummary = summary;
