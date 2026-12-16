-- 2.4: GET /posts/active. When has something happened to the post: its last comment, or the post itself
ALTER TABLE posts ADD COLUMN last_activity_at timestamptz;

UPDATE posts SET last_activity_at = greatest(created_at, (SELECT max(c.created_at) FROM comments c WHERE c.post_id = posts.id));

ALTER TABLE posts ALTER COLUMN last_activity_at SET NOT NULL;
CREATE INDEX posts_by_activity ON posts (last_activity_at DESC, id DESC);
