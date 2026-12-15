CREATE TABLE users (
    id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    username       text NOT NULL UNIQUE,
    display_name   text NOT NULL,
    likes_received int NOT NULL DEFAULT 0,      -- on all posts of the user
    created_at     timestamptz NOT NULL DEFAULT now()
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
    id         bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    post_id    uuid NOT NULL REFERENCES posts,
    user_id    uuid NOT NULL REFERENCES users,
    created_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX likes_by_post ON likes (post_id, user_id);

CREATE TABLE comments (
    id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    post_id    uuid NOT NULL REFERENCES posts,
    author_id  uuid NOT NULL REFERENCES users,
    text       text NOT NULL,
    created_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX comments_by_post ON comments (post_id, created_at, id);
