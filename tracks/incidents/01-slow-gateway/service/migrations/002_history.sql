-- What was in the database when the incident happened: 1,000 users, 5,000 posts, about 50,000 likes and their notifications.
INSERT INTO users (id, username, display_name, created_at)
SELECT md5('user' || i)::uuid, 'user_' || i, 'User ' || i, now() - interval '1 year'
FROM generate_series(1, 1000) i;

INSERT INTO posts (id, author_id, text, created_at)
SELECT md5('post' || i)::uuid, md5('user' || (1 + i % 1000))::uuid, 'post number ' || i, now() - i * interval '1 hour'
FROM generate_series(1, 5000) i;

INSERT INTO likes (post_id, user_id, created_at)
SELECT md5('post' || p)::uuid, md5('user' || (1 + (p * 7 + k * 13) % 1000))::uuid, now() - p * interval '1 hour' + k * interval '1 minute'
FROM generate_series(1, 5000) p, generate_series(1, 10) k
ON CONFLICT DO NOTHING;

UPDATE posts p SET like_count = (SELECT count(*) FROM likes l WHERE l.post_id = p.id);

INSERT INTO notifications (user_id, actor_id, kind, post_id, created_at)
SELECT p.author_id, l.user_id, 'like', l.post_id, l.created_at
FROM likes l JOIN posts p ON p.id = l.post_id WHERE l.user_id <> p.author_id
ORDER BY l.created_at;
