# SpeakRight question bank

Generated from `backend/app/engine/topics/*.json` (the files the interviewer uses). Each topic is a
subject, not a fixed question: the AI interviewer writes the actual question for your level, and the
**key terms** guide its follow-ups and help speech-to-text spell technical words.
For **Analytical**, the key terms hint at the solution, and each puzzle also has a full verified solution
(in `analytical.json`) that only the interviewer and the report judge see, so correct answers are never marked wrong.

| Section | Topics | Intern | Junior | Mid | Senior |
|---|---|---|---|---|---|
| Backend | 20 | 7 | 13 | 16 | 14 |
| Frontend | 20 | 7 | 15 | 15 | 12 |
| AI / ML | 20 | 7 | 13 | 16 | 12 |
| System design | 20 | 8 | 9 | 16 | 12 |
| Low-level design | 20 | 7 | 13 | 15 | 11 |
| Analytical (puzzles) | 20 | 9 | 14 | 14 | 9 |
| Product | 20 | 6 | 14 | 17 | 13 |
| HR / Behavioural | 20 | 11 | 15 | 17 | 14 |
| Fundamentals (used in Real interview mode) | 20 | 13 | 16 | 11 | 8 |

## Backend

| # | Topic | Levels | Key terms |
|---|---|---|---|
| 1 | HTTP basics | I, J | methods, status codes, headers, what happens in a request |
| 2 | REST API design | I, J, M | resources, HTTP methods, status codes, versioning, idempotency |
| 3 | SQL fundamentals | I, J | joins, GROUP BY, primary and foreign keys, normalisation |
| 4 | Database indexing | J, M, S | B-tree indexes, when an index helps or hurts, composite indexes, EXPLAIN |
| 5 | SQL vs NoSQL | J, M, S | data model, consistency, scaling, choosing for a use case |
| 6 | Transactions and isolation | J, M, S | ACID, isolation levels, dirty reads, lost updates |
| 7 | Caching | J, M, S | where to cache, invalidation, TTLs, cache stampede, Redis |
| 8 | Authentication and authorization | I, J, M | sessions vs tokens, JWT pitfalls, OAuth, password hashing |
| 9 | API security | J, M, S | SQL injection, input validation, rate limiting, secrets handling |
| 10 | Concurrency and race conditions | M, S | locks, optimistic concurrency, async I/O, deadlocks |
| 11 | Message queues and background jobs | M, S | why async processing, retries, at-least-once delivery, idempotent consumers |
| 12 | Scaling a service | M, S | horizontal vs vertical, load balancing, statelessness, bottlenecks |
| 13 | System design: a URL shortener or rate limiter | M, S | requirements, data model, APIs, scaling, trade-offs |
| 14 | Monolith vs microservices | S | when to split, service boundaries, distributed failures, data ownership |
| 15 | Logging, metrics and tracing | M, S | what to log, alerts, finding a slow endpoint |
| 16 | Testing a backend | I, J, M | unit vs integration tests, mocking, what to test first |
| 17 | Git and code review | I, J | branches, merge conflicts, what you look for in a review |
| 18 | Debugging a production issue *(behavioural)* | J, M, S | logs, metrics, reproducing, root cause, what you changed after |
| 19 | A backend project you built *(behavioural)* | I, J, M, S | architecture, your role, a hard decision, the result in numbers |
| 20 | A technical decision you had to defend *(behavioural)* | M, S | options considered, trade-offs, how you convinced others, outcome |

## Frontend

