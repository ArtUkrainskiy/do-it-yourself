CREATE EXTENSION IF NOT EXISTS pg_stat_statements;      -- which statements cost the most: see the README

CREATE TABLE users (
    id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    username     text NOT NULL UNIQUE,
    display_name text NOT NULL,
    created_at   timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE follows (
    follower_id uuid NOT NULL REFERENCES users,
    target_id   uuid NOT NULL REFERENCES users,
    created_at  timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (follower_id, target_id)
);

CREATE TABLE posts (
    id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    author_id  uuid NOT NULL REFERENCES users,
    text       text NOT NULL,
    created_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX posts_by_author ON posts (author_id, created_at DESC, id DESC);
CREATE INDEX posts_by_time ON posts (created_at DESC, id DESC);

CREATE TABLE likes (
    user_id    uuid NOT NULL REFERENCES users,
    post_id    uuid NOT NULL REFERENCES posts,
    created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (user_id, post_id)
);

-- 1.14
CREATE TABLE mutes (
    user_id  uuid NOT NULL REFERENCES users,
    muted_id uuid NOT NULL REFERENCES users,
    PRIMARY KEY (user_id, muted_id)
);
