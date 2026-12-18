# Technical prep: DSA

_Generated from `backend/app/learn/tech/dsa/` (edit the JSON, then re-run `scripts/tech_bank_md.py`)._

Time complexity, core data structures and problem-solving patterns: when to use each, why, its trade-offs, complexity and where it's used in real software. Concepts, not coding.

26 topics, 305 questions. Each question: depth, type, and the points a good answer covers (the judge's checklist).

## Contents

- **1. Time complexity**: TC-1 Time and space complexity (Big-O), TC-2 Analysing code: loops, recursion and data-structure costs
- **2. Data structures**: DS-2 Arrays and strings, DS-3 Hash maps and sets, DS-4 Linked lists, DS-5 Stacks and queues, DS-6 Trees and binary search trees, DS-7 Heap / priority queue, DS-8 Graphs: representation and basics, DS-9 Trie (prefix tree)
- **3. Patterns: arrays and lists**: P-1 Two pointers, P-2 Fast and slow pointers, P-3 Sliding window, P-4 Kadane's algorithm, P-5 Prefix sum, P-6 Merge intervals, P-7 In-place reversal of a linked list, P-8 Stack pattern (monotonic stack)
- **4. Patterns: search, recursion, trees, graphs, DP, greedy**: P-9 Binary search (and binary search on the answer), P-10 Recursion and backtracking, P-11 Tree patterns, P-12 Graph patterns: BFS, DFS, cycles, topological sort, P-13 Shortest paths and minimum spanning trees, P-14 Dynamic programming, P-15 Greedy algorithms, P-16 Bit manipulation

---

## 1. Time complexity

### TC-1 · Time and space complexity (Big-O)

_Time and space complexity, best/average/worst case, amortised cost, how to compare approaches_  
File: `dsa_big_o.json`

**Key points**

- Big-O describes how running time or memory grows as input size n grows, ignoring constants.
- Common orders: O(1) < O(log n) < O(n) < O(n log n) < O(n^2) < O(2^n) < O(n!).
- Worst, average and best case can differ (quicksort: O(n log n) average, O(n^2) worst).
- Amortised cost: an occasional expensive step spread over many cheap ones (dynamic array append is O(1) amortised).
- Space complexity counts extra memory, including the recursion stack. Often you trade space for time.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What does Big-O notation tell you, and why do we drop constants? | growth of time/memory as input grows; describes the worst-case trend for large n; constants depend on hardware and matter less at scale; lets you compare algorithms independent of the machine |
| 2 | Fundamentals | Theory | Order these from fastest to slowest growth: O(n log n), O(1), O(n^2), O(log n), O(n), O(2^n). | O(1); O(log n); O(n); O(n log n); O(n^2); O(2^n) |
| 3 | Fundamentals | Daily life | Give daily-life examples of O(1), O(n) and O(log n) work. | O(1): opening a page when you know the page number; O(n): checking every item in a bag for your keys; O(log n): finding a word in a dictionary by halving; doubling the input changes each differently |
| 4 | Fundamentals | Theory | What is the difference between time complexity and space complexity? | time: number of steps as n grows; space: extra memory used; recursion stack counts as space; you can often trade one for the other |
| 5 | Intermediate | Theory | What are best, average and worst case? Give an example where they differ. | best: luckiest input, average: typical, worst: hardest; quicksort: O(n log n) average, O(n^2) worst; linear search: best O(1), worst O(n); interviews usually ask worst case, mention average when it matters |
| 6 | Intermediate | Theory | What is amortised complexity? Explain with a dynamic array (ArrayList) append. | most appends are O(1); when full, the array doubles and copies: O(n); doubling makes the copies rare; total cost over n appends is O(n), so O(1) per append on average |
| 7 | Intermediate | Theory | Why is a nested loop over the same array usually O(n^2), and when is it not? | inner loop runs up to n times for each of n outer iterations; n x n steps; not O(n^2) if the inner loop is bounded by a constant or shrinks overall (e.g. two pointers); two pointers move only forward: O(n) total |
| 8 | Intermediate | Scenario | Your solution is O(n^2) and n is 10^5. Will it pass a 1-second limit? How do you reason about it? | 10^10 operations, far too many; about 10^8 simple operations per second as a rule of thumb; need O(n log n) or O(n); look for sorting, hashing, two pointers or prefix sums |
| 9 | Intermediate | Theory | Why is binary search O(log n)? | each step halves the search space; after k steps n/2^k elements remain; stops when 1 remains: k = log2 n; 1 million elements: about 20 steps |
| 10 | Advanced | Theory | What is the space complexity of a recursive DFS on a tree, and why? | recursion stack holds one frame per level; O(h) where h is the tree height; balanced tree: O(log n), skewed tree: O(n); deep recursion can overflow the stack: use an explicit stack |
| 11 | Advanced | Scenario | You can make a function faster by using a hash map that takes O(n) extra memory. When is that trade-off worth it? | time usually matters more than memory for user-facing work; fine when n fits comfortably in memory; not on memory-limited devices or huge data; mention the trade-off explicitly in interviews |
| 12 | Advanced | Theory | Why is an O(n log n) sort the best possible for comparison-based sorting, and how do counting/radix sort beat it? | comparison sorts need at least log(n!) ~ n log n comparisons; counting/radix sort don't compare, they use the key values; work in O(n + k) when the value range k is small; trade-off: extra memory, only for integers/fixed-size keys |

### TC-2 · Analysing code: loops, recursion and data-structure costs

_Counting loops, recursion recurrences, master theorem intuition, the cost of every common operation_  
File: `dsa_complexity_analysis.json`

**Key points**

- Loops: sequential blocks add (O(n) + O(n) = O(n)); nested loops multiply (O(n x m)); a loop that halves/doubles is O(log n).
- Recursion: write the recurrence. T(n) = T(n/2) + O(1) -> O(log n) (binary search); 2T(n/2) + O(n) -> O(n log n) (merge sort); T(n-1) + T(n-2) -> O(2^n) (naive Fibonacci).
- Recursion tree: work per level x number of levels. Memoisation removes repeated subproblems (2^n -> n).
- Operation costs to know by heart: array index O(1), array search O(n), hash map O(1) avg, BST/TreeMap O(log n), heap push/pop O(log n), heap peek O(1), sorting O(n log n), BFS/DFS O(V + E).
- Input size hints: n <= 20 -> exponential OK; n <= 10^3 -> O(n^2); n <= 10^5-10^6 -> O(n log n) or O(n).

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | How do you find the complexity of code with two loops one after another vs one inside the other? | one after another: add, O(n) + O(n) = O(n); nested: multiply, O(n x m); keep only the biggest term; drop constants |
| 2 | Fundamentals | Theory | Why is a loop like 'i = i * 2 until n' O(log n)? | i doubles each step; after k steps i = 2^k; stops when 2^k >= n, so k = log2 n; same for halving loops |
| 3 | Fundamentals | Daily life | Use a daily-life example to explain why O(n^2) work becomes painful as n grows. | everyone in a room shaking hands with everyone else; 10 people: ~45 handshakes, 1,000 people: ~500,000; doubling people quadruples the work; compared to each person just saying their name once: O(n) |
| 4 | Fundamentals | Theory | State the time complexity of: array index, hash map lookup, BST search (balanced), heap push, heap peek, sorting. | array index O(1); hash map lookup O(1) average; balanced BST search O(log n); heap push O(log n), peek O(1); sorting O(n log n) |
| 5 | Intermediate | Theory | What is a recurrence relation? Give the recurrence and complexity of binary search and merge sort. | expresses T(n) in terms of smaller inputs; binary search: T(n) = T(n/2) + O(1) -> O(log n); merge sort: T(n) = 2T(n/2) + O(n) -> O(n log n); solve by recursion tree or master theorem |
| 6 | Intermediate | Theory | Why is naive recursive Fibonacci O(2^n), and how does memoisation fix it? | each call makes two more calls; the same subproblems are recomputed many times; memoisation stores each result once; n distinct subproblems -> O(n) |
| 7 | Intermediate | Theory | How does a recursion tree help you find complexity? Use merge sort as the example. | draw calls as a tree; work per level: O(n) (merging); number of levels: log n; total = work per level x levels = O(n log n) |
| 8 | Intermediate | Theory | What is the time complexity of BFS/DFS on a graph, and why V + E? | each vertex is visited once: O(V); each edge is checked once (twice if undirected): O(E); total O(V + E) with an adjacency list; adjacency matrix makes it O(V^2) |
| 9 | Intermediate | Scenario | Input size n = 10^5. Which complexities are acceptable, and which are not? | ~10^8 simple operations per second rule of thumb; O(n log n) ~ 1.7 x 10^6: fine; O(n) fine; O(n^2) = 10^10: too slow |
| 10 | Intermediate | Scenario | n is at most 20. Why is an O(2^n) brute force acceptable here, and what does the constraint hint at? | 2^20 is about 1 million; fits easily in time; hints at subsets/bitmasks/backtracking; constraints tell you the intended complexity |
| 11 | Advanced | Theory | What does the master theorem say (intuition), for T(n) = aT(n/b) + f(n)? | compare f(n) with n^(log_b a); if f(n) is smaller: leaves dominate, T = n^(log_b a); if equal: T = n^(log_b a) x log n; if f(n) is bigger: root dominates, T = f(n) |
| 12 | Advanced | Theory | Why is building a heap O(n) and not O(n log n)? | sift-down from the bottom up; most nodes are near the leaves and move only a little; sum of heights is O(n); inserting one by one would be O(n log n) |
| 13 | Advanced | Theory | What is the complexity of backtracking that generates all permutations or all subsets? | subsets: 2^n subsets, O(n x 2^n) to output them; permutations: n! of them, O(n x n!); pruning reduces it in practice, not the worst case; only feasible for small n |
| 14 | Advanced | Scenario | Two solutions: O(n log n) with a small constant vs O(n) with a huge constant and lots of memory. How do you choose? | Big-O is about growth, constants matter in practice; for realistic n the O(n log n) may be faster; memory use and cache behaviour matter; measure (benchmark) with real input sizes |

---

## 2. Data structures

### DS-2 · Arrays and strings

_Contiguous memory, indexing, dynamic arrays, string immutability, common operation costs_  
File: `dsa_arrays_strings.json`

**Key points**

- An array stores elements in contiguous memory, so index access is O(1) and iteration is cache friendly.
- Insert/delete in the middle is O(n) because elements shift. Appending to a dynamic array is O(1) amortised.
- Strings are arrays of characters; in Java/Python they are immutable, so repeated concatenation creates new copies (use a builder/join).
- Most array patterns (two pointers, sliding window, prefix sum, binary search) exist to avoid O(n^2) scans.
- 2D arrays (matrices) are arrays of arrays; grids are often treated as graphs.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | Why is accessing arr[i] O(1)? | elements are contiguous in memory; address = start + i x element size; one calculation, no searching; same for any i |
| 2 | Fundamentals | Theory | What is the cost of inserting or deleting in the middle of an array, and why? | O(n); elements after the position must shift; appending at the end is O(1) amortised; linked lists avoid shifting but lose O(1) indexing |
| 3 | Fundamentals | Daily life | Explain an array and its insert cost with a daily-life example. | a row of numbered seats in a cinema; finding seat 12 is instant (index); inserting a person in the middle makes everyone shift one seat; adding at the end is easy if seats are free |
| 4 | Fundamentals | Theory | What is a dynamic array, and how does it grow? | array that resizes automatically (ArrayList, Python list, vector); when full, allocate about double and copy; copy is O(n) but rare; append is O(1) amortised |
| 5 | Intermediate | Theory | Why is building a string with += in a loop slow in Java or Python, and what should you do? | strings are immutable; each += creates a new string and copies: O(n^2) total; use StringBuilder or ''.join(list); O(n) total |
| 6 | Intermediate | Theory | Compare arrays and linked lists. | array: O(1) index, cache friendly, costly middle inserts; linked list: O(1) insert/delete at a known node, O(n) access; linked list uses extra memory for pointers; arrays are faster in practice for most workloads |
| 7 | Intermediate | Scenario | You need to check if two strings are anagrams. What approaches exist and what are their complexities? | sort both and compare: O(n log n); count characters with an array of 26 or a hash map: O(n); lengths must match first; counting is faster, uses O(1) extra space for fixed alphabet |
| 8 | Intermediate | Scenario | Where are arrays used in real systems, and why? | image pixels, audio samples (contiguous, fast); buffers in networking and files; database pages and columns (columnar storage); anything needing fast index access and cache efficiency |
| 9 | Intermediate | Theory | How do you rotate an array by k positions in O(n) time and O(1) extra space (idea only)? | k = k mod n; reverse the whole array; reverse the first k and the rest separately; each element moves a constant number of times |
| 10 | Advanced | Theory | Why are arrays faster than linked lists in practice even when Big-O is the same? | CPU cache loads neighbouring memory together; arrays are contiguous, linked nodes are scattered; fewer cache misses; less memory overhead per element |
| 11 | Advanced | Scenario | You have a 1 GB log file and need the 10 most common lines. Can you load it into an array? What would you do? | may not fit in memory; stream line by line; count with a hash map (or hashes of lines), then heap of size 10; if counts don't fit: split into chunks by hash, count each |
| 12 | Advanced | Theory | How is a 2D matrix stored in memory, and why does loop order matter? | row-major (C, Java arrays of rows, NumPy default) stores rows contiguously; looping row by row walks memory sequentially; column-first loops jump around and miss cache; can be several times slower for big matrices |

### DS-3 · Hash maps and sets

_Hash functions, collisions, load factor, O(1) average lookups, counting and lookup patterns_  
File: `dsa_hashing.json`

**Key points**

- A hash map stores key -> value pairs; a hash function turns the key into a bucket index, giving O(1) average insert/lookup/delete.
- Collisions (two keys, same bucket) are handled by chaining (lists) or open addressing (probing).
- When the load factor gets high, the table resizes and rehashes (O(n) once, amortised O(1)). Worst case with many collisions: O(n).
- Hash sets store keys only: fast membership checks and de-duplication.
- Patterns: frequency counting, 'have I seen this before', complement lookup (two sum), grouping (anagrams), caching/memoisation. No ordering: use a tree map if you need sorted keys.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is a hash map, and why are lookups O(1) on average? | stores key-value pairs; hash function maps key to a bucket index; direct jump to the bucket, no scanning; average O(1) insert, lookup, delete |
| 2 | Fundamentals | Theory | What is a hash collision, and how is it handled? | two keys map to the same bucket; chaining: a list/tree in each bucket; open addressing: probe the next free slot; good hash functions and resizing keep collisions rare |
| 3 | Fundamentals | Daily life | Give a daily-life example of a hash map. | a library catalogue: book title points straight to its shelf; or a phone contact list: name to number; you don't search every shelf; two books on the same shelf = collision |
| 4 | Fundamentals | Theory | When would you use a hash set instead of a hash map? | only need to know if something exists; remove duplicates; visited sets in graph traversal; no value attached to the key |
| 5 | Intermediate | Pattern | Explain the 'two sum' pattern with a hash map. Why is it faster than checking all pairs? | for each number, look up target - number in the map; store numbers seen so far; O(n) instead of O(n^2); trades O(n) memory for speed |
| 6 | Intermediate | Pattern | How do you find the first non-repeating character in a string? What is the complexity? | first pass: count each character in a map/array; second pass: first character with count 1; O(n) time; O(1) space for a fixed alphabet |
| 7 | Intermediate | Theory | What is the load factor, and why does a hash map resize? | entries divided by buckets; high load factor means more collisions and slower lookups; resize (e.g. at 0.75) to about double and rehash all keys; rehash is O(n) but rare: amortised O(1) |
| 8 | Intermediate | Theory | Hash map vs balanced tree map (TreeMap): when would you pick each? | hash map: O(1) average, no order; tree map: O(log n), keys kept sorted; tree map for range queries, min/max, ordered iteration; hash map for plain fast lookups |
| 9 | Intermediate | Scenario | Group a list of words into anagram groups. What key would you use in the hash map? | the sorted word, or a 26-count signature; all anagrams share the same key; map key -> list of words; O(n x k log k) with sorting, O(n x k) with counts |
| 10 | Advanced | Theory | What makes a good hash function, and what happens with a bad one? | spreads keys uniformly; fast to compute, deterministic; bad hash puts many keys in few buckets; lookups degrade to O(n); attackers can exploit this (hash flooding) |
| 11 | Advanced | Theory | Why must keys in a hash map be immutable (or not change while stored)? | the bucket is chosen from the key's hash at insert time; if the key changes, its hash changes; the entry can't be found any more; in Java, equals and hashCode must be consistent |
| 12 | Advanced | Scenario | Where are hash maps used in real systems? | caches (Redis, memoisation); database hash indexes and hash joins; counting/deduplication in analytics; compiler symbol tables, routing tables, sessions |

### DS-4 · Linked lists

_Singly/doubly linked lists, operations and costs, sentinel nodes, real-world uses_  
File: `dsa_linked_lists.json`

**Key points**

- A linked list is a chain of nodes; each node holds a value and a pointer to the next (and previous, in a doubly linked list).
- Insert/delete at a known node is O(1); finding the i-th element is O(n). No contiguous memory.
- Dummy (sentinel) head nodes simplify edge cases like deleting the first node.
- Patterns on linked lists: fast & slow pointers, in-place reversal, merging.
- Real use: LRU cache (hash map + doubly linked list), undo history, OS free lists, adjacency lists.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is a linked list, and how does it differ from an array? | nodes connected by pointers; not contiguous in memory; O(1) insert/delete at a known position, O(n) access by index; extra memory per node for pointers |
| 2 | Fundamentals | Theory | What is the difference between a singly and a doubly linked list? | singly: next pointer only; doubly: next and previous; doubly can move backwards and delete a node in O(1) given the node; doubly uses more memory |
| 3 | Fundamentals | Daily life | Give a daily-life example of a linked list. | a treasure hunt: each clue tells you where the next one is; you can't jump to clue 7 directly; adding a clue in between only changes two clues; or a train with coaches linked together |
| 4 | Fundamentals | Theory | What is a dummy (sentinel) node, and why use one? | a fake node before the real head; removes special cases for an empty list or deleting the head; code becomes simpler and less error-prone; return dummy.next at the end |
| 5 | Intermediate | Theory | What are the costs of common linked list operations? | access/search: O(n); insert/delete at head: O(1); insert/delete at tail: O(1) with a tail pointer, else O(n); delete a given node: O(1) doubly, O(n) singly (need previous) |
| 6 | Intermediate | Scenario | How does an LRU cache use a hash map and a doubly linked list together? | hash map: key -> node for O(1) lookup; list keeps usage order, most recent at the front; on access, move the node to the front in O(1); evict from the tail when full |
| 7 | Intermediate | Scenario | Your browser's back and forward buttons: what data structure would you use and why? | doubly linked list of pages (or two stacks); move backward and forward one step; visiting a new page drops the forward history; O(1) per move |
| 8 | Intermediate | Theory | How do you merge two sorted linked lists (idea and complexity)? | dummy head, compare the two heads; attach the smaller and advance that list; attach the remainder when one ends; O(n + m) time, O(1) extra space |
| 9 | Intermediate | Theory | How would you find the middle node of a linked list in one pass? | slow pointer moves 1 step, fast moves 2; when fast reaches the end, slow is in the middle; O(n) time, O(1) space; no need to count length first |
| 10 | Advanced | Theory | Why are linked lists often slower than arrays in practice, even for inserts? | you must first walk to the position: O(n); nodes are scattered: cache misses; allocation per node is costly; arrays with shifting are often faster for small/medium n |
| 11 | Advanced | Scenario | Where are linked lists used in operating systems and libraries? | free memory block lists in allocators; process/thread queues in schedulers; hash map chaining buckets; LinkedHashMap keeps insertion order |
| 12 | Advanced | Theory | How do you detect if two linked lists intersect, and at which node? | compare tails: same tail means they intersect; or two pointers that switch to the other list's head at the end; they meet at the intersection after at most m + n steps; O(m + n) time, O(1) space |

### DS-5 · Stacks and queues

_LIFO vs FIFO, deque, circular queue, priority queue, where each is used_  
File: `dsa_stacks_queues.json`

**Key points**

- Stack: last in, first out (push/pop at the top, O(1)). Used for undo, function calls, expression parsing, DFS.
- Queue: first in, first out (enqueue at the back, dequeue at the front, O(1)). Used for BFS, task scheduling, buffering.
- Deque: insert/remove at both ends; powers sliding window maximum.
- Circular queue (ring buffer): fixed-size array that wraps around; used in streaming and OS buffers.
- Priority queue: removes by priority, not order (heap). Monotonic stack/queue are pattern variants.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is the difference between a stack and a queue? | stack: LIFO, last in first out; queue: FIFO, first in first out; both O(1) for add/remove; different access order for different problems |
| 2 | Fundamentals | Daily life | Give daily-life examples of a stack and a queue. | stack: a pile of plates, you take the top one; queue: a line at a ticket counter; undo in a text editor is a stack; print jobs waiting are a queue |
| 3 | Fundamentals | Theory | How does the call stack work when functions call each other? | each call pushes a frame (arguments, local variables, return address); returning pops the frame; recursion pushes many frames; too deep recursion causes stack overflow |
| 4 | Fundamentals | Pattern | How does a stack check if parentheses are balanced? | push opening brackets; on a closing bracket, pop and check it matches; mismatch or empty stack means invalid; stack must be empty at the end; O(n) |
| 5 | Intermediate | Theory | What is a deque, and where is it useful? | double-ended queue; add/remove at both ends in O(1); sliding window maximum (monotonic deque); can act as both stack and queue |
| 6 | Intermediate | Theory | What is a circular queue (ring buffer), and why use it? | fixed array where the end wraps to the start; no shifting elements; constant memory; used in audio/network buffers, logging, producer-consumer |
| 7 | Intermediate | Theory | How can you implement a queue using two stacks? What is the cost? | push onto an input stack; for dequeue, if output stack is empty, move everything from input; pop from output; O(1) amortised per operation |
| 8 | Intermediate | Scenario | Which structure would you use for BFS and which for DFS, and why? | BFS uses a queue: explores level by level; DFS uses a stack (or recursion): goes deep first; BFS finds shortest paths in unweighted graphs; DFS uses less memory on wide graphs |
| 9 | Intermediate | Scenario | In a printer or a web server's task system, why is a queue the natural choice? | fairness: first come, first served; decouples producers from consumers; absorbs bursts; workers pull at their own pace |
| 10 | Advanced | Theory | When would you use a priority queue instead of a normal queue? | items have different urgency; need the min/max next, not the oldest; e.g. Dijkstra, scheduling, top-k; implemented with a heap: O(log n) push/pop |
| 11 | Advanced | Theory | How would you design a stack that returns the minimum element in O(1)? | keep a second stack of current minimums; push onto min stack when the new value <= current min; pop from it when popping that value; all operations O(1) |
| 12 | Advanced | Scenario | How are stacks used in compilers or calculators to evaluate '3 + 4 * 2'? | operator precedence handled with an operator stack (shunting-yard); convert to postfix (3 4 2 * +); evaluate postfix with a value stack; O(n) |

### DS-6 · Trees and binary search trees

_Tree terms, binary trees, BST property, balanced trees, traversals and their uses_  
File: `dsa_trees_bst.json`

**Key points**

- A tree is a hierarchy of nodes with one root and no cycles. Binary tree: at most two children.
- BST property: left subtree < node < right subtree, so search/insert/delete take O(h).
- Balanced trees (AVL, red-black) keep h = O(log n); a BST built from sorted input becomes a linked list (O(n)).
- Traversals: inorder (sorted order in a BST), preorder (copy/serialise), postorder (delete/compute from children), level order (BFS).
- Real use: file systems, DOM, database indexes (B-trees), TreeMap, decision trees.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is a tree? Explain root, leaf, height and depth. | hierarchical structure, no cycles; root: top node, leaf: no children; depth: distance from the root; height: longest path down to a leaf |
| 2 | Fundamentals | Theory | What is a binary search tree, and what operations does it make fast? | left < node < right for every node; search, insert, delete in O(h); inorder traversal gives sorted order; also min/max, floor/ceiling, range queries |
| 3 | Fundamentals | Daily life | Give a daily-life example of a tree structure. | family tree or company org chart; folders inside folders on your laptop; one root, branches, leaves; each item has one parent |
| 4 | Fundamentals | Theory | Name the four tree traversals and what order each visits nodes. | preorder: node, left, right; inorder: left, node, right; postorder: left, right, node; level order: level by level (BFS with a queue) |
| 5 | Intermediate | Theory | Why can a BST become slow, and how do balanced trees fix it? | inserting sorted data makes a straight chain; height becomes n, operations O(n); AVL/red-black trees rotate to stay balanced; height stays O(log n) |
| 6 | Intermediate | Scenario | When would you choose a BST/TreeMap over a hash map? | need sorted order or ordered iteration; range queries (all keys between a and b); floor/ceiling, min/max; accept O(log n) instead of O(1) |
| 7 | Intermediate | Theory | Which traversal would you use to (a) print a BST in sorted order, (b) copy a tree, (c) delete a tree? | sorted: inorder; copy/serialise: preorder; delete/free: postorder (children first); level order for printing by levels |
| 8 | Intermediate | Scenario | How is a file system like a tree, and how would you compute the total size of a folder? | folders are internal nodes, files are leaves; size of a folder = sum of its children; postorder: compute children first; recursion or explicit stack |
| 9 | Intermediate | Theory | What is the difference between a complete, full and perfect binary tree? | full: every node has 0 or 2 children; complete: all levels full except the last, filled left to right; perfect: all levels completely full; heaps are complete binary trees |
| 10 | Advanced | Theory | Why do databases use B-trees instead of binary search trees for indexes? | B-tree nodes hold many keys: wide and shallow; fewer disk reads (each node = a disk page); stays balanced automatically; good for range scans |
| 11 | Advanced | Theory | How do you validate that a binary tree is a BST? | checking only each node against its children is wrong; pass down a (min, max) range for each subtree; or check that inorder traversal is strictly increasing; O(n) time |
| 12 | Advanced | Scenario | Where else are trees used in real software? | HTML DOM and UI widget trees (Flutter); compilers: abstract syntax trees; decision trees in ML; routing tries, scene graphs in games |

### DS-7 · Heap / priority queue

_Data structure + patterns: top K, K closest, merge K sorted, two heaps, greedy + heap_  
File: `dsa_heap.json`

**Key points**

- A heap is a complete binary tree stored in an array. Min-heap: every parent <= its children, so the smallest is on top. Not fully sorted.
- Costs: peek O(1); push/pop O(log n) (sift up/down); build from n items O(n); search O(n).
- Patterns: Top K / Kth largest (min-heap of size k); K closest (max-heap of size k); merge K sorted lists (min-heap of heads); two heaps (running median); greedy + heap (scheduling, meeting rooms, Dijkstra).
- Recognise it: 'k-th', 'top/smallest k', 'repeatedly take the min/max while new items arrive', 'merge sorted things'.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is a heap, and how is it stored in memory? | complete binary tree; heap property: parent <= children in a min-heap; stored in an array, children of i at 2i+1 and 2i+2; not fully sorted |
| 2 | Fundamentals | Theory | What are the time complexities of push, pop, peek and building a heap, and why? | peek O(1); push/pop O(log n): sift up/down the height; build O(n): most nodes are near the bottom; search O(n) |
| 3 | Fundamentals | Daily life | Where do you see a priority queue in daily life? | hospital emergency triage or priority boarding; most urgent served first, not first to arrive; new arrivals placed by priority; the top is always the most urgent |
| 4 | Fundamentals | Theory | For a priority queue, compare a heap, a sorted array and a balanced BST. | sorted array: O(1) min, O(n) insert; BST: O(log n) all operations plus ordered search, more memory; heap: O(log n) push/pop, simple cache-friendly array; heap only gives fast access to the top |
| 5 | Intermediate | Pattern | Find the k largest numbers among a million. Which heap, and why? | min-heap of size k; push each, pop when size > k; top is the k-th largest; O(n log k) time, O(k) memory, better than sorting |
| 6 | Intermediate | Scenario | How would you show the 'top 10 trending hashtags'? | count with a hash map; min-heap of size 10 over the counts; real world: Twitter/X trending, leaderboards; update periodically |
| 7 | Intermediate | Pattern | Find the k closest points to a location. Which heap, and why that one? | max-heap of size k on distance; farthest of the current k sits on top and is evicted first; O(n log k); real world: nearest drivers in a ride app |
| 8 | Intermediate | Pattern | How do you merge k sorted lists efficiently? | min-heap with the current head of each list; pop the smallest, push the next from the same list; O(N log k); real world: merging sorted log files, external sort |
| 9 | Intermediate | Pattern | What clues tell you to use a heap, and when is plain sorting enough? | k-th / top k / smallest k; repeatedly get min/max while items keep arriving; merging sorted inputs, scheduling by earliest time; if you need the full order only once, just sort |
| 10 | Advanced | Pattern | How do you keep the median of a stream of numbers? | max-heap for the lower half, min-heap for the upper half; keep sizes balanced; median from the top(s); add O(log n), median O(1) |
| 11 | Advanced | Pattern | How many meeting rooms are needed for a list of meetings? Explain the heap idea. | sort by start time; min-heap of end times; pop meetings that ended before the next starts; largest heap size = rooms; O(n log n) |
| 12 | Advanced | Theory | How does Dijkstra's algorithm use a heap, and what does that buy you? | always expand the closest unvisited node; heap gives it in O(log V) instead of an O(V) scan; O((V + E) log V); real world: route finding in maps |
| 13 | Advanced | Pattern | CPU task scheduler / reorganize string: how does 'greedy + heap' work? | always pick the most frequent (or most urgent) available item; max-heap by count; put used items back after a cooldown (queue); greedy choice is correct because the biggest count is the hardest to place |

### DS-8 · Graphs: representation and basics

_Vertices and edges, directed/undirected, weighted, adjacency list vs matrix, grids as graphs_  
File: `dsa_graphs.json`

**Key points**

- A graph is a set of vertices (nodes) connected by edges. Edges can be directed or undirected, weighted or unweighted.
- Adjacency list: each node stores its neighbours; O(V + E) memory, best for sparse graphs (most real graphs).
- Adjacency matrix: V x V grid; O(1) edge check but O(V^2) memory, for dense graphs.
- Grids (mazes, islands) are implicit graphs: each cell connects to its 4 (or 8) neighbours.
- Real graphs: social networks, maps/roads, web links, dependencies, computer networks.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is a graph? Explain directed vs undirected and weighted vs unweighted. | vertices connected by edges; directed: edge has a direction (follows), undirected: both ways (friendship); weighted: edges have a cost (distance, time); unweighted: all edges equal |
| 2 | Fundamentals | Daily life | Give daily-life examples of graphs, one directed and one undirected. | undirected: Facebook friends, roads between cities; directed: Instagram follows, one-way streets; nodes are people/places, edges are relations/roads; weights like distance or travel time |
| 3 | Fundamentals | Theory | Compare an adjacency list and an adjacency matrix. | list: neighbours per node, O(V + E) memory; matrix: V x V, O(V^2) memory; matrix: O(1) 'is there an edge' check; list is better for sparse graphs, matrix for dense |
| 4 | Fundamentals | Theory | What is the difference between a tree and a graph? | a tree is a connected graph with no cycles; tree has exactly V - 1 edges; graphs can have cycles and be disconnected; trees have a root/hierarchy |
| 5 | Intermediate | Scenario | How would you treat a 2D grid (a maze or a map of islands) as a graph? | each cell is a node; edges to 4 (or 8) neighbouring cells; walls/water are not connected; BFS/DFS directly on the grid, no explicit graph needed |
| 6 | Intermediate | Theory | What are connected components, and how do you count them? | groups of nodes reachable from each other; run BFS/DFS from each unvisited node; each run finds one component; O(V + E); union-find also works |
| 7 | Intermediate | Theory | What is a cycle, and why does it matter (e.g. course prerequisites)? | a path that returns to its start; cyclic dependencies make ordering impossible; detect with DFS colours (directed) or parent check/union-find (undirected); topological sort only works on acyclic graphs (DAG) |
| 8 | Intermediate | Scenario | Model LinkedIn's 'people you may know'. What is the graph, and what would you compute? | users are nodes, connections are undirected edges; friends of friends = nodes at distance 2; rank by number of mutual connections; BFS limited to depth 2 |
| 9 | Intermediate | Theory | What is a DAG, and where does it appear in real systems? | directed acyclic graph; build systems and package dependencies; task/workflow pipelines (Airflow), course prerequisites; allows a topological order |
| 10 | Advanced | Theory | What is union-find (disjoint set), and when is it useful? | tracks which nodes are in the same group; union merges groups, find returns the group leader; path compression + union by rank: nearly O(1); cycle detection, Kruskal's MST, dynamic connectivity |
| 11 | Advanced | Scenario | Google Maps road network has hundreds of millions of nodes. Why can't you use an adjacency matrix? | V^2 memory would be astronomically large; roads are sparse: each junction has few roads; adjacency list scales with edges; plus precomputation/partitioning for fast routing |
| 12 | Advanced | Theory | What is a bipartite graph, and how do you check for it? | nodes split into two groups, edges only go between groups; 2-colour with BFS/DFS; conflict (same colour neighbours) means not bipartite; uses: matching jobs to people, scheduling |

### DS-9 · Trie (prefix tree)

_Prefix tree for strings: insert/search/startsWith, memory trade-offs, autocomplete and real uses_  
File: `dsa_trie.json`

**Key points**

- A trie stores strings character by character: each edge is a character, each path from the root spells a prefix. A flag marks where a word ends.
- Insert, search and prefix search all take O(L), where L is the word length, independent of how many words are stored.
- Great for prefix queries: autocomplete, spell check, word games, IP routing (longest prefix match).
- Trade-off: many nodes means high memory (children as array of 26 = fast, as hash map = compact). Compressed tries (radix trees) merge single-child chains.
- Store extra data at nodes (counts, top-k suggestions) to answer queries without walking the whole subtree.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is a trie, and how does it store words? | tree where each edge is a character; shared prefixes share the same path; end-of-word flag on the last node; root is empty |
| 2 | Fundamentals | Theory | What is the time complexity of insert, search and startsWith in a trie? | all O(L), L = length of the word/prefix; does not depend on the number of words; hash set search is O(L) too but can't do prefixes efficiently; space is the cost |
| 3 | Fundamentals | Daily life | Where do you see trie-like behaviour in daily life? | phone keyboard suggestions as you type; search box autocomplete; contact search narrowing with each letter; a dictionary's thumb index by first letters |
| 4 | Fundamentals | Theory | Why use a trie instead of a hash set of words? | prefix queries ('all words starting with app') are direct; hash set would scan all words for a prefix; sorted order of words comes naturally; longest common prefix queries |
| 5 | Intermediate | Scenario | How would you build autocomplete returning the top 5 suggestions for a prefix? | walk to the prefix node: O(L); store top-5 popular completions at each node; or DFS the subtree and use a heap; precomputing at nodes trades memory for speed |
| 6 | Intermediate | Theory | Children as an array of 26 vs a hash map: what's the trade-off? | array: O(1) child access, wastes memory when sparse; hash map: memory proportional to actual children; array only works for small fixed alphabets; Unicode/large alphabets need maps |
| 7 | Intermediate | Scenario | Word search in a grid of letters (Boggle) for many dictionary words: why does a trie help? | put all dictionary words in a trie; DFS on the grid while walking the trie; stop as soon as a path isn't a prefix (pruning); one search for all words instead of one per word |
| 8 | Intermediate | Theory | How do you delete a word from a trie? | unset the end-of-word flag; remove nodes bottom-up if they have no children and aren't word ends; don't remove shared prefixes; recursion makes cleanup easy |
| 9 | Advanced | Theory | What is a compressed trie (radix tree), and why use it? | merges chains of single-child nodes into one edge with a string label; far fewer nodes, less memory; same O(L) operations; used in routers and some databases/caches |
| 10 | Advanced | Scenario | How do network routers use tries? | IP addresses as bit strings; longest prefix match picks the most specific route; binary trie / radix tree on address bits; fast lookups for every packet |
| 11 | Advanced | Pattern | How does a bitwise trie solve 'maximum XOR of two numbers' in O(n x bits)? | insert numbers bit by bit from the highest bit; for each number, greedily walk the opposite bit when possible; opposite bits give 1s in the XOR; O(n x 32) instead of O(n^2) |
| 12 | Advanced | Scenario | When is a trie a bad choice? | few words or no prefix queries: hash set is simpler; memory-tight environments with long, diverse strings; exact lookups only; sorted array + binary search can do prefix ranges with less memory |

---

## 3. Patterns: arrays and lists

### P-1 · Two pointers

_Two indexes moving through sorted data or from both ends: pair sums, dedupe, partitioning, triplets_  
File: `dsa_two_pointers.json`

**Key points**

- Two pointers walk the data together (from both ends, or one slow/one fast in the same direction) so each element is visited a constant number of times: O(n) instead of O(n^2).
- Works best on SORTED arrays: if the sum is too small, move the left pointer right; too big, move the right pointer left.
- Same-direction variant: one pointer writes, one reads (remove duplicates, move zeros, partition 0s and 1s, Dutch national flag).
- Triplets/quadruplets: sort, fix one element, run two pointers on the rest: O(n^2) for 3-sum.
- Recognise it: sorted input, pairs/triplets with a target, in-place rearranging, palindromes.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Pattern | What is the two-pointer pattern, and why is it faster than nested loops? | two indexes moving through the data; each element visited a constant number of times; O(n) instead of O(n^2); usually O(1) extra space |
| 2 | Fundamentals | Pattern | Pair with target sum in a sorted array: how do the pointers move and why does it work? | left at start, right at end; sum too small: move left right (bigger values); sum too big: move right left; sorted order guarantees no pair is skipped |
| 3 | Fundamentals | Daily life | Give a daily-life example of the two-pointer idea. | two people searching a sorted bookshelf from both ends toward the middle; or folding a list in half to check a palindrome; each side moves based on what it sees; they meet in the middle, nothing checked twice |
| 4 | Fundamentals | Pattern | How do you remove duplicates from a sorted array in place? | slow pointer = next write position; fast pointer scans; when fast finds a new value, write it at slow and advance; O(n) time, O(1) space |
| 5 | Intermediate | Pattern | Squares of a sorted array (with negatives): why use two pointers from both ends? | largest squares are at the two ends; compare absolute values at both ends; fill the result from the back; O(n) instead of squaring and sorting O(n log n) |
| 6 | Intermediate | Pattern | Explain the Dutch national flag (sort 0s, 1s and 2s) in one pass. | three pointers: low, mid, high; 0: swap to low, 1: skip, 2: swap to high; one pass, O(n), O(1) space; used in quicksort's 3-way partitioning |
| 7 | Intermediate | Pattern | How does 3-sum use two pointers, and what is its complexity? | sort the array; fix each element, two pointers on the rest for the remaining target; skip duplicates; O(n^2) instead of O(n^3) |
| 8 | Intermediate | Pattern | When does two pointers NOT work, and what do you use instead? | unsorted data where sorting loses needed information (e.g. original indexes); use a hash map instead (two sum on unsorted array); subarray sums with negative numbers: prefix sums; know the precondition: sorted or monotonic |
| 9 | Advanced | Pattern | Comparing strings with backspaces ('ab#c' vs 'ad#c') in O(1) space: what's the idea? | walk both strings from the end; count #s to skip characters; compare the next real characters; O(n + m) time, no extra strings |
| 10 | Advanced | Pattern | Minimum window sort (shortest subarray to sort so the whole array is sorted): how do pointers help? | find the first dip from the left and from the right; find min/max inside that window; extend the window to include anything out of place; O(n) |
| 11 | Advanced | Scenario | Where is the two-pointer idea used in real software? | merge step of merge sort and database merge joins; comparing two sorted lists (diffs, set intersection); in-place partitioning in quicksort; palindrome/string checks |

### P-2 · Fast and slow pointers

_Floyd's cycle detection: linked list cycles, cycle start, middle node, happy number, duplicate number_  
File: `dsa_fast_slow.json`

**Key points**

- Two pointers move at different speeds (slow 1 step, fast 2 steps). If there is a cycle, fast eventually meets slow; if not, fast reaches the end.
- Cycle start: after they meet, reset one pointer to the head; move both 1 step; they meet at the cycle's start.
- Middle of a list: when fast reaches the end, slow is in the middle.
- Works on anything that behaves like a linked list: number sequences (happy number), array values as next indexes (find the duplicate).
- O(n) time and O(1) space, vs a visited hash set that needs O(n) space.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Pattern | Explain the fast and slow pointer technique. | slow moves 1 step, fast moves 2; fast reaching the end means no cycle; if they meet, there is a cycle; O(n) time, O(1) space |
| 2 | Fundamentals | Daily life | Explain why fast and slow pointers meet in a cycle using a daily-life example. | two runners on a circular track at different speeds; the faster one laps the slower one; on a straight road they never meet; the gap closes by one step each move |
| 3 | Fundamentals | Pattern | How do you find the middle of a linked list in one pass? | slow 1 step, fast 2 steps; when fast reaches the end, slow is at the middle; no need to count length; O(n), O(1) |
| 4 | Fundamentals | Theory | Why not just use a hash set to detect a cycle? | hash set works: store visited nodes; needs O(n) extra memory; fast/slow uses O(1); interviewers ask for the O(1) version |
| 5 | Intermediate | Pattern | After detecting a cycle, how do you find where it starts? | reset one pointer to the head; move both 1 step at a time; they meet at the cycle start; because head-to-start distance equals meeting-point-to-start distance (mod cycle length) |
| 6 | Intermediate | Pattern | Happy number: how is it a cycle-detection problem? | repeatedly replace n with the sum of squares of its digits; either reaches 1 or loops forever; treat the sequence as a linked list; fast/slow detects the loop without a set |
| 7 | Intermediate | Pattern | Find the duplicate number in an array of n+1 numbers in range 1..n, without modifying it and in O(1) space. | treat value as a pointer to the next index; the duplicate creates a cycle; Floyd's algorithm finds the cycle start = duplicate; O(n) time, O(1) space |
| 8 | Intermediate | Pattern | How do you check if a linked list is a palindrome in O(1) space? | find the middle with fast/slow; reverse the second half; compare both halves; restore the list afterwards |
| 9 | Advanced | Pattern | Reorder list (L0, Ln, L1, Ln-1, ...): which patterns combine here? | fast/slow to find the middle; in-place reversal of the second half; merge the two halves alternately; O(n) time, O(1) space |
| 10 | Advanced | Scenario | Where does cycle detection matter in real systems? | detecting infinite loops in linked data or state machines; deadlock detection (cycles in wait-for graphs); detecting redirect loops; pseudo-random number generator period detection |
| 11 | Advanced | Theory | Why is fast/slow guaranteed to meet inside a cycle and not jump over each other? | inside the cycle, fast gains exactly 1 step per move; the gap shrinks by 1 each time; it must hit 0; meets within one loop length |

### P-3 · Sliding window

_Fixed and variable windows over arrays/strings: max sum of size k, smallest subarray, longest substring with constraints_  
File: `dsa_sliding_window.json`

**Key points**

- A window [left, right] slides over the array; instead of recomputing each subarray, add the new element and remove the old one: O(n) instead of O(n x k) or O(n^2).
- Fixed window: size k (max sum of k consecutive elements, averages).
- Variable window: expand right until the condition breaks, then shrink left until it holds again (longest substring without repeats, smallest subarray with sum >= S, K distinct characters).
- A hash map/array of counts tracks what's inside the window.
- Recognise it: contiguous subarray/substring + longest/shortest/max/count with a condition. Needs the condition to be monotonic (shrinking never makes it worse).

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Pattern | What is the sliding window pattern, and why is it efficient? | a range [left, right] over contiguous data; update the window incrementally: add right, remove left; each element enters and leaves once: O(n); avoids recomputing every subarray |
| 2 | Fundamentals | Daily life | Give a daily-life example of a sliding window. | a 7-day moving average of temperatures or step counts; each day add today and drop the day 8 days ago; no need to re-add all 7 days; a train window showing a moving view |
| 3 | Fundamentals | Pattern | Maximum sum of any k consecutive elements: how does the window work? | sum the first k; slide: add the next element, subtract the one leaving; track the maximum; O(n) instead of O(n x k) |
| 4 | Fundamentals | Theory | What is the difference between a fixed and a variable window? | fixed: size k stays constant; variable: grows and shrinks with a condition; variable: expand right, shrink left when invalid; both O(n) |
| 5 | Intermediate | Pattern | Longest substring without repeating characters: explain the window. | expand right, track characters in a set/map; on a repeat, move left past the previous occurrence; track the max window length; O(n) |
| 6 | Intermediate | Pattern | Smallest subarray with sum >= S (positive numbers): how and why does it work? | expand right adding to the sum; while sum >= S, record length and shrink from the left; positive numbers make the sum monotonic; O(n) |
| 7 | Intermediate | Pattern | Fruits into baskets / longest substring with at most K distinct characters: what do you track? | counts of each character in the window (hash map); shrink when distinct count > K; record the max length; O(n) |
| 8 | Intermediate | Theory | Why does sliding window fail for 'subarray sum equals k' with negative numbers, and what do you use instead? | with negatives, shrinking can increase or decrease the sum; condition isn't monotonic; use prefix sums + hash map; O(n) |
| 9 | Advanced | Pattern | Longest repeating character replacement (replace at most k characters): what is the window condition? | window length - count of most frequent char <= k; expand right, update counts; shrink when the condition breaks; O(n) with a 26-size count array |
| 10 | Advanced | Pattern | Minimum window substring (smallest window containing all characters of t): outline the approach. | counts needed from t; expand right until all needed chars are covered; shrink left while still valid, record the minimum; O(n + m) |
| 11 | Advanced | Scenario | Where are sliding windows used in real systems? | rate limiting (sliding window counters); TCP flow control window; moving averages in monitoring dashboards; streaming analytics over the last N minutes |

### P-4 · Kadane's algorithm

_Maximum subarray sum in O(n) and its variants: min sum, max product, one deletion, circular_  
File: `dsa_kadane.json`

**Key points**

- Kadane: walk once; at each element decide whether to extend the current subarray or start fresh: cur = max(x, cur + x); best = max(best, cur).
- It's a tiny dynamic programming: the best subarray ending here depends only on the best ending at the previous element.
- Variants: minimum subarray sum (flip max to min), maximum product (track both max and min, because a negative flips them), max with one deletion, circular array (total - minimum subarray).
- O(n) time, O(1) space vs O(n^2) checking all subarrays.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Pattern | What problem does Kadane's algorithm solve, and how? | maximum sum of a contiguous subarray; at each element: extend the current run or start new; cur = max(x, cur + x), best = max(best, cur); O(n) time, O(1) space |
| 2 | Fundamentals | Daily life | Explain Kadane's idea with a daily-life example. | a trader tracking their best profit streak; if the running total goes negative, drop the past and start fresh; keep the best streak seen; a bad history only drags you down |
| 3 | Fundamentals | Theory | Why is starting fresh correct when the running sum becomes negative? | a negative prefix only reduces any future sum; dropping it always gives a bigger or equal sum; so the best subarray never starts with a negative-sum prefix; greedy choice is safe |
| 4 | Fundamentals | Theory | What happens with Kadane if all numbers are negative? | answer is the largest single (least negative) element; initialise with the first element, not 0; cur = max(x, cur + x) handles it; common bug: returning 0 |
| 5 | Intermediate | Theory | How is Kadane's algorithm a form of dynamic programming? | state: best sum of a subarray ending at i; depends only on the state at i - 1; answer is the max over all states; only one previous value needed: O(1) space |
| 6 | Intermediate | Pattern | Maximum product subarray: why must you track both the max and the min? | a negative number turns the smallest product into the largest; keep max and min products ending here; swap them on a negative; zero resets both |
| 7 | Intermediate | Pattern | Maximum sum circular subarray: what's the trick? | either the normal max subarray (Kadane); or wraps around: total sum - minimum subarray; take the larger; if all negative, use the normal max |
| 8 | Intermediate | Scenario | Where could the maximum subarray idea appear in real data problems? | best period to hold a stock (from daily price changes); longest profitable streak in sales; detecting the strongest signal segment; finding the brightest region in 1D sensor data |
| 9 | Advanced | Pattern | Maximum subarray sum with at most one deletion: how do you extend Kadane? | two states: best ending here with no deletion, and with one deletion; with deletion = max(prev with deletion + x, prev without deletion); answer is the max of both; still O(n) |
| 10 | Advanced | Pattern | Maximum absolute sum of any subarray: how do you solve it in one pass? | run max Kadane and min Kadane together; answer = max(best max, -best min); or prefix sum max - prefix sum min; O(n) |
| 11 | Advanced | Theory | How would you return the actual subarray, not just the sum? | track the start index when you start fresh; update best start/end when best improves; O(1) extra variables; same O(n) |

### P-5 · Prefix sum

_Precomputed running sums: range sums in O(1), subarray sum equals k, pivot index, divisible by k, contiguous array_  
File: `dsa_prefix_sum.json`

**Key points**

- prefix[i] = sum of elements before index i. Then sum(l..r) = prefix[r+1] - prefix[l] in O(1) after O(n) preprocessing.
- Subarray sum equals k: a subarray ending at i sums to k if some earlier prefix equals prefix_i - k; count earlier prefixes in a hash map. Works with negatives (unlike sliding window).
- Variants: divisible by k (store prefix mod k), equal 0s and 1s (treat 0 as -1, look for equal prefixes), pivot index (left sum = total - left - x).
- 2D prefix sums answer rectangle sums in O(1).
- Recognise it: many range-sum queries, or 'count subarrays with sum/property X'.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Pattern | What is a prefix sum array, and how does it answer range sums in O(1)? | prefix[i] = sum of the first i elements; sum(l..r) = prefix[r+1] - prefix[l]; O(n) once to build; O(1) per query |
| 2 | Fundamentals | Daily life | Give a daily-life example of prefix sums. | a bank statement's running balance; money spent between two dates = balance difference; no need to re-add every transaction; or a car's odometer: distance of a trip = end - start |
| 3 | Fundamentals | Pattern | Find the pivot index where left sum equals right sum: how? | compute total; walk with a running left sum; right sum = total - left - current; O(n), O(1) extra |
| 4 | Fundamentals | Scenario | You get 10^5 queries asking for sums of ranges in a fixed array. What do you do and why? | precompute prefix sums once; each query O(1); total O(n + q) instead of O(n x q); only works if the array doesn't change |
| 5 | Intermediate | Pattern | Count subarrays whose sum equals k: explain the hash map + prefix sum idea. | running prefix sum; a subarray ending here sums to k if prefix - k appeared before; hash map counts prefix sums seen (start with {0: 1}); O(n), works with negative numbers |
| 6 | Intermediate | Pattern | Subarray sums divisible by k: what do you store? | prefix sum mod k; two equal remainders mean the subarray between is divisible by k; count remainders in a map; fix negative remainders |
| 7 | Intermediate | Pattern | Longest subarray with equal 0s and 1s: how does prefix sum help? | treat 0 as -1; equal counts means sum 0 between two equal prefix sums; store the first index of each prefix sum; longest distance between equal prefixes |
| 8 | Intermediate | Theory | Why can't you use a sliding window for 'subarray sum equals k' when numbers can be negative? | window sum isn't monotonic with negatives; shrinking may increase the sum; prefix sums don't need monotonicity; hash map handles any values |
| 9 | Advanced | Theory | What is a 2D prefix sum, and how do you get a rectangle's sum? | P[i][j] = sum of the top-left rectangle; rectangle = P[r2][c2] - P[r1][c2] - P[r2][c1] + P[r1][c1]; inclusion-exclusion; O(1) per query after O(rows x cols) |
| 10 | Advanced | Theory | What if the array changes between queries? What structure replaces prefix sums? | prefix sums need O(n) rebuild per update; Fenwick tree (binary indexed tree) or segment tree; O(log n) update and query; difference arrays for many range updates |
| 11 | Advanced | Scenario | Where do prefix sums appear in real systems? | analytics: cumulative metrics over time; image processing: integral images for fast box blur/face detection; database aggregates over time ranges; game maps: fast area totals |

### P-6 · Merge intervals

_Sort by start, then merge, insert, intersect, count overlaps: meeting rooms, CPU load, free time_  
File: `dsa_merge_intervals.json`

**Key points**

- Intervals overlap when a.start <= b.end and b.start <= a.end.
- Most interval problems start by sorting by start time (O(n log n)), then sweeping once.
- Merge: if the next interval starts before the current ends, extend the end; else start a new one.
- Counting overlaps at a time (meeting rooms, CPU load): min-heap of end times, or a sweep line over sorted start and end events.
- Real use: calendars, booking systems, scheduling, genome ranges, IP ranges.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Pattern | How do you merge overlapping intervals? | sort by start time; if next.start <= current.end, extend current.end = max(ends); else push current and start a new one; O(n log n) for sorting |
| 2 | Fundamentals | Theory | When do two intervals overlap? State the condition. | a.start <= b.end and b.start <= a.end; decide whether touching ends count; after sorting, only need next.start <= current.end; non-overlap is the opposite |
| 3 | Fundamentals | Daily life | Where do you deal with merging intervals in daily life? | combining busy slots in your calendar; 10-11 and 10:30-12 become 10-12; finding when everyone is free; booking rooms without double-booking |
| 4 | Fundamentals | Theory | Why do almost all interval problems start by sorting? | after sorting, overlaps only happen with neighbours; one linear sweep is enough; without sorting you compare all pairs: O(n^2); sorting cost O(n log n) dominates |
| 5 | Intermediate | Pattern | Insert a new interval into a sorted list of non-overlapping intervals. | add all intervals ending before the new one; merge all that overlap with it; add the rest; O(n), already sorted |
| 6 | Intermediate | Pattern | Intersection of two sorted interval lists: how do the pointers move? | two pointers, one per list; intersection = [max(starts), min(ends)] if valid; advance the one that ends first; O(n + m) |
| 7 | Intermediate | Pattern | Minimum meeting rooms: explain the approach. | sort by start; min-heap of end times of ongoing meetings; pop all that ended before the new start; max heap size = rooms; O(n log n) |
| 8 | Intermediate | Scenario | A calendar app must show when all team members are free. How would you compute it? | collect everyone's busy intervals; sort and merge them; gaps between merged intervals = free time; within working hours |
| 9 | Advanced | Pattern | Maximum CPU load at any time from jobs (start, end, load): how? | sort jobs by start; min-heap by end time with current total load; remove ended jobs, add the new job's load; track the maximum total |
| 10 | Advanced | Theory | What is a sweep line, and how does it solve overlap counting? | turn intervals into +1 at start and -1 at end events; sort events by time (ends before starts if touching doesn't overlap); running count = active intervals; max count = max overlap |
| 11 | Advanced | Scenario | In a booking system (hotel rooms), how would you quickly check if a new booking overlaps existing ones? | keep bookings per room sorted (tree map by start); check only the neighbours: floor and ceiling; O(log n) per check; database: range query with an index on start/end |

### P-7 · In-place reversal of a linked list

_Reverse a list, a sub-list, pairs, every k nodes, rotate: pointer rewiring in O(1) space_  
File: `dsa_ll_reversal.json`

**Key points**

- Reverse by walking with three pointers: prev, current, next; point current.next to prev and move forward. O(n) time, O(1) space.
- Sub-list reversal: walk to the node before position m, reverse m..n, reconnect both ends.
- Reverse every k nodes: repeat the sub-list reversal per group; leave a final short group as is (or reverse it, per the problem).
- A dummy head avoids special cases when the head changes.
- Rotate a list by k: make it circular, find the new tail at n - k mod n, break the circle.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Pattern | How do you reverse a singly linked list in place? | three pointers: prev = null, curr = head, next; save next, point curr.next to prev; move prev and curr forward; prev is the new head; O(n), O(1) |
| 2 | Fundamentals | Daily life | Explain reversing a linked list with a daily-life example. | a line of people each pointing at the person in front; ask each person to turn and point at the person behind; go one by one, remembering who's next; the last person becomes the new front |
| 3 | Fundamentals | Theory | Iterative vs recursive reversal: what are the trade-offs? | iterative: O(1) space; recursive: elegant but O(n) stack space; recursion can overflow for long lists; iterative is preferred in production |
| 4 | Fundamentals | Theory | Why use a dummy node in sub-list reversal problems? | the head itself may be reversed; dummy gives a fixed 'node before' position; removes special-case code; return dummy.next |
| 5 | Intermediate | Pattern | Reverse a sub-list from position m to n: describe the steps. | walk to the node before m; reverse the next n - m + 1 nodes; connect the node before to the new sub-list head; connect the old sub-list head to the node after n |
| 6 | Intermediate | Pattern | Swap nodes in pairs: how does it relate to reversal? | it's reversing groups of size 2; rewire pointers per pair; dummy head for the first pair; O(n), O(1) |
| 7 | Intermediate | Pattern | Rotate a linked list right by k: how? | find length n and the tail; k = k mod n; connect tail to head (circle); new tail at position n - k - 1, break after it |
| 8 | Intermediate | Scenario | Why would you ever reverse a linked list in real software? | processing items in reverse order without extra memory; undo histories; palindrome checks on streams; building results then reversing (e.g. adding two numbers stored as lists) |
| 9 | Advanced | Pattern | Reverse nodes in k-groups: what makes it tricky? | count k nodes ahead before reversing; reverse each group and reconnect to the previous group's tail; leave the last group if shorter than k; O(n) time, O(1) space |
| 10 | Advanced | Pattern | Add two numbers stored as linked lists (most significant digit first): how does reversal help? | reverse both lists so digits line up from the least significant; add with carry; reverse the result; or use stacks to avoid modifying inputs |
| 11 | Advanced | Theory | What are common bugs in pointer reversal code, and how do you avoid them? | losing the rest of the list by not saving next first; forgetting to reconnect sub-list ends; off-by-one in positions; draw the pointers on paper / use a dummy head |

### P-8 · Stack pattern (monotonic stack)

_Next greater element, daily temperatures, adjacent duplicates, simplify path, remove K digits_  
File: `dsa_monotonic_stack.json`

**Key points**

- A monotonic stack keeps elements in increasing or decreasing order; when a new element breaks the order, pop and resolve the popped elements' answers.
- Next greater element / daily temperatures: decreasing stack of indexes; each element is pushed and popped once: O(n).
- Adjacent duplicate removal: push characters, pop when the top matches (with counts for 'k duplicates').
- Parsing problems (valid parentheses, simplify path, calculators) use a stack for nesting.
- Greedy + stack: remove K digits to make the smallest number by popping bigger previous digits.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Pattern | What is a monotonic stack, and what problems does it solve? | stack kept in increasing or decreasing order; answers 'next greater/smaller element' questions; pop when the order breaks, resolving popped items; each element pushed/popped once: O(n) |
| 2 | Fundamentals | Daily life | Explain 'next greater element' with a daily-life example. | people standing in a queue by height; each person wants to know the first taller person in front of them; short people get 'answered' as soon as a taller one arrives; those still waiting form a decreasing line |
| 3 | Fundamentals | Pattern | Daily temperatures (days until a warmer day): how does the stack work? | stack of indexes with decreasing temperatures; new warmer day pops colder days and sets their wait = i - index; push the current day; O(n) |
| 4 | Fundamentals | Pattern | Remove all adjacent duplicates in a string: why a stack? | push each character; if it equals the top, pop instead; the stack holds the result; O(n), handles chain reactions |
| 5 | Intermediate | Theory | Why is the monotonic stack O(n) even though there's a while loop inside the for loop? | each element is pushed once and popped at most once; total pops <= n; amortised O(1) per element; so O(n) overall |
| 6 | Intermediate | Pattern | Remove adjacent duplicates when k equal letters in a row disappear: what do you store? | stack of (character, count); increment count if same as top; pop when count reaches k; O(n) |
| 7 | Intermediate | Pattern | Simplify a Unix path like '/a/./b/../../c/': how? | split by '/'; '..' pops, '.' and empty are skipped; other names are pushed; join with '/' |
| 8 | Intermediate | Scenario | Stock span problem (how many days the price was <= today): which pattern and why? | monotonic decreasing stack of (price, span); pop smaller/equal prices and add their spans; each pushed/popped once; used in trading charts |
| 9 | Advanced | Pattern | Remove K digits to make the smallest number: explain the greedy stack. | keep an increasing stack; while the top is bigger than the current digit and k > 0, pop; remove remaining k from the end, strip leading zeros; O(n) |
| 10 | Advanced | Pattern | Largest rectangle in a histogram: how does a monotonic stack help? | increasing stack of bar indexes; when a lower bar comes, pop and compute area with the popped bar as height; width from the new top to the current index; O(n) |
| 11 | Advanced | Scenario | Where do stacks show up in real software beyond algorithms? | browser back button / undo; function call stack and stack traces; expression parsing in compilers; DFS in graph tools and file system walks |

---

## 4. Patterns: search, recursion, trees, graphs, DP, greedy

### P-9 · Binary search (and binary search on the answer)

_Sorted arrays, bounds, rotated arrays, peaks, 2D matrices, and searching the answer space (Koko, ship packages, book allocation)_  
File: `dsa_binary_search.json`

**Key points**

- Binary search halves a sorted (or monotonic) search space each step: O(log n).
- Variants: first/last occurrence (lower/upper bound), ceiling/floor, count occurrences, infinite array (double the range first).
- Rotated sorted array: one half is always sorted; check which half holds the target. Peaks: move toward the higher neighbour.
- Binary search on the answer: when the question is 'minimum X such that condition(X) is true' and the condition is monotonic (Koko bananas, ship within D days, book allocation, aggressive cows). Check each guess in O(n): O(n log range).
- Watch out: mid = lo + (hi - lo) / 2, loop condition, and off-by-one in bounds.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Pattern | How does binary search work, and what does it require? | sorted or monotonic data; compare with the middle, discard half; O(log n); 1 million items in about 20 steps |
| 2 | Fundamentals | Daily life | Give a daily-life example of binary search. | guessing a number between 1 and 100 with 'higher/lower'; finding a word in a paper dictionary; checking which commit broke a build (git bisect); each guess halves the possibilities |
| 3 | Fundamentals | Pattern | How do you find the first and last position of a target in a sorted array with duplicates? | two binary searches; first: on a match keep searching left; last: on a match keep searching right; O(log n); count = last - first + 1 |
| 4 | Fundamentals | Theory | Why write mid = lo + (hi - lo) / 2 instead of (lo + hi) / 2? | lo + hi can overflow in fixed-size integers; same result mathematically; important in Java/C++; Python ints don't overflow but it's a good habit |
| 5 | Intermediate | Pattern | Search in a rotated sorted array: what's the key observation? | at any mid, one half is sorted; check if the target lies in the sorted half; go there, else the other half; O(log n) |
| 6 | Intermediate | Pattern | Find the minimum in a rotated sorted array. | compare mid with the right end; mid > right: minimum is to the right; else it's at mid or to the left; O(log n); minimum index = number of rotations |
| 7 | Intermediate | Pattern | Find a peak element: why does binary search work without a sorted array? | if the right neighbour is higher, a peak exists on the right; else on the left (or mid is a peak); move toward the rising side; O(log n) |
| 8 | Intermediate | Pattern | What is 'binary search on the answer'? Explain with Koko eating bananas. | search over possible answers (eating speeds), not the array; check(speed): can she finish in h hours? O(n); check is monotonic: faster speed always works; find the minimum speed that works: O(n log max) |
| 9 | Intermediate | Scenario | Ship packages within D days: how do you recognise binary search on the answer here? | asks for the minimum capacity; capacity range: max weight .. total weight; greedy check: days needed with this capacity; more capacity never needs more days: monotonic |
| 10 | Advanced | Pattern | Book allocation / split array largest sum: why are they the same problem? | split into k contiguous parts minimising the largest part; binary search the maximum part sum; greedy count of parts needed for a guess; monotonic: bigger limit, fewer parts |
| 11 | Advanced | Pattern | Search a 2D matrix where each row and column is sorted (not globally): what's the O(m + n) approach? | start at the top-right corner; bigger than target: move left; smaller: move down; each step removes a row or a column; O(m + n) |
| 12 | Advanced | Pattern | Kth smallest in a sorted matrix (or multiplication table): how does binary search on values work? | search over the value range; count how many elements <= mid (O(n) per row walk); if count >= k, go left, else right; O(n log(range)) |
| 13 | Advanced | Scenario | Where is binary search used in real systems? | database B-tree lookups; git bisect to find a bad commit; finding a version/timestamp in sorted logs; capacity planning: smallest server count that meets latency |

### P-10 · Recursion and backtracking

_Base case + recursive case, call stack, subsets, permutations, combinations, N-queens style search with pruning_  
File: `dsa_recursion_backtracking.json`

**Key points**

- Recursion solves a problem by calling itself on smaller inputs. It needs a base case and progress toward it.
- Every call uses stack space; deep recursion can overflow. Recursion trees show complexity.
- Backtracking explores choices: choose -> explore -> un-choose. It builds candidates and abandons (prunes) a path as soon as it can't lead to a valid answer.
- Classic: subsets (2^n), permutations (n!), combinations / combination sum, N-queens, Sudoku, word search.
- Exponential by nature: only for small n; pruning and memoisation (-> DP) make it practical.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What are the two parts every recursive function needs? | a base case that stops recursion; a recursive case on a smaller input; must move toward the base case; else infinite recursion and stack overflow |
| 2 | Fundamentals | Daily life | Explain recursion with a daily-life example. | Russian nesting dolls: open one, find a smaller one, until the smallest; or standing in a long line and asking the person in front 'what's your position?'; each answer builds on the smaller one; the smallest doll / first person is the base case |
| 3 | Fundamentals | Theory | What is backtracking? | build a solution step by step; try a choice, explore, then undo it; abandon paths that can't work (pruning); explores a tree of choices |
| 4 | Fundamentals | Theory | What is the risk of recursion, and how do you avoid it? | stack overflow on deep recursion; each call uses stack memory; convert to iteration with an explicit stack; or use tail recursion/memoisation where supported |
| 5 | Intermediate | Pattern | How do you generate all subsets of a set? What is the complexity? | for each element: include or exclude; recursion depth n, 2^n leaves; O(n x 2^n) to build them all; or iterate with bitmasks |
| 6 | Intermediate | Pattern | How do you generate all permutations, and how many are there? | pick an unused element for each position; mark used, recurse, unmark (backtrack); n! permutations; O(n x n!) |
| 7 | Intermediate | Pattern | Combination sum (numbers that add up to a target): where does pruning help? | sort candidates; stop when the running sum exceeds the target; start index avoids duplicate combinations; pruning cuts large parts of the tree |
| 8 | Intermediate | Scenario | How would you solve a Sudoku with backtracking? | find an empty cell; try digits 1-9 that are valid in its row, column and box; recurse; undo if stuck; constraint checks prune most branches |
| 9 | Intermediate | Theory | When does recursion become dynamic programming? | the same subproblems are solved repeatedly; cache results (memoisation); exponential becomes polynomial; e.g. Fibonacci, climbing stairs |
| 10 | Advanced | Pattern | N-queens: what state do you track to check a placement in O(1)? | one queen per row, choose a column; sets for used columns, diagonals (r - c) and anti-diagonals (r + c); place, recurse, remove; prunes invalid boards early |
| 11 | Advanced | Scenario | Word search in a grid: how do you avoid using a cell twice and backtrack correctly? | DFS from each cell matching the first letter; mark the cell visited during the path; unmark when returning; stop early on mismatch |
| 12 | Advanced | Scenario | Where does backtracking appear in real software? | solvers: Sudoku, scheduling, timetabling; regex engines; constraint satisfaction (configuration tools); game AI search (with pruning) |

### P-11 · Tree patterns

_DFS/BFS traversals, mirror/symmetric, search, validation, path sum, construction from traversals, LCA_  
File: `dsa_tree_patterns.json`

**Key points**

- Most tree problems are DFS recursion: solve for left and right subtrees, combine at the node (height, diameter, path sums, balanced check).
- BFS with a queue gives level-order answers: level averages, right side view, minimum depth.
- Mirror/symmetric: compare left of one with right of the other recursively.
- Validation (is BST) passes down allowed (min, max) ranges. Path sum passes down the remaining target.
- Construction: preorder gives the root, inorder splits left/right subtrees. Lowest common ancestor: the node where p and q split.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Pattern | How do you find the height (max depth) of a binary tree? | height = 1 + max(height(left), height(right)); base case: empty node = 0; DFS, O(n); or BFS counting levels |
| 2 | Fundamentals | Daily life | Explain DFS vs BFS on a tree with a daily-life example. | exploring a family tree; DFS: follow one branch down to the youngest before going back; BFS: meet the whole generation before the next; BFS finds the closest relatives first |
| 3 | Fundamentals | Pattern | How do you get level-order traversal and why use a queue? | queue starts with the root; process nodes level by level using the queue size; enqueue children; FIFO order matches levels |
| 4 | Fundamentals | Pattern | How do you mirror (invert) a binary tree? | swap left and right children at every node; recursively for both subtrees; O(n); symmetric check compares left.left with right.right |
| 5 | Intermediate | Pattern | Path sum: does any root-to-leaf path add up to a target? | DFS passing the remaining sum; at a leaf, check remaining == node value; return true if either side works; O(n) |
| 6 | Intermediate | Pattern | How do you check if a tree is height-balanced in O(n)? | return the height from each subtree; return -1 (or a flag) if unbalanced; stop early when unbalanced; naive approach recomputes heights: O(n^2) |
| 7 | Intermediate | Pattern | Diameter of a binary tree: what do you compute at each node? | longest path through the node = left height + right height; track the global maximum; return height to the parent; O(n) |
| 8 | Intermediate | Pattern | How do you construct a tree from preorder and inorder traversals? | first preorder element is the root; find it in inorder: left part = left subtree, right part = right subtree; recurse with the right slices; hash map of inorder indexes for O(n) |
| 9 | Advanced | Pattern | Lowest common ancestor in a binary tree: explain the recursion. | if node is null, p or q, return it; recurse left and right; both non-null: this node is the LCA; else return the non-null side |
| 10 | Advanced | Pattern | Serialize and deserialize a binary tree: what approach and why? | preorder with null markers; deserialise by reading in the same order; or level order with nulls; O(n), used to send trees over a network/store them |
| 11 | Advanced | Scenario | Where do tree patterns show up in real systems? | folder size calculation (postorder); HTML/DOM traversal and rendering; organisation charts: lowest common manager (LCA); syntax trees in compilers, scene graphs |

### P-12 · Graph patterns: BFS, DFS, cycles, topological sort

_Traversals, connected components, islands, cycle detection, topological sort, bipartite check, word ladder_  
File: `dsa_graph_patterns.json`

**Key points**

- BFS (queue) explores level by level and gives shortest paths in unweighted graphs; DFS (stack/recursion) goes deep, good for components, cycles and paths.
- Always keep a visited set; on grids mark cells. Both are O(V + E).
- Cycle detection: undirected -> parent check or union-find; directed -> DFS with 3 colours (unvisited, in progress, done).
- Topological sort orders a DAG so every edge goes forward: Kahn's algorithm (BFS on in-degree 0) or DFS postorder reversed. If not all nodes come out, there's a cycle.
- Bipartite: 2-colour with BFS/DFS. Word ladder: BFS over words where edges connect words differing by one letter.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | When would you use BFS and when DFS? | BFS: shortest path in unweighted graphs, level-by-level; DFS: explore all paths, components, cycles, topological order; BFS uses a queue, DFS a stack/recursion; both O(V + E) |
| 2 | Fundamentals | Daily life | Explain BFS with a daily-life example. | news spreading: you tell your friends, they tell theirs; everyone at distance 1 hears first, then distance 2; first time you reach someone is the shortest chain; like ripples in water |
| 3 | Fundamentals | Theory | Why do you need a visited set in graph traversal? | graphs can have cycles; without it you loop forever or revisit nodes; each node processed once keeps O(V + E); mark when enqueuing in BFS to avoid duplicates |
| 4 | Fundamentals | Pattern | Number of islands in a grid: how do you count them? | scan every cell; on unvisited land, start BFS/DFS and mark the whole island; count how many times you start; O(rows x cols) |
| 5 | Intermediate | Pattern | How do you detect a cycle in a directed graph? | DFS with three states: unvisited, visiting, done; an edge to a 'visiting' node means a back edge: cycle; or Kahn's algorithm leaving nodes unprocessed; O(V + E) |
| 6 | Intermediate | Pattern | What is topological sort, and how does Kahn's algorithm work? | order of a DAG where every edge points forward; compute in-degrees; queue nodes with in-degree 0; pop, append, decrease neighbours' in-degrees; if not all nodes are output, there's a cycle |
| 7 | Intermediate | Scenario | Course schedule: can you finish all courses given prerequisites? Which pattern and why? | courses are nodes, prerequisites are edges; possible only if there's no cycle; topological sort / cycle detection; the topological order is a valid study plan |
| 8 | Intermediate | Pattern | How do you check if a graph is bipartite? | colour the start node 0; BFS: colour neighbours the opposite colour; a neighbour with the same colour means not bipartite; handle every component |
| 9 | Advanced | Pattern | Word ladder (shortest transformation from 'hit' to 'cog'): why BFS, and how do you find neighbours efficiently? | each word is a node, one-letter changes are edges; BFS gives the shortest sequence; generate patterns like 'h*t' and map pattern -> words; avoid comparing every pair of words |
| 10 | Advanced | Pattern | Rotting oranges / multi-source BFS: what changes from normal BFS? | start with all sources in the queue at once; each BFS level is one minute; answer = number of levels; O(rows x cols) |
| 11 | Advanced | Scenario | Where are BFS, DFS and topological sort used in real systems? | build tools and package managers (dependency order); social networks: degrees of separation (BFS); web crawlers (BFS); garbage collectors marking reachable objects (DFS) |

### P-13 · Shortest paths and minimum spanning trees

_Dijkstra, Bellman-Ford, BFS for unweighted, Prim's and Kruskal's MST, when to use which_  
File: `dsa_shortest_paths_mst.json`

**Key points**

- Unweighted graph: BFS gives shortest paths in O(V + E).
- Dijkstra: non-negative weights; always expand the closest unvisited node using a min-heap: O((V + E) log V).
- Bellman-Ford: relaxes all edges V - 1 times; works with negative weights and detects negative cycles: O(V x E).
- Minimum spanning tree: connect all nodes with minimum total edge weight and no cycles. Prim's (grow from a node with a heap) or Kruskal's (sort edges, add if no cycle using union-find).
- Real use: maps and navigation, network routing, laying cables/pipes at minimum cost.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is the shortest path problem, and which algorithm fits an unweighted graph? | fewest total cost from source to target; unweighted: BFS; first time BFS reaches a node is the shortest; O(V + E) |
| 2 | Fundamentals | Daily life | Explain Dijkstra's idea with a daily-life example. | planning the fastest route across a city; always settle the nearest unvisited place first; update travel times of its neighbours; once settled, its time can't improve |
| 3 | Fundamentals | Theory | What is a minimum spanning tree? | connects all nodes; no cycles, V - 1 edges; minimum total edge weight; not the same as shortest paths from one node |
| 4 | Intermediate | Theory | How does Dijkstra's algorithm work, and what is its complexity? | distances start at infinity, source 0; min-heap picks the closest unsettled node; relax its edges (update shorter distances); O((V + E) log V) |
| 5 | Intermediate | Theory | Why does Dijkstra fail with negative edge weights? | it assumes a settled node's distance is final; a negative edge found later could make it shorter; greedy choice breaks; use Bellman-Ford instead |
| 6 | Intermediate | Theory | How does Bellman-Ford work, and when would you use it? | relax every edge V - 1 times; handles negative weights; one more pass that still improves = negative cycle; O(V x E), slower than Dijkstra |
| 7 | Intermediate | Theory | Compare Prim's and Kruskal's algorithms. | Prim: grow one tree from a start node using a min-heap of edges; Kruskal: sort all edges, add the cheapest that doesn't form a cycle (union-find); both O(E log E) / O(E log V); Kruskal suits sparse edge lists, Prim dense graphs |
| 8 | Intermediate | Scenario | A city wants to connect 50 villages with roads at minimum total cost. Which algorithm and why? | minimum spanning tree; every village connected, no wasted cycles; Kruskal or Prim; edge weights = construction cost |
| 9 | Advanced | Scenario | Currency exchange: detecting an arbitrage opportunity. Which algorithm? | nodes are currencies, edges are exchange rates; use -log(rate) as weights; an arbitrage = negative cycle; Bellman-Ford detects it |
| 10 | Advanced | Pattern | Network delay time / cheapest flight within K stops: how do you adapt shortest paths? | network delay: Dijkstra from the source, answer = max distance; K stops: Bellman-Ford limited to K + 1 rounds, or BFS with state (node, stops); state must include the constraint; prune when a state is worse |
| 11 | Advanced | Scenario | How do real navigation apps find routes fast on graphs with millions of nodes? | Dijkstra alone is too slow at that scale; A* uses a distance heuristic to search toward the goal; precomputation: contraction hierarchies; live traffic updates the edge weights |

### P-14 · Dynamic programming

_Overlapping subproblems + optimal substructure, memoisation vs tabulation, 1D/2D DP, knapsack, LCS, common patterns_  
File: `dsa_dp.json`

**Key points**

- DP works when a problem has overlapping subproblems (same sub-question asked many times) and optimal substructure (best answer built from best sub-answers).
- Top-down: recursion + memoisation. Bottom-up: fill a table from small to large (tabulation); often reducible to O(1) or one-row space.
- Steps: define the state (what dp[i] means), the transition (how it's computed), base cases, and the answer location.
- Families: 1D (climbing stairs, house robber), 0/1 knapsack and subset sum, unbounded knapsack (coin change), strings (LCS, edit distance), grids (unique paths), LIS, intervals.
- Complexity = number of states x work per state.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is dynamic programming, and what two properties must a problem have? | solve subproblems once and reuse the answers; overlapping subproblems; optimal substructure; turns exponential recursion into polynomial time |
| 2 | Fundamentals | Daily life | Explain DP with a daily-life example. | if someone asks 1+1+1+1 = ? you count 4; add one more and you say 5 instantly; you remembered the previous answer; no recomputation; or reusing yesterday's travel times when planning today's route |
| 3 | Fundamentals | Theory | Memoisation vs tabulation: what's the difference and the trade-offs? | memoisation: top-down recursion + cache; tabulation: bottom-up loops filling a table; memoisation only computes needed states, but uses the call stack; tabulation avoids recursion and allows space optimisation |
| 4 | Fundamentals | Pattern | Climbing stairs (1 or 2 steps at a time): define the DP. | dp[i] = ways to reach step i; dp[i] = dp[i-1] + dp[i-2]; base: dp[0] = 1, dp[1] = 1; O(n) time, O(1) space with two variables |
| 5 | Intermediate | Pattern | House robber (no two adjacent houses): state and transition? | dp[i] = max money from the first i houses; dp[i] = max(dp[i-1], dp[i-2] + value[i]); skip or take; O(n), O(1) space |
| 6 | Intermediate | Pattern | Coin change (fewest coins to make an amount): how does the DP work? | dp[a] = fewest coins for amount a; dp[a] = min over coins of dp[a - coin] + 1; dp[0] = 0, unreachable = infinity; O(amount x coins); greedy fails for some coin sets |
| 7 | Intermediate | Pattern | 0/1 knapsack: what are the state and the choice? | dp[i][w] = best value using the first i items with capacity w; choice: skip item i, or take it if it fits; dp[i][w] = max(dp[i-1][w], dp[i-1][w - wt] + val); O(n x W), can use one row iterating w backwards |
| 8 | Intermediate | Pattern | Longest common subsequence of two strings: define the table. | dp[i][j] = LCS of first i chars of A and first j of B; equal chars: dp[i-1][j-1] + 1; else max(dp[i-1][j], dp[i][j-1]); O(n x m); used by diff tools |
| 9 | Intermediate | Scenario | How do you recognise that a problem needs DP rather than greedy? | asks for count of ways, min/max, or is it possible; choices now affect later options; greedy counterexample exists; brute force recursion repeats subproblems |
| 10 | Advanced | Pattern | Edit distance (minimum insert/delete/replace operations): explain the transition. | dp[i][j] = cost to turn A[:i] into B[:j]; same char: dp[i-1][j-1]; else 1 + min(insert, delete, replace); used in spell checkers and DNA alignment |
| 11 | Advanced | Pattern | Longest increasing subsequence: O(n^2) DP and the O(n log n) idea. | dp[i] = LIS ending at i, check all j < i: O(n^2); faster: keep tails array of smallest ending values; binary search where each number fits; length of tails = LIS length |
| 12 | Advanced | Scenario | Where is dynamic programming used in real software? | diff tools and version control (LCS); spell check / autocorrect (edit distance); route planning and resource allocation; speech recognition and bioinformatics (sequence alignment) |

### P-15 · Greedy algorithms

_Locally best choice each step: when it is correct, exchange arguments, activity selection, jump game, Huffman, greedy + heap_  
File: `dsa_greedy.json`

**Key points**

- A greedy algorithm makes the best-looking choice at each step and never revisits it.
- It is correct only when the problem has the greedy-choice property (a locally best choice is part of some optimal solution) and optimal substructure. Prove with an exchange argument or a counterexample check.
- Classic: activity/meeting selection (earliest end time first), jump game, gas station, fractional knapsack, Huffman coding, minimum platforms.
- Often paired with sorting (O(n log n)) or a heap (task scheduler, IPO, refuelling stops).
- When greedy fails (0/1 knapsack, coin change with odd coins), use DP.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is a greedy algorithm? | make the locally best choice at each step; never undo a choice; usually simple and fast; only correct for problems with the greedy-choice property |
| 2 | Fundamentals | Daily life | Give a daily-life example of greedy choice, and one where greedy goes wrong. | giving change with the largest note first works for Rs 10/20/50/100; fails for coins like 1, 3, 4 when making 6 (4+1+1 vs 3+3); always taking the shortest next road may not give the shortest trip; greedy works only for some structures |
| 3 | Fundamentals | Pattern | Activity selection (maximum non-overlapping meetings): which greedy rule and why? | sort by end time; pick a meeting if it starts after the last picked ends; ending earliest leaves the most room; O(n log n) |
| 4 | Fundamentals | Theory | Greedy vs dynamic programming: what's the difference? | greedy commits to one choice per step; DP explores all choices via subproblems; greedy is faster but not always correct; DP is safe when choices interact |
| 5 | Intermediate | Pattern | Jump game (can you reach the last index?): explain the greedy. | track the furthest reachable index; for each index within reach, update furthest = max(furthest, i + nums[i]); if i > furthest, stuck; O(n) |
| 6 | Intermediate | Pattern | Gas station (circular route): what is the greedy insight? | if total gas < total cost, impossible; track the running tank; if it goes negative, start after this station; O(n) |
| 7 | Intermediate | Theory | How do you check if a greedy approach is correct? | exchange argument: swapping in the greedy choice doesn't make an optimal answer worse; try small counterexamples; look for a proof of the greedy-choice property; if unsure, DP is safer |
| 8 | Intermediate | Pattern | Last stone weight / task scheduler: why combine greedy with a heap? | greedy always needs the current largest/most frequent; a max-heap gives it in O(log n); update and push back; O(n log n) |
| 9 | Advanced | Pattern | Minimum number of refuelling stops: how does greedy + heap work? | drive as far as fuel allows, pushing passed stations' fuel into a max-heap; when stuck, refuel from the biggest station passed; count stops; O(n log n) |
| 10 | Advanced | Theory | What is Huffman coding, and why is it greedy? | variable-length codes, frequent symbols get shorter codes; repeatedly merge the two least frequent nodes (min-heap); produces an optimal prefix code; used in ZIP/JPEG/MP3 compression |
| 11 | Advanced | Scenario | Where are greedy algorithms used in real systems? | Dijkstra, Prim, Kruskal are greedy; CPU and job scheduling heuristics; compression (Huffman); making change, caching eviction heuristics |

### P-16 · Bit manipulation

_Binary representation, AND/OR/XOR/NOT, shifts, masks, set/clear/toggle/check bits, XOR tricks, counting bits, subsets with bitmasks_  
File: `dsa_bit_manipulation.json`

**Key points**

- Numbers are stored in binary; bit operations work on each bit: AND (&), OR (|), XOR (^), NOT (~), left shift (<<, x2), right shift (>>, /2).
- Masks: check bit i with x & (1 << i); set with x | (1 << i); clear with x & ~(1 << i); toggle with x ^ (1 << i).
- XOR facts: a ^ a = 0, a ^ 0 = a, order doesn't matter -> find the single non-duplicate number, swap without a temp.
- x & (x - 1) removes the lowest set bit: power-of-two check and counting set bits (Brian Kernighan) in O(number of set bits).
- Bitmasks represent subsets of n items (2^n masks): subset enumeration, DP over subsets, permissions/feature flags. Negative numbers use two's complement.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What are the basic bitwise operators, and what does each do? | AND: 1 only if both bits are 1; OR: 1 if either is 1; XOR: 1 if the bits differ; NOT flips bits; shifts move bits left/right (x2, /2) |
| 2 | Fundamentals | Theory | How do you check, set, clear and toggle the i-th bit of a number? | check: x & (1 << i) != 0; set: x / (1 << i); clear: x & ~(1 << i); toggle: x ^ (1 << i) |
| 3 | Fundamentals | Daily life | Explain bitmasks with a daily-life example. | a row of light switches, each on or off; one number stores the state of all switches; e.g. which days of the week an alarm rings (7 bits); flip or check one switch without touching the others |
| 4 | Fundamentals | Theory | How do you check if a number is even or odd using bits, and why does it work? | x & 1; last bit is 1 for odd, 0 for even; the last bit is the 2^0 place; faster than modulo in low-level code |
| 5 | Intermediate | Pattern | Every number in an array appears twice except one. Find it in O(n) time and O(1) space. | XOR all the numbers; a ^ a = 0 cancels the pairs; a ^ 0 = a leaves the single one; order doesn't matter |
| 6 | Intermediate | Pattern | How do you check if a number is a power of two? | n > 0 and n & (n - 1) == 0; a power of two has exactly one set bit; n - 1 flips that bit and all below it; O(1) |
| 7 | Intermediate | Pattern | How do you count the number of set bits (1s) in a number? | loop: n &= n - 1 removes the lowest set bit each time; count the iterations; O(number of set bits); or built-ins like popcount / bin(n).count('1') |
| 8 | Intermediate | Pattern | How do bitmasks generate all subsets of a set of n items? | each mask from 0 to 2^n - 1 is one subset; bit i set = item i included; O(n x 2^n); works for small n (about 20) |
| 9 | Intermediate | Scenario | Where is bit manipulation used in real software? | permissions and feature flags in one integer (Unix rwx = 7); network masks (IP subnets); compression, hashing, graphics/colours (RGB in one int); Bloom filters and bitsets for compact memory |
| 10 | Advanced | Theory | How are negative numbers stored (two's complement), and why does it matter for bit tricks? | invert the bits and add 1; the highest bit is the sign; -x = ~x + 1, so x & -x gives the lowest set bit; right shift of negatives may keep the sign (arithmetic shift) |
| 11 | Advanced | Pattern | Two numbers appear once and all others twice. How do you find both with XOR? | XOR everything = a ^ b; pick any set bit of a ^ b (they differ there); split numbers into two groups by that bit; XOR each group to get a and b |
| 12 | Advanced | Theory | What is DP over bitmasks, and where is it used? | state includes a mask of which items are used; e.g. travelling salesman: dp[mask][last city]; O(2^n x n^2) instead of n!; only for small n |
| 13 | Advanced | Scenario | How would you store which of 1 billion user ids have seen a notification, using little memory? | a bitset: one bit per user id; 1 billion bits = about 125 MB; check/set with shifts and masks; or a Bloom filter if small false positives are OK |
