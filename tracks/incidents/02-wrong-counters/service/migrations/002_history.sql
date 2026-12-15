-- What was in the database when the incident was reported: 1,000 users, 5,000 posts, about 50,000 likes, 15,000 comments —
-- with the traces that a year of this service has left in them.
INSERT INTO users (id, username, display_name, created_at)
SELECT md5('user' || i)::uuid, 'user_' || i, 'User ' || i, now() - interval '1 year'
FROM generate_series(1, 1000) i;

INSERT INTO posts (id, author_id, text, created_at)
SELECT md5('post' || i)::uuid, md5('user' || (1 + i % 1000))::uuid, 'post number ' || i, now() - i * interval '1 hour'
FROM generate_series(1, 5000) i;

INSERT INTO likes (post_id, user_id, created_at)
SELECT md5('post' || p)::uuid, md5('user' || (1 + (p * 7 + k * 13) % 1000))::uuid, now() - p * interval '1 hour' + k * interval '1 minute'
FROM generate_series(1, 5000) p, generate_series(1, 10) k;

INSERT INTO likes (post_id, user_id, created_at)
SELECT md5('post' || p)::uuid, md5('user' || (1 + (p * 7 + 13) % 1000))::uuid, now() - p * interval '1 hour' + interval '150 seconds'
FROM generate_series(50, 5000, 50) p;

INSERT INTO comments (post_id, author_id, text, created_at)
SELECT md5('post' || p)::uuid, md5('user' || (1 + (p * 3 + k * 17) % 1000))::uuid, 'comment ' || k, now() - p * interval '1 hour' + k * interval '5 minutes'
FROM generate_series(1, 5000) p, generate_series(1, 3) k;

UPDATE posts p SET
    like_count = (SELECT count(*) FROM likes l WHERE l.post_id = p.id)
                 - CASE WHEN n % 37 = 0 THEN 1 + n % 3 ELSE 0 END - CASE WHEN n % 1000 = 998 THEN 11 ELSE 0 END,
    comment_count = 3 - CASE WHEN n % 41 = 0 THEN 1 ELSE 0 END + CASE WHEN n % 43 = 0 THEN 1 ELSE 0 END
FROM (SELECT md5('post' || i)::uuid AS id, i AS n FROM generate_series(1, 5000) i) x
WHERE x.id = p.id;

UPDATE users u SET likes_received = s.n
FROM (SELECT author_id, sum(like_count) AS n FROM posts GROUP BY author_id) s
WHERE s.author_id = u.id;

