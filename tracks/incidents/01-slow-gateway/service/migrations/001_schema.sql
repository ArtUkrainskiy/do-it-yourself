CREATE TABLE users (
    id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    username     text NOT NULL UNIQUE,
    display_name text NOT NULL,
    created_at   timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE posts (
    id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    author_id     uuid NOT NULL REFERENCES users,
    text          text NOT NULL,
    like_count    int NOT NULL DEFAULT 0,
    comment_count int NOT NULL DEFAULT 0,
    created_at    timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX posts_by_author ON posts (author_id, created_at DESC, id DESC);

CREATE TABLE likes (
    post_id    uuid NOT NULL REFERENCES posts,
    user_id    uuid NOT NULL REFERENCES users,
    created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (post_id, user_id)
);

CREATE TABLE comments (
    id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    post_id    uuid NOT NULL REFERENCES posts,
    author_id  uuid NOT NULL REFERENCES users,
    text       text NOT NULL,
    created_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX comments_by_post ON comments (post_id, created_at, id);

CREATE TABLE notifications (
    id         bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id    uuid NOT NULL REFERENCES users,
    actor_id   uuid NOT NULL REFERENCES users,
    kind       text NOT NULL CHECK (kind IN ('like', 'comment')),
    post_id    uuid NOT NULL REFERENCES posts,
    comment_id uuid REFERENCES comments,
    created_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX notifications_by_user ON notifications (user_id, created_at DESC, id DESC);
CREATE UNIQUE INDEX notifications_like_once ON notifications (post_id, actor_id) WHERE kind = 'like';