| # | Topic | Levels | Key terms |
|---|---|---|---|
| 1 | HTML and CSS basics | I, J | semantic tags, box model, specificity, units |
| 2 | JavaScript fundamentals | I, J | let/const/var, closures, this, == vs === |
| 3 | The JavaScript event loop | J, M, S | call stack, task and microtask queues, async/await |
| 4 | DOM and events | I, J | event bubbling, delegation, preventing default |
| 5 | How the browser renders a page | J, M, S | DOM, CSSOM, layout, paint, reflow, what makes pages slow |
| 6 | CSS layout | I, J, M | flexbox vs grid, responsive design, media queries |
| 7 | Components, props and state | I, J | props vs state, lifting state up, controlled inputs |
| 8 | Component re-rendering | J, M, S | why components re-render, memoization, keys in lists |
| 9 | Hooks and side effects | J, M | useEffect dependencies, cleanup, custom hooks, stale closures |
| 10 | State management | J, M, S | local vs global state, props drilling, when to use a store |
| 11 | Calling APIs from the frontend | J, M | loading and error states, caching, race conditions, CORS |
| 12 | Web performance | M, S | Core Web Vitals, code splitting, lazy loading, image optimisation |
| 13 | Accessibility | J, M, S | semantic HTML, ARIA, keyboard navigation, contrast |
| 14 | Frontend security | M, S | XSS, CSRF, storing tokens, content security policy |
| 15 | Testing frontend code | J, M | unit vs component vs end-to-end tests, what to test |
| 16 | Frontend architecture at scale | S | folder structure, design systems, micro-frontends, shared components |
| 17 | Server vs client rendering | M, S | SSR, CSR, static generation, SEO, hydration |
| 18 | A tricky UI bug you fixed *(behavioural)* | I, J, M, S | how you found it, tools used, the fix, how you prevented it |
| 19 | A frontend project you built *(behavioural)* | I, J, M, S | your role, a design decision, trade-offs, measurable result |
| 20 | Working with designers *(behavioural)* | M, S | disagreeing on a design, feasibility, the outcome |

## AI / ML

| # | Topic | Levels | Key terms |
|---|---|---|---|
| 1 | Supervised vs unsupervised learning | I, J | examples, labels, classification vs regression |
| 2 | Train, validation and test sets | I, J, M | why split, cross-validation, data leakage |
| 3 | Bias, variance and overfitting | I, J, M | symptoms, regularisation, validation curves |
| 4 | Choosing evaluation metrics | J, M, S | precision vs recall, F1, ROC-AUC, imbalanced data |
| 5 | Data preparation and features | I, J, M | missing values, scaling, encoding, outliers |
| 6 | Classic models | I, J | linear regression, decision trees, random forests, when to use which |
| 7 | Neural network basics | J, M | layers, activation functions, backpropagation, loss |
| 8 | Training problems | M, S | learning rate, vanishing gradients, debugging a model that won't learn |
| 9 | How transformers work | J, M, S | attention, tokens, context window, why they replaced RNNs |
| 10 | Embeddings and similarity search | J, M | what an embedding is, cosine similarity, vector databases |
| 11 | Retrieval-augmented generation | J, M, S | chunking, retrieval quality, evaluating answers, failure cases |
| 12 | Evaluating and improving LLM output | M, S | hallucinations, prompt design, test sets, guardrails |
| 13 | Fine-tuning vs prompting | M, S | when to fine-tune, LoRA, data needed, costs |
| 14 | Deploying a model | M, S | latency, batching, monitoring, data drift |
| 15 | ML system design | S | design a recommendation or fraud system end to end: data, model, serving, feedback |
| 16 | Bias and responsible AI | M, S | biased data, fairness checks, explaining predictions |
| 17 | Python for data work | I, J | pandas, NumPy vectorisation, handling large files |
| 18 | An experiment that didn't work *(behavioural)* | J, M, S | what you expected, what happened, what you learned |
| 19 | An ML or AI project you built *(behavioural)* | I, J, M, S | problem, data, model choice, result in numbers |
| 20 | Explaining a model to non-technical people *(behavioural)* | M, S | how you explained results, trade-offs, the decision they made |

## System design

