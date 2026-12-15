-- The database on the day of the incident: 300,000 users, 800,000 posts, 300,000 follows, 600,000 likes.
-- The keys and indexes are built at the end: it is much faster.
ALTER TABLE follows DROP CONSTRAINT follows_follower_id_fkey, DROP CONSTRAINT follows_target_id_fkey;
ALTER TABLE posts DROP CONSTRAINT posts_author_id_fkey;
ALTER TABLE likes DROP CONSTRAINT likes_user_id_fkey, DROP CONSTRAINT likes_post_id_fkey, DROP CONSTRAINT likes_pkey;
DROP INDEX posts_by_author;
DROP INDEX posts_by_time;

INSERT INTO users (id, username, display_name, created_at)
SELECT md5('user' || i)::uuid, CASE WHEN i % 10 = 0 THEN 'User_' ELSE 'user_' END || i, 'User ' || i, now() - interval '2 years'
FROM generate_series(1, 300000) i;

-- user_1 … user_4000 write, the first ones much more than the last ones
INSERT INTO posts (id, author_id, text, created_at)
SELECT md5('post' || i)::uuid, md5('user' || (1 + floor(4000 * power((i * 0.6180339887) % 1, 2))::int))::uuid,
       'post number ' || i || repeat(' and some more words', i % 8), now() - i * interval '1 minute'
FROM (SELECT ((n::bigint * 611953) % 800000 + 1)::int AS i FROM generate_series(1, 800000) n) x;      -- on the disk they are not in the order of time
-- user_4001 … user_4200 wrote five posts each, long ago
INSERT INTO posts (id, author_id, text, created_at)
SELECT md5('old' || i || '-' || k)::uuid, md5('user' || i)::uuid, 'an old post', now() - interval '20 months' - (i * 5 + k) * interval '1 minute'
FROM generate_series(4001, 4200) i, generate_series(1, 5) k;

-- user_5001 … user_5020 follow 3,000 authors; user_6001 … user_6200 follow three who no longer write;
-- user_10001 … user_14800 follow 50; user_7001 … user_7999 have just arrived and follow nobody
INSERT INTO follows (follower_id, target_id)
SELECT md5('user' || u)::uuid, md5('user' || a)::uuid FROM generate_series(5001, 5020) u, generate_series(1, 3000) a;
INSERT INTO follows (follower_id, target_id)
SELECT md5('user' || u)::uuid, md5('user' || (4001 + (u * 3 + k) % 200))::uuid FROM generate_series(6001, 6200) u, generate_series(1, 3) k;
INSERT INTO follows (follower_id, target_id)
SELECT md5('user' || u)::uuid, md5('user' || (1 + (u * 37 + k * 79) % 4000))::uuid FROM generate_series(10001, 14800) u, generate_series(1, 50) k;

INSERT INTO likes (user_id, post_id, created_at)
SELECT md5('user' || (1 + (p * 7 + k * 13) % 300000))::uuid, md5('post' || p)::uuid, now() - p * interval '1 minute' + k * interval '10 seconds'
FROM generate_series(1, 200000) p, generate_series(1, 3) k;

ALTER TABLE likes ADD PRIMARY KEY (user_id, post_id);
CREATE INDEX posts_by_author ON posts (author_id, created_at DESC, id DESC);
CREATE INDEX posts_by_time ON posts (created_at DESC, id DESC);
ALTER TABLE follows ADD FOREIGN KEY (follower_id) REFERENCES users, ADD FOREIGN KEY (target_id) REFERENCES users;
ALTER TABLE posts ADD FOREIGN KEY (author_id) REFERENCES users;
ALTER TABLE likes ADD FOREIGN KEY (user_id) REFERENCES users, ADD FOREIGN KEY (post_id) REFERENCES posts;
ANALYZE users, follows, posts, likes;
