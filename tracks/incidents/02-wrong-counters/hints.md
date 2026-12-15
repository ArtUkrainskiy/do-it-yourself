# Hints: from "where to look" to "what to do"

## Two at the same time

Two people like a post that has 10 likes. Each request runs in a transaction. Write the statements of both in two columns and mix them:

```
A: SELECT * FROM posts …        → like_count 10
B: SELECT * FROM posts …        → like_count 10
A: INSERT INTO likes …
A: UPDATE posts SET like_count = …
```

Which number does A write? And B, after A has committed? Did the transaction protect anything?

## Read, compute, write

The number is read by the database, changed **in Python**, and written back as a constant. Everything that happened in
between is overwritten: a lost update. `READ COMMITTED` allows it. The places: `like`, `unlike`, `comment`, `delete_comment`, and the author's
`likes_received`.

The same shape once more, with a row instead of a number: `has_liked()` looks, then the code decides, then it inserts. Two taps look at the same
time, and both see nothing.

## Let the database do it

- A change instead of a value: `SET like_count = like_count + 1`. The second `UPDATE` waits for the first one to commit and takes the new
  number. `RETURNING` gives it to you for the answer.
- "Once" is a constraint: `UNIQUE (post_id, user_id)`. Then `INSERT … ON CONFLICT DO NOTHING RETURNING …`: a row came back — you are the first (201, count
  it); nothing came back — somebody was faster (200, do not count).
- The same for a deletion: count only if **your** `DELETE` has deleted something.

A lock in the Python process does not help: the other copy of the service has its own.

## The old data

The order matters:

1. the code that no longer makes mistakes, or the numbers go wrong again a week later (see May in the ticket);
2. the duplicates: keep the first like of each person (`likes.id` grows);
3. the constraint: it can only be created when there are no duplicates;
4. the numbers, counted from the lists: `like_count` and `comment_count` of the posts, **then** `likes_received` of the authors.

All of it fits into one `migrations/003_….sql`.
