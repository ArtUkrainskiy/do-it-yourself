# Hints: from "where to look" to "what to do"

## Total, not mean

Sort `pg_stat_statements` by `total_exec_time`. The first place is a statement of about 50 ms that nobody would call slow. Look at its `calls`: how many of them
belong to one page of the feed?

## The first one: twenty times per page

`SELECT count(*) FROM likes WHERE post_id = …`. The table has the primary key `(user_id, post_id)`. Can a phone book sorted by surname and first name find
everybody called Anna? What does `EXPLAIN` say?

After the repair measure again — **all four** kinds of readers.

## The second one: for whom is it slow?

Compare `EXPLAIN ANALYZE` of the feed query for `user_10001` and `user_6001`. The plan is the same. Look at *Rows Removed by Filter*.

The database walks through all posts, newest first, and stops when it has 21 for this reader. How long does it walk for somebody whose authors are silent? And for somebody who
follows nobody? What did the query look like before "your own posts are in your feed, too"?

An index `(author_id, created_at DESC, id DESC)` exists. Why can it not be used for `… IN (…) OR author_id = …` with `ORDER BY created_at LIMIT 21`?

## The second one: the other way round

Go from the authors to the posts: one list of authors (the followed ones and yourself), and for each of them the latest 21 posts from the index: `CROSS JOIN LATERAL (SELECT … WHERE author_id = a … ORDER BY …
LIMIT 21)`. Then sort and take 21.

Now measure `user_5001`. 3,000 authors × 21 posts is work, too. Which authors can be on this page at all? At most 21 of them: those with the newest latest post.

## The third one: fast enough to be missed

The feeds look good now, and step 4 is still red. Ask `pg_stat_statements` again. One statement is called by **every** request, reads 300,000 rows, and uses two processor cores while it does so. There is an index on
`username`. Is there one on `lower(username)`?
