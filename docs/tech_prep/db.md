# Technical prep: Databases

_Generated from `backend/app/learn/tech/db/` (edit the JSON, then re-run `scripts/tech_bank_md.py`)._

Source: Drafted for SpeakRight (owner review pending): relational databases, SQL, transactions, indexing and NoSQL at interview depth.

11 topics, 132 questions. Each question: depth, type, and the points a good answer covers (the judge's checklist).

## Contents

- **1. Relational basics and SQL**: DB-1 The relational model and keys, DB-2 SQL essentials: joins, grouping, subqueries, DB-3 Normalisation and denormalisation
- **2. Transactions and concurrency**: DB-4 Transactions and ACID, DB-5 Isolation levels, locking and MVCC
- **3. Performance and storage**: DB-6 Indexes and query plans, DB-7 Query optimisation, DB-8 NoSQL databases, DB-9 Replication, partitioning and sharding (database view), DB-10 Views, stored procedures, triggers and functions, DB-11 Schema design, backups and recovery

---

## 1. Relational basics and SQL

### DB-1 · The relational model and keys

_Tables, rows, columns, primary/foreign/candidate/composite keys, constraints, ER modelling_  
File: `db_relational_model.json`

**Key points**

- A relational database stores data in tables (relations) of rows (tuples) and columns (attributes) with a schema.
- Primary key uniquely identifies a row; candidate keys could have been primary; composite keys use several columns; surrogate keys (auto id/UUID) vs natural keys (email).
- Foreign keys link tables and enforce referential integrity (ON DELETE CASCADE/RESTRICT).
- Constraints: NOT NULL, UNIQUE, CHECK, DEFAULT protect data quality at the database level.
- ER diagrams model entities, attributes and relationships (1-1, 1-many, many-many via a junction table).

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is a relational database? | data in tables with rows and columns; fixed schema; relationships via keys; queried with SQL |
| 2 | Fundamentals | Theory | What is a primary key, and what is a foreign key? | primary key: unique identifier of a row, not null; foreign key: column referencing another table's primary key; links tables; enforces referential integrity |
| 3 | Fundamentals | Daily life | Explain primary and foreign keys with a daily-life example. | your CNIC number uniquely identifies you (primary key); a bank account record stores your CNIC to link to you (foreign key); the bank can't link an account to a non-existent person; one person, many accounts |
| 4 | Fundamentals | Theory | How do you model a many-to-many relationship? | junction (bridge) table; holds foreign keys to both tables; e.g. student_courses(student_id, course_id); can hold extra data (grade) |
| 5 | Intermediate | Theory | Surrogate key vs natural key: trade-offs? | natural: meaningful (email) but can change; surrogate: auto id/UUID, stable; natural keys may be long/composite; usually surrogate PK + unique constraint on natural key |
| 6 | Intermediate | Theory | What does ON DELETE CASCADE do, and when is it dangerous? | deleting a parent deletes its children automatically; good for owned data (order items); dangerous for shared data (deleting a user deletes payments); RESTRICT or soft deletes as alternatives |
| 7 | Intermediate | Theory | Why enforce constraints in the database, not only in the application? | several apps/scripts may write data; bugs bypass app checks; database is the last line of defence; consistent under concurrency |
| 8 | Intermediate | Scenario | Design tables for a college: students, courses, teachers, enrolments. | students, courses, teachers tables; courses.teacher_id foreign key; enrolments junction (student_id, course_id, grade); unique (student_id, course_id) |
| 9 | Intermediate | Theory | UUID vs auto-increment ids? | auto-increment: small, ordered, reveals counts, needs one source; UUID: generated anywhere, good for sync/distributed; UUIDs bigger and random (index locality); UUIDv7 time-ordered helps |
| 10 | Advanced | Theory | What is a soft delete, and what are its trade-offs? | mark deleted_at instead of removing; can undo and audit; queries must filter deleted rows; unique constraints and storage grow |
| 11 | Advanced | Theory | What is a weak entity? | can't be identified without its owner; key includes the owner's key; e.g. order line within an order; composition relationship |
| 12 | Advanced | Scenario | An app stores 'tags' as a comma-separated string in one column. What problems does this cause, and what's better? | can't index or join on tags; hard to update/validate; violates first normal form; tags table + junction table (or array/JSON with care) |

### DB-2 · SQL essentials: joins, grouping, subqueries

_SELECT, WHERE, JOIN types, GROUP BY/HAVING, aggregates, subqueries, window functions, order of execution_  
File: `db_sql.json`

**Key points**

- Joins: INNER (matching rows), LEFT (all left + matches), RIGHT, FULL OUTER, CROSS, self join.
- GROUP BY with aggregates (COUNT, SUM, AVG, MAX); WHERE filters rows before grouping, HAVING filters groups after.
- Logical order: FROM/JOIN -> WHERE -> GROUP BY -> HAVING -> SELECT -> ORDER BY -> LIMIT.
- Subqueries and CTEs (WITH) break complex queries into steps; correlated subqueries run per row.
- Window functions (ROW_NUMBER, RANK, SUM OVER) compute across related rows without collapsing them: top-N per group, running totals.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | Explain INNER JOIN vs LEFT JOIN. | inner: only rows with matches in both tables; left: all rows from the left table, NULLs when no match; left join to find missing relations; most common joins |
| 2 | Fundamentals | Theory | WHERE vs HAVING? | WHERE filters rows before grouping; HAVING filters groups after aggregation; WHERE can't use aggregates; HAVING COUNT(*) > 5 |
| 3 | Fundamentals | Daily life | Explain a JOIN with a daily-life example. | a class attendance list and a fee payment list; matching by roll number shows who attended and paid (inner join); all students with payment info if any (left join); unmatched rows show who didn't pay |
| 4 | Fundamentals | Theory | What do aggregate functions do? | compute one value from many rows; COUNT, SUM, AVG, MIN, MAX; often with GROUP BY; NULLs ignored (except COUNT(*)) |
| 5 | Intermediate | Theory | What is the logical order of execution of a SQL query? | FROM and JOIN; WHERE; GROUP BY, HAVING; SELECT, ORDER BY, LIMIT |
| 6 | Intermediate | Scenario | Find customers who have never placed an order. Which query? | LEFT JOIN orders and WHERE order id IS NULL; or NOT EXISTS subquery; NOT IN is risky with NULLs; index on orders.customer_id |
| 7 | Intermediate | Scenario | Find the second highest salary. | ORDER BY salary DESC LIMIT 1 OFFSET 1 (with DISTINCT); or MAX where salary < MAX; or DENSE_RANK window function; handle ties and missing values |
| 8 | Intermediate | Theory | What is a CTE, and why use it? | named temporary result with WITH; makes complex queries readable; can be recursive (hierarchies); similar to a subquery |
| 9 | Intermediate | Theory | What are window functions? Give an example. | compute over a window of rows without grouping them away; ROW_NUMBER, RANK, LAG, SUM OVER; top 3 products per category; running totals |
| 10 | Advanced | Theory | Correlated subquery vs join: performance considerations? | correlated subquery runs per outer row (can be slow); optimisers often rewrite to joins; EXISTS is efficient for existence checks; check EXPLAIN |
| 11 | Advanced | Theory | How do NULLs behave in SQL comparisons? | NULL = NULL is unknown, not true; use IS NULL; NOT IN with NULL returns no rows; COALESCE for defaults |
| 12 | Advanced | Scenario | Daily active users for the last 30 days from an events table: write the approach. | filter events by date range; GROUP BY date; COUNT(DISTINCT user_id); index on (event_date, user_id) |

### DB-3 · Normalisation and denormalisation

_Anomalies, functional dependencies, 1NF, 2NF, 3NF, BCNF, when to denormalise_  
File: `db_normalization.json`

**Key points**

- Normalisation organises data so each fact is stored once, avoiding insert/update/delete anomalies.
- 1NF: atomic values, no repeating groups. 2NF: no partial dependency on part of a composite key. 3NF: no transitive dependency (non-key depends on another non-key). BCNF: every determinant is a candidate key.
- Functional dependency A -> B: A determines B.
- Denormalisation copies data to avoid joins for read performance (reporting, feeds); it costs update complexity.
- OLTP systems are usually normalised to 3NF; analytics often denormalised (star schema).

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is normalisation, and why do it? | organise tables to remove redundancy; each fact stored once; prevents update anomalies; smaller, consistent data |
| 2 | Fundamentals | Theory | What are insert, update and delete anomalies? | insert: can't add data without unrelated data; update: same fact in many rows gets inconsistent; delete: deleting a row loses other facts; caused by redundancy |
| 3 | Fundamentals | Daily life | Explain redundancy problems with a daily-life example. | a class register writing the teacher's phone number on every student row; if the number changes, you must fix every row; miss one and data conflicts; store it once in a teachers list |
| 4 | Fundamentals | Theory | What is first normal form (1NF)? | atomic values in each column; no lists in one cell; no repeating column groups; each row unique |
| 5 | Intermediate | Theory | Explain 2NF and 3NF. | 2NF: 1NF + no attribute depends on part of a composite key; 3NF: 2NF + no non-key depends on another non-key; e.g. city depends on zip code; split such data into its own table |
| 6 | Intermediate | Theory | What is a functional dependency? | A -> B: the value of A determines B; e.g. student_id -> student_name; basis of normal forms; found from business rules |
| 7 | Intermediate | Scenario | Table orders(order_id, customer_id, customer_name, customer_city, product, price). Normalise it. | customers(customer_id, name, city); orders(order_id, customer_id); order_items(order_id, product_id, quantity, price); products(product_id, name, current price) |
| 8 | Intermediate | Theory | When would you denormalise? | read-heavy queries needing many joins; reporting/analytics; precomputed counts (like counts); accept update complexity |
| 9 | Intermediate | Theory | Why store the price in order_items even though products has a price? | price at the time of purchase; product price may change later; historical correctness; intentional duplication |
| 10 | Advanced | Theory | What is BCNF, and how is it stricter than 3NF? | every determinant must be a candidate key; 3NF allows some dependencies on key parts in overlapping candidate keys; rarely different in practice; may lose dependency preservation |
| 11 | Advanced | Theory | What is a star schema? | fact table with measures (sales); dimension tables (date, product, store); denormalised for analytics; fast aggregations |
| 12 | Advanced | Scenario | Your normalised schema needs 7 joins for the home page and it's slow. What do you do? | check indexes and query plans first; cache the result; materialised view or denormalised read model; keep the normalised source of truth |

---

## 2. Transactions and concurrency

### DB-4 · Transactions and ACID

_BEGIN/COMMIT/ROLLBACK, atomicity, consistency, isolation, durability, write-ahead log, savepoints_  
File: `db_transactions.json`

**Key points**

- A transaction groups operations so they succeed or fail together (BEGIN ... COMMIT / ROLLBACK).
- ACID: Atomicity (all or nothing), Consistency (constraints hold), Isolation (concurrent transactions don't see half-done work), Durability (committed data survives crashes).
- Durability and atomicity come from the write-ahead log (WAL): changes are logged before being applied; recovery replays or undoes.
- Keep transactions short to reduce lock contention.
- Autocommit treats each statement as its own transaction.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is a database transaction? | a group of operations treated as one unit; all succeed (commit) or none (rollback); keeps data consistent; BEGIN, COMMIT, ROLLBACK |
| 2 | Fundamentals | Theory | Explain ACID. | atomicity: all or nothing; consistency: rules/constraints always hold; isolation: concurrent transactions don't interfere; durability: committed data survives crashes |
| 3 | Fundamentals | Daily life | Explain atomicity with a daily-life example. | transferring money: debit you and credit your friend; if the credit fails, the debit must be undone; no money disappears in between; both or neither |
| 4 | Fundamentals | Theory | What happens on ROLLBACK? | all changes in the transaction are undone; database returns to the state before BEGIN; locks released; used on errors |
| 5 | Intermediate | Theory | How does a database guarantee durability? | write-ahead log written to disk before commit returns; data pages written later; after a crash, replay the log; replication adds extra safety |
| 6 | Intermediate | Theory | Why keep transactions short? | locks held until commit; long transactions block others; more conflicts/deadlocks; don't call slow external APIs inside a transaction |
| 7 | Intermediate | Scenario | Placing an order inserts an order, inserts items and reduces stock. How do you write it safely? | one transaction; conditional stock update (stock >= qty); rollback if any step fails; handle the error in the app |
| 8 | Intermediate | Theory | What is autocommit? | each statement committed immediately; no explicit BEGIN; fine for single statements; multi-step work needs explicit transactions |
| 9 | Intermediate | Theory | What are savepoints? | markers inside a transaction; roll back to a savepoint without aborting everything; partial undo; used in nested operations |
| 10 | Advanced | Theory | What is the write-ahead log, and what else is it used for? | sequential log of changes before applying them; crash recovery; replication (streaming the WAL); point-in-time recovery |
| 11 | Advanced | Scenario | Your transaction calls a payment API in the middle. What's wrong with this? | the API call can be slow or hang; locks held meanwhile; payment can't be rolled back with the DB; split: record intent, call API, update status (with idempotency) |
| 12 | Advanced | Theory | Can you have ACID transactions across two different databases? | not with a normal transaction; two-phase commit (complex, blocking); sagas with compensations; outbox pattern for events |

### DB-5 · Isolation levels, locking and MVCC

_Dirty reads, non-repeatable reads, phantoms, lost updates, isolation levels, row locks, MVCC, deadlocks_  
File: `db_isolation.json`

**Key points**

- Concurrency anomalies: dirty read (see uncommitted data), non-repeatable read (same row changes between reads), phantom (new rows appear), lost update.
- Isolation levels: read uncommitted, read committed (PostgreSQL default), repeatable read (MySQL InnoDB default), serializable.
- Locks: shared (read) and exclusive (write); SELECT ... FOR UPDATE locks rows for a later update.
- MVCC (multi-version concurrency control): readers see a snapshot, writers create new versions, so reads don't block writes.
- Deadlocks: transactions wait on each other; the database aborts one. Lock in a consistent order and retry.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | Why do databases need isolation? | many transactions run at the same time; without isolation they see half-done work; anomalies corrupt results; isolation levels trade safety for speed |
| 2 | Fundamentals | Theory | What is a dirty read? | reading data another transaction hasn't committed; it may be rolled back; prevented at read committed and above; rarely acceptable |
| 3 | Fundamentals | Daily life | Explain isolation with a daily-life example. | two people editing the same Google Sheet cell; without rules, one overwrites the other; isolation decides who sees what and when; like taking turns or working on copies |
| 4 | Fundamentals | Theory | Name the four standard isolation levels. | read uncommitted; read committed; repeatable read; serializable |
| 5 | Intermediate | Theory | Non-repeatable read vs phantom read? | non-repeatable: same row returns different values; phantom: a query returns new/missing rows; repeatable read prevents the first; serializable prevents both |
| 6 | Intermediate | Theory | What is MVCC? | each write creates a new row version; readers see a consistent snapshot; readers don't block writers; old versions cleaned up (vacuum) |
| 7 | Intermediate | Theory | What does SELECT ... FOR UPDATE do? | locks selected rows; other transactions wait to modify them; use before read-modify-write; prevents lost updates |
| 8 | Intermediate | Scenario | Two transactions read a balance of 100 and each withdraws 80. What happens and how do you prevent it? | lost update / overdraft; both see 100; row lock (FOR UPDATE) or atomic conditional update; or serializable isolation with retries |
| 9 | Intermediate | Theory | What is a deadlock, and how do databases handle it? | two transactions each wait for a lock the other holds; database detects the cycle; aborts one (deadlock error); app retries |
| 10 | Advanced | Theory | What does serializable isolation guarantee, and what does it cost? | result as if transactions ran one at a time; prevents all anomalies; more aborts/locking, lower throughput; apps must retry failed transactions |
| 11 | Advanced | Theory | What is write skew? | two transactions read overlapping data and write different rows; each valid alone, together break a rule (e.g. at least one doctor on call); not prevented by snapshot isolation; needs serializable or explicit locks |
| 12 | Advanced | Scenario | How would you choose an isolation level for an e-commerce checkout? | read committed + explicit row locks/conditional updates for stock; or serializable for critical sections with retries; keep transactions short; test under concurrency |

---

## 3. Performance and storage

### DB-6 · Indexes and query plans

_B-tree indexes, composite indexes, covering indexes, selectivity, EXPLAIN, when indexes aren't used_  
File: `db_indexing.json`

**Key points**

- An index is a sorted structure (usually a B-tree) that lets the database find rows without scanning the table.
- Composite indexes follow the leftmost-prefix rule; put equality columns first, then range/sort columns.
- Covering index: all needed columns in the index, no table lookup. Selectivity: indexes help most when a filter matches few rows.
- Indexes speed reads but slow writes and use space.
- EXPLAIN / EXPLAIN ANALYZE shows the plan: seq scan vs index scan, join types, estimated vs actual rows.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is an index? | separate sorted structure pointing to rows; avoids full table scans; faster WHERE, JOIN, ORDER BY; costs writes and storage |
| 2 | Fundamentals | Theory | Why not index every column? | each index slows inserts/updates; uses storage; many unused; index for real query patterns |
| 3 | Fundamentals | Daily life | Explain an index with a daily-life example. | a book's index listing pages for each topic; jump to the page instead of reading all; must be updated when content changes; phone contacts sorted by name |
| 4 | Fundamentals | Theory | What does EXPLAIN do? | shows how the database will execute a query; scan types, join order; estimated cost and rows; EXPLAIN ANALYZE runs it for actual times |
| 5 | Intermediate | Theory | Explain the leftmost-prefix rule for composite indexes. | index (a, b, c) helps queries on a, a+b, a+b+c; not on b alone; order columns by how queries filter; equality first, range last |
| 6 | Intermediate | Theory | What is a covering index? | contains all columns a query needs; index-only scan; no table lookup; bigger index |
| 7 | Intermediate | Scenario | A query 'WHERE status = 'active' AND created_at > X ORDER BY created_at' is slow. What index? | composite (status, created_at); equality column first; range and sort on created_at; check with EXPLAIN |
| 8 | Intermediate | Theory | When might the database ignore an index? | low selectivity (matches most rows); functions on the column (LOWER(email)); leading wildcard LIKE '%x'; outdated statistics |
| 9 | Intermediate | Theory | Clustered vs non-clustered index? | clustered: table rows stored in index order (one per table); non-clustered: separate structure pointing to rows; InnoDB clusters on the primary key; range scans on the clustered key are fast |
| 10 | Advanced | Theory | What are partial and expression indexes? | partial: index only rows matching a condition (WHERE deleted_at IS NULL); expression: index on LOWER(email); smaller and targeted; PostgreSQL supports both |
| 11 | Advanced | Theory | What index types exist beyond B-tree? | hash (equality only); GIN (full-text, arrays, JSONB); GiST / spatial (geo); BRIN for huge naturally ordered tables |
| 12 | Advanced | Scenario | After adding an index, writes slowed down a lot. How do you decide whether to keep it? | measure read gains vs write cost; check index usage statistics; remove unused/duplicate indexes; consider partial/covering alternatives |

### DB-7 · Query optimisation

_Finding slow queries, avoiding SELECT *, N+1, pagination, statistics, denormalised reads, caching_  
File: `db_query_optimisation.json`

**Key points**

- Find slow queries with slow query logs, pg_stat_statements and APM traces before optimising.
- Read the plan: look for sequential scans on big tables, bad row estimates, nested loops over many rows, sorts on disk.
- Common fixes: right indexes, select only needed columns, avoid N+1 queries, keyset pagination instead of large OFFSET, batch writes.
- Keep statistics updated (ANALYZE); avoid functions on indexed columns in WHERE.
- Bigger levers: caching, read replicas, materialised views, denormalised read models.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | How do you find which queries are slow? | slow query log; pg_stat_statements / performance schema; APM traces; measure, don't guess |
| 2 | Fundamentals | Theory | Why avoid SELECT *? | fetches unnecessary data; more I/O and network; prevents covering index use; breaks when columns change |
| 3 | Fundamentals | Daily life | Explain query optimisation with a daily-life example. | shopping with a list organised by aisle instead of walking every aisle; you only pick what you need; fewer trips; the store map is the index |
| 4 | Fundamentals | Theory | What is the N+1 query problem? | one query for a list, then one per item; many round trips; fix with joins or batched IN queries; common with ORMs |
| 5 | Intermediate | Theory | Why is OFFSET pagination slow on deep pages, and what's the alternative? | database still reads and skips the offset rows; OFFSET 100000 reads 100k rows; keyset pagination: WHERE id > last_id LIMIT n; uses the index |
| 6 | Intermediate | Theory | Why can wrong row estimates produce bad plans? | planner picks join type and order from estimates; stale statistics mislead it; run ANALYZE; extended statistics for correlated columns |
| 7 | Intermediate | Scenario | A dashboard query aggregates 50 million rows on every page load. What do you do? | precompute with a materialised view or summary table; refresh periodically; cache the result; move analytics to a warehouse |
| 8 | Intermediate | Theory | Batch inserts vs row-by-row inserts? | row-by-row: one round trip each; batch/multi-row insert or COPY is much faster; fewer transactions; use bulk APIs for imports |
| 9 | Intermediate | Theory | How do joins affect performance? | join type: nested loop, hash, merge; indexes on join keys; join order matters; too many joins may need denormalisation |
| 10 | Advanced | Theory | What is a materialised view? | stored result of a query; fast reads; must be refreshed; good for expensive aggregates |
| 11 | Advanced | Scenario | A query is fast in development but slow in production. What could be different? | data size and distribution; missing indexes in production; stale statistics; concurrent load and locks |
| 12 | Advanced | Theory | When should you move a workload out of the main database? | heavy analytics: data warehouse; full-text search: Elasticsearch; caching hot reads: Redis; queues/logs: specialised stores |

### DB-8 · NoSQL databases

_Key-value, document, wide-column, graph, BASE, data modelling by access pattern, when to choose NoSQL_  
File: `db_nosql.json`

**Key points**

- NoSQL databases relax the relational model for scale, flexibility or special data shapes.
- Key-value (Redis, DynamoDB): fast lookups by key. Document (MongoDB): JSON documents with flexible fields. Wide-column (Cassandra): massive write-heavy data by partition key. Graph (Neo4j): relationships.
- Model data around access patterns (queries first), often denormalised; joins are limited.
- Many favour availability and partition tolerance with eventual consistency (BASE), often tunable.
- Choose SQL by default for relational data and transactions; NoSQL when the access pattern or scale clearly fits.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is NoSQL, and why did it appear? | non-relational databases; scale horizontally for huge data and traffic; flexible schemas; fit specific data shapes |
| 2 | Fundamentals | Theory | Name four types of NoSQL databases with an example each. | key-value: Redis; document: MongoDB; wide-column: Cassandra; graph: Neo4j |
| 3 | Fundamentals | Daily life | Explain a document database with a daily-life example. | a folder of forms where each form can have different fields; one form per customer with everything about them; no need for the same columns for all; easy to read one whole form |
| 4 | Fundamentals | Theory | What is BASE? | basically available; soft state; eventually consistent; contrast with ACID |
| 5 | Intermediate | Theory | How is data modelling different in NoSQL? | design around queries (access patterns); denormalise and embed related data; few or no joins; duplicate data for reads |
| 6 | Intermediate | Theory | When would you choose MongoDB over PostgreSQL? | flexible, evolving document shapes; data read as whole documents; horizontal scaling needs; PostgreSQL JSONB is often enough |
| 7 | Intermediate | Scenario | Store chat messages for millions of users. Which NoSQL type and why? | wide-column (Cassandra) or DynamoDB; partition by chat id, sort by time; huge write volume; simple access pattern |
| 8 | Intermediate | Theory | Embedding vs referencing in document databases? | embed: data read together, one-to-few; reference: large or shared data, one-to-many; embedding avoids joins; referencing avoids duplication and huge documents |
| 9 | Intermediate | Theory | What is a partition key, and why does it matter? | decides which node stores the item; even distribution avoids hot partitions; queries must include it for efficiency; choose by access pattern |
| 10 | Advanced | Theory | What are the trade-offs of eventual consistency for application developers? | reads may return stale data; need idempotent, conflict-tolerant logic; read-your-writes may need special handling; simpler scaling and availability |
| 11 | Advanced | Scenario | A social app needs 'friends of friends who like X'. Which database fits, and why? | graph database; multi-hop traversals are natural; SQL self-joins get slow; or precompute in batch |
| 12 | Advanced | Theory | Can NoSQL databases do transactions? | many support single-document atomic writes; MongoDB and DynamoDB support multi-document transactions with limits; costlier than SQL; design to keep updates within one item |

### DB-9 · Replication, partitioning and sharding (database view)

_Primary-replica, read replicas, replication lag, failover, partitioning tables, sharding keys, cross-shard queries_  
File: `db_replication_sharding.json`

**Key points**

- Replication copies data to other servers: high availability, read scaling, backups.
- Primary-replica: writes to the primary, reads can go to replicas; asynchronous replicas may lag.
- Partitioning splits a big table inside one database (by range like month, list, or hash): faster scans and easy dropping of old partitions.
- Sharding splits data across database servers by a shard key; queries without the key hit every shard.
- Try indexing, caching, replicas and partitioning before sharding.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is database replication? | copying data to other servers; survive server failure; spread read load; backups and reporting replicas |
| 2 | Fundamentals | Theory | What is the difference between partitioning and sharding? | partitioning: split a table into parts within one database; sharding: split data across multiple servers; both use a key; sharding scales writes and storage further |
| 3 | Fundamentals | Daily life | Explain read replicas with a daily-life example. | one teacher writes notes, several assistants hold photocopies; students read from any copy; only the teacher changes the notes; copies may be a few minutes behind |
| 4 | Fundamentals | Theory | What is replication lag? | delay before replicas get the latest writes; reads from replicas may be stale; grows under heavy write load; route critical reads to the primary |
| 5 | Intermediate | Scenario | A user updates their profile and immediately sees the old one. Why, and how do you fix it? | read hit a lagging replica; read your own writes from the primary; or wait for replica position; sticky routing after writes |
| 6 | Intermediate | Theory | What is table partitioning by date good for? | queries filtered by date scan only relevant partitions; drop old data quickly by dropping partitions; smaller indexes per partition; logs, events, orders |
| 7 | Intermediate | Theory | How do you choose a shard key? | most queries include it; spreads data and load evenly; keeps related data together; avoid monotonically increasing hot keys |
| 8 | Intermediate | Theory | What is failover? | promote a replica when the primary fails; automatic or manual; risk of losing un-replicated writes; clients must reconnect to the new primary |
| 9 | Intermediate | Theory | Synchronous vs asynchronous replication? | sync: no data loss, slower writes; async: fast, possible loss on failover; semi-sync as a middle ground; choose by durability needs |
| 10 | Advanced | Theory | What are the costs of sharding? | cross-shard queries and joins; distributed transactions; rebalancing data; more operational complexity |
| 11 | Advanced | Scenario | Your single PostgreSQL server is at its limit. What steps would you take before sharding? | optimise queries and indexes; cache and read replicas; partition big tables, archive old data; vertical scaling, then sharding (e.g. Citus) |
| 12 | Advanced | Theory | How does consistent hashing help with resharding? | keys mapped to a ring; adding a node moves only nearby keys; avoids rehashing everything; virtual nodes balance load |

### DB-10 · Views, stored procedures, triggers and functions

_Views, materialised views, stored procedures, triggers, user-defined functions, when to use logic in the database_  
File: `db_views_procedures.json`

**Key points**

- A view is a saved query that acts like a table; it simplifies queries and can restrict columns for security.
- A materialised view stores the result for speed and must be refreshed.
- Stored procedures/functions run logic inside the database: fewer round trips, but logic is harder to version, test and scale.
- Triggers run automatically on insert/update/delete (audit logs, updated_at); hidden side effects make debugging harder.
- Most modern apps keep business logic in the application and use the database for data integrity.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is a view? | a stored SELECT query; queried like a table; no data stored (normal view); simplifies and secures access |
| 2 | Fundamentals | Theory | What is a stored procedure? | a named program stored in the database; takes parameters, runs SQL and logic; called by applications; fewer round trips |
| 3 | Fundamentals | Daily life | Explain a database trigger with a daily-life example. | a doorbell camera that records automatically whenever the door opens; you don't press record; it reacts to an event; but surprises if you forgot it exists |
| 4 | Fundamentals | Theory | What is a trigger used for? | run code automatically on insert/update/delete; audit logs; maintain updated_at or derived columns; enforce complex rules |
| 5 | Intermediate | Theory | View vs materialised view? | view: query runs each time, always fresh; materialised: stored result, fast, may be stale; refresh on schedule or demand; choose by freshness vs speed |
| 6 | Intermediate | Theory | What are the downsides of putting business logic in stored procedures? | harder to version and test; vendor lock-in; scaling the database is harder than scaling app servers; logic split across places |
| 7 | Intermediate | Scenario | You need an audit trail of every change to the salaries table. How? | trigger writing old/new values to an audit table; or application-level auditing; or change data capture; store who and when |
| 8 | Intermediate | Theory | How can views help security? | expose only certain columns/rows; grant access to the view, not the table; hide sensitive data; simplify for analysts |
| 9 | Intermediate | Theory | Why can triggers make debugging hard? | hidden side effects; cascading triggers; performance cost on every write; document and use sparingly |
| 10 | Advanced | Scenario | When would you still choose a stored procedure? | heavy data processing close to the data; many round trips otherwise; batch jobs inside the database; legacy systems |
| 11 | Advanced | Theory | What is row-level security? | database policies filter rows per user; e.g. tenant_id = current user's tenant; enforced in the database; used by Supabase/PostgreSQL apps |
| 12 | Advanced | Theory | What is change data capture (CDC)? | streaming row changes from the database log; feeds search indexes, caches, warehouses; no app changes needed; Debezium with PostgreSQL/MySQL |

### DB-11 · Schema design, backups and recovery

_Designing a schema from requirements, migrations, backups (full, incremental, PITR), RPO/RTO, testing restores_  
File: `db_design_backup.json`

**Key points**

- Schema design: entities and relationships from requirements, keys and constraints, indexes for main queries, audit columns (created_at, updated_at).
- Change schemas with versioned, backwards-compatible migrations.
- Backups: full snapshots + incremental/WAL archiving enable point-in-time recovery (PITR).
- RPO = how much data you can lose; RTO = how long you can be down. Replication is not a backup (it copies deletions too).
- Test restores regularly; a backup you've never restored is a hope, not a backup.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What steps do you follow to design a database schema? | list entities and attributes from requirements; define relationships and keys; normalise, add constraints; add indexes for main queries |
| 2 | Fundamentals | Theory | Why are backups needed if you have replication? | replication copies mistakes and deletions instantly; corruption spreads; backups allow going back in time; both are needed |
| 3 | Fundamentals | Daily life | Explain backups and restore testing with a daily-life example. | keeping photocopies of important documents; if the originals burn, you have copies; check copies are readable before you need them; an unreadable copy is useless |
| 4 | Fundamentals | Theory | What is point-in-time recovery? | restore to any moment (before a bad delete); full backup + replay of the transaction log; needs WAL/binlog archiving; limited by retention |
| 5 | Intermediate | Theory | What are RPO and RTO? | RPO: maximum acceptable data loss (time); RTO: maximum acceptable downtime; drive backup frequency and setup; lower values cost more |
| 6 | Intermediate | Scenario | Design the schema for a simple interview-practice app (users, sessions, answers, reports). | users table; sessions(user_id, role, created_at, scores); turns/answers(session_id, question, transcript); reports as JSON or tables; indexes on user_id, created_at |
| 7 | Intermediate | Theory | Full vs incremental backups? | full: complete copy, simple restore, big; incremental: changes since the last backup, small; restore needs the chain; combine both |
| 8 | Intermediate | Theory | Why add created_at, updated_at and sometimes user_id/synced columns from the start? | auditing and debugging; sorting and incremental sync; needed later for features; costly to backfill |
| 9 | Intermediate | Scenario | A developer ran DELETE without WHERE on production. How do you recover? | stop writes if possible; point-in-time restore to just before; or restore backup to a separate instance and copy rows back; add safeguards (permissions, reviews) |
| 10 | Advanced | Theory | How do you store JSON in a relational database, and when is it appropriate? | JSON/JSONB columns; flexible parts that you don't query often (report details); can index JSONB fields; don't hide core relational data in JSON |
| 11 | Advanced | Theory | How do you test that backups work? | automated restore drills; verify data integrity; measure restore time vs RTO; document the procedure |
| 12 | Advanced | Scenario | How would you design for multi-tenant SaaS: shared tables, schema per tenant, or database per tenant? | shared tables + tenant_id: cheapest, needs strict filtering; schema per tenant: more isolation, more objects; database per tenant: strongest isolation, highest cost; choose by tenant count and isolation needs |