| # | Topic | Levels | Key terms |
|---|---|---|---|
| 1 | Back-of-the-envelope estimation | I, J, M | users, QPS, storage per day, bandwidth, peak vs average |
| 2 | API design for a service | I, J | REST endpoints, pagination, versioning, idempotent writes |
| 3 | Caching | I, J, M | cache-aside, TTL, invalidation, CDN, hot keys |
| 4 | Load balancing | I, J, M | round robin, health checks, sticky sessions, L4 vs L7 |
| 5 | Scaling a database | J, M, S | replication, read replicas, sharding, partition key |
| 6 | Message queues | I, J, M | Kafka, RabbitMQ, async processing, retries, back-pressure |
| 7 | Monitoring and reliability | I, J, M | metrics, logs, tracing, alerts, SLOs |
| 8 | Design a URL shortener | I, J, M | base62 keys, key generation, redirects, read-heavy, caching |
| 9 | Design a notification service | I, J, M | queues, retries, push email SMS providers, idempotency |
| 10 | Design a rate limiter | M, S | token bucket, sliding window, Redis counters, distributed limits |
| 11 | Design a chat system | M, S | WebSockets, message fan-out, delivery receipts, presence |
| 12 | Design a news feed | M, S | fan-out on write vs read, ranking, caching, celebrity users |
| 13 | Design file storage like Dropbox | M, S | chunking, deduplication, sync, metadata database, object storage |
| 14 | Design search autocomplete | M, S | trie, top-k suggestions, caching, updating counts |
| 15 | Design a ticket booking system | M, S | seat locking, concurrency, double booking, payments |
| 16 | Consistency trade-offs | M, S | CAP theorem, eventual consistency, quorum reads and writes |
| 17 | Design a web crawler | M, S | URL frontier, politeness, deduplication, distributed workers |
| 18 | Design video streaming | S | CDN, transcoding, adaptive bitrate, storage costs |
| 19 | Design ride sharing | S | geohash or quadtree, driver matching, location updates |
| 20 | Design a payment system | S | idempotency keys, ledger, exactly-once, reconciliation |

## Low-level design

| # | Topic | Levels | Key terms |
|---|---|---|---|
| 1 | OOP basics | I, J | encapsulation, inheritance, polymorphism, abstraction |
| 2 | Interfaces vs abstract classes | I, J | contracts, default behaviour, when to use which |
| 3 | Class relationships | I, J | association, aggregation, composition, UML class diagrams |
| 4 | SOLID principles | I, J, M, S | single responsibility, open closed, Liskov, interface segregation, dependency inversion |
| 5 | Composition vs inheritance | J, M | has-a vs is-a, flexibility, fragile base class |
| 6 | Design a library management system | I, J | books, members, loans, fines, classes and relationships |
| 7 | Design snake and ladder | I, J | board, players, dice, game loop, extensibility |
| 8 | Design a parking lot | I, J, M | spots, vehicles, levels, allocation strategy, tickets |
| 9 | Creational patterns | J, M, S | factory, builder, singleton and its pitfalls |
| 10 | Design an LRU cache | J, M, S | hash map plus doubly linked list, get and put in O(1), interface |
| 11 | Design a vending machine | J, M | state pattern, inventory, payment, change |
| 12 | Design a logging framework | J, M, S | log levels, appenders, formatters, chain of responsibility |
| 13 | Design a notification module | J, M | observer pattern, channels, templates, retries |
| 14 | Behavioural patterns | M, S | strategy, observer, command, when each fits |
| 15 | Design an elevator system | M, S | elevator state, request scheduling, direction, multiple cars |
| 16 | Design an expense-sharing app | M, S | users, groups, expenses, balances, simplifying debts |
| 17 | Design a chess game | M, S | board, pieces, move validation, polymorphism, game state |
| 18 | Design movie ticket booking | M, S | shows, seats, booking, seat locking, payment flow |
| 19 | Design a rate limiter class | M, S | interface, token bucket class, thread safety, configuration |
| 20 | Concurrency in object design | M, S | thread safety, locks, immutability, race conditions |

## Analytical (puzzles)

