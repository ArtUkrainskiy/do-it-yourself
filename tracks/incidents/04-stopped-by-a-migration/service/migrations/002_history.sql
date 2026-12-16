-- The database on the day of the release: 20,000 users, 400,000 posts, 800,000 comments.
-- The indexes are built at the end: it is much faster.
ALTER TABLE posts DROP CONSTRAINT posts_author_id_fkey;
ALTER TABLE comments DROP CONSTRAINT comments_post_id_fkey, DROP CONSTRAINT comments_author_id_fkey, DROP CONSTRAINT comments_pkey;

INSERT INTO users (id, username, display_name, created_at)
SELECT md5('user' || i)::uuid, 'user_' || i, 'User ' || i, now() - interval '2 years' FROM generate_series(1, 20000) i;

-- post 1 is an hour old, every next one is 2 minutes older; every second one has four comments
INSERT INTO posts (id, author_id, text, comment_count, created_at)
SELECT md5('post' || i)::uuid, md5('user' || (1 + i % 20000))::uuid, 'post number ' || i || repeat(' and some more words', i % 8),
       CASE WHEN i % 2 = 0 THEN 4 ELSE 0 END, now() - interval '1 hour' - i * interval '2 minutes'
FROM generate_series(1, 400000) i;

INSERT INTO comments (id, post_id, author_id, text, created_at)
SELECT md5('comment' || i || '-' || k)::uuid, md5('post' || i)::uuid, md5('user' || (1 + (i * 7 + k) % 20000))::uuid, 'comment number ' || k,
       now() - interval '1 hour' - i * interval '2 minutes' + k * interval '10 minutes' * (i % 5 + 1) * least(1, i / 120.0)
FROM generate_series(2, 400000, 2) i, generate_series(1, 4) k;

-- an old post that somebody has just found again
UPDATE comments SET created_at = now() - interval '1 minute' WHERE id = md5('comment300000-4')::uuid;

ALTER TABLE comments ADD PRIMARY KEY (id);
CREATE INDEX posts_by_author ON posts (author_id, created_at DESC, id DESC);
CREATE INDEX comments_by_post ON comments (post_id, created_at);
ALTER TABLE posts ADD FOREIGN KEY (author_id) REFERENCES users;
ALTER TABLE comments ADD FOREIGN KEY (post_id) REFERENCES posts, ADD FOREIGN KEY (author_id) REFERENCES users;
ANALYZE users, posts, comments;