| # | Topic | Levels | Key terms |
|---|---|---|---|
| 1 | Measure 4 litres with a 3-litre and a 5-litre jug | I, J | fill, pour, empty steps; state after each step |
| 2 | Measure 45 minutes with two ropes that each burn in one hour unevenly | I, J, M | light one rope from both ends, the other from one end |
| 3 | Three switches, one bulb in another room, one visit | I, J | use heat: leave one on, switch it off, check warm bulb |
| 4 | Find the heavier ball among 8 with two weighings | I, J | split into groups of 3, 3 and 2 |
| 5 | Wolf, goat and cabbage river crossing | I, J | the goat goes first and comes back once |
| 6 | 100 doors toggled on 100 passes: which stay open | I, J, M | doors with an odd number of divisors, perfect squares |
| 7 | Find the missing number from 1 to n in an array | I, J, M | sum formula or XOR, O(n) time, O(1) memory |
| 8 | Tower of Hanoi: how many moves for n disks | I, J, M | recursion, 2 to the power n minus 1 |
| 9 | Angle between clock hands at 3:15 | I, J | hour hand moves half a degree per minute |
| 10 | Four people cross a bridge at night with one torch (1, 2, 5, 10 minutes) | J, M | send the two slowest together, 17 minutes |
| 11 | Cover a chessboard with two opposite corners removed using dominoes | J, M, S | colouring argument, each domino covers one black and one white |
| 12 | Count the trailing zeros in 100 factorial | J, M | count factors of 5, 25 adds one more |
| 13 | Detect a cycle in a linked list without extra memory | J, M, S | Floyd's tortoise and hare, slow and fast pointers |
| 14 | Find the duplicate in an array of n plus 1 numbers from 1 to n | J, M, S | constant memory, cycle detection on indices, or binary search on values |
| 15 | Two eggs and 100 floors: find the highest safe floor | M, S | minimise worst-case drops, decreasing steps, 14 drops |
| 16 | Find the 3 fastest of 25 horses using a 5-lane track | M, S | no timer, 7 races, eliminate by group ranking |
| 17 | Find 1 poisoned bottle among 1000 with 10 testers in one round | M, S | binary encoding, each tester is one bit |
| 18 | Prisoners in a line guess their hat colours | M, S | the first one says the parity of what they see |
| 19 | Five pirates divide 100 gold coins | M, S | backward induction from two pirates |
| 20 | Find the fake coin among 12 (heavier or lighter) in 3 weighings | S | groups of 4, track which coins could be heavy or light |

## Product

| # | Topic | Levels | Key terms |
|---|---|---|---|
| 1 | What a product manager does | I, J | the role, who you work with, how you measure success |
| 2 | A product you love and how you'd improve it | I, J, M | users, problem it solves, one concrete improvement |
| 3 | Understanding users | I, J, M | interviews, surveys, data, turning insights into decisions |
| 4 | Prioritising features | J, M, S | frameworks like RICE, saying no, trade-offs |
| 5 | Defining success metrics | J, M, S | north star, leading vs lagging, guardrail metrics |
| 6 | Designing a product for a user group | I, J, M | pick users, pain points, solution, MVP |
| 7 | Scoping an MVP | J, M | what to cut, how you'd validate it, timeline |
| 8 | A/B testing | J, M, S | hypothesis, sample size, reading results, pitfalls |
| 9 | Investigating a sudden metric drop | M, S | structured diagnosis: data issue, segment, external cause |
| 10 | Building a roadmap | M, S | goals, dependencies, communicating changes |
| 11 | Pricing and monetisation | M, S | free vs paid tiers, willingness to pay, experiments |
| 12 | Product strategy and competition | S | market, positioning, where to play, how to win |
| 13 | A market-sizing estimate | I, J, M | structure, assumptions, sanity checks |
| 14 | Technical understanding for PMs | J, M | APIs, technical debt, working with engineering estimates |
| 15 | Managing stakeholders *(behavioural)* | J, M, S | conflicting requests, alignment, communication |
| 16 | A product or feature you launched *(behavioural)* | J, M, S | problem, your role, result in numbers, what you'd change |
| 17 | Working with engineers on a trade-off *(behavioural)* | J, M, S | scope vs time vs quality, how you decided |
| 18 | A feature that failed *(behavioural)* | M, S | how you knew, what you learned, what you did next |
| 19 | Aligning a team on a vision *(behavioural)* | S | disagreement, how you got buy-in, the outcome |
| 20 | A project you drove end to end *(behavioural)* | I, J, M, S | goal, your decisions, obstacles, measurable result |

## HR / Behavioural

| # | Topic | Levels | Key terms |
|---|---|---|---|
| 1 | Tell me about yourself *(behavioural)* | I, J, M, S | short story: background, strengths, why this role |
| 2 | Why this company and role *(behavioural)* | I, J, M, S | specific reasons, career goals |
| 3 | Strengths and weaknesses *(behavioural)* | I, J, M, S | honest weakness with a real improvement plan |
| 4 | Working in a team *(behavioural)* | I, J, M | your specific contribution to a team result |
| 5 | Disagreement in a team *(behavioural)* | I, J, M, S | the situation, what you did, how it ended |
| 6 | A failure or mistake *(behavioural)* | I, J, M, S | ownership, what you changed afterwards |
| 7 | Working under a tight deadline *(behavioural)* | I, J, M | prioritising, communicating, the outcome |
| 8 | Learning something new quickly *(behavioural)* | I, J, M | approach, resources, how fast, what you built |
| 9 | Receiving difficult feedback *(behavioural)* | I, J, M | how you reacted, what you improved |
| 10 | A university or personal project *(behavioural)* | I, J | goal, your part, a problem you solved, what you'd do differently |
| 11 | Taking initiative *(behavioural)* | J, M, S | something you started without being asked, the result |
| 12 | Juggling competing priorities *(behavioural)* | J, M, S | how you decided, who you told, what you dropped |
| 13 | Leading without authority *(behavioural)* | M, S | influencing peers, aligning people, the result |
| 14 | Mentoring or growing others *(behavioural)* | M, S | who, how, what changed for them |
| 15 | A difficult stakeholder or client *(behavioural)* | M, S | their concern, how you handled it, the outcome |
| 16 | Working with unclear requirements *(behavioural)* | J, M, S | how you got clarity, decisions you made, the risk |
| 17 | A hard decision with incomplete information *(behavioural)* | S | options, trade-offs, how you decided, the result |
| 18 | Handling an underperforming teammate *(behavioural)* | S | what you noticed, the conversation, the outcome |
| 19 | Working remotely and communicating clearly *(behavioural)* | J, M, S | async updates, time zones, avoiding misunderstandings |
| 20 | Where you see yourself in five years *(behavioural)* | I, J, M | realistic goals linked to this role |

## Fundamentals (used in Real interview mode)

| # | Topic | Levels | Key terms |
|---|---|---|---|
| 1 | Time and space complexity | I, J | Big-O of common operations, comparing two approaches |
| 2 | Arrays and strings | I, J | two pointers, sliding window, reversing, duplicates |
| 3 | Hash maps and sets | I, J, M | how hashing works, collisions, when a hash map beats a list |
| 4 | Linked lists, stacks and queues | I, J | when to use each, typical operations and their cost |
| 5 | Recursion | I, J | base case, call stack, recursion vs iteration |
| 6 | Sorting and binary search | I, J | how quicksort or merge sort works, binary search conditions |
| 7 | Trees and graphs | J, M | BFS vs DFS, binary search trees, a real use case |
| 8 | Database joins and keys | I, J | inner vs left join, primary and foreign keys, a query example |
| 9 | Normalisation | I, J, M | why normalise, 1NF to 3NF, when to denormalise |
| 10 | How a database index works | I, J, M | B-tree, why lookups get faster, the cost on writes |
| 11 | Object-oriented principles | I, J | encapsulation, inheritance vs composition, polymorphism |
| 12 | Processes and threads | J, M | difference, shared memory, race conditions |
| 13 | Networking basics | J, M, S | TCP vs UDP, DNS, what happens when you open a URL |
| 14 | How a modern web app is built | M, S | client, API, database, CDN, caching layers |
| 15 | System design fundamentals | M, S | load balancers, replication, sharding, queues |
| 16 | Distributed systems | S | CAP theorem, consistency models, failure handling |
| 17 | Reliability and availability | S | SLAs, redundancy, graceful degradation, incident response |
| 18 | An estimation problem | I, J, M, S | e.g. how much storage a photo app needs per year; structure, assumptions, sanity check |
| 19 | Solving an unfamiliar problem *(behavioural)* | I, J, M, S | how you break it down, what you try first, how you verify |
| 20 | A systematic debugging approach | I, J, M, S | reproduce, isolate, hypothesise, verify; a real example |

Levels: I = intern, J = junior, M = mid, S = senior.
