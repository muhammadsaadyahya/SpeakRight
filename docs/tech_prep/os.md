# Technical prep: Operating Systems

_Generated from `backend/app/learn/tech/os/` (edit the JSON, then re-run `scripts/tech_bank_md.py`)._

Operating system concepts asked in software interviews: processes, scheduling, concurrency, memory, files and Linux basics.

10 topics, 120 questions. Each question: depth, type, and the points a good answer covers (the judge's checklist).

## Contents

- **1. Processes and CPU**: OS-1 What an operating system does, OS-2 Processes and threads, OS-3 CPU scheduling
- **2. Concurrency**: OS-4 Synchronisation: race conditions, mutexes and semaphores, OS-5 Deadlocks, OS-6 Classic concurrency problems and IPC
- **3. Memory, storage and I/O**: OS-7 Memory management and virtual memory, OS-8 Page replacement and thrashing, OS-9 File systems and I/O, OS-10 Linux and OS knowledge for developers

---

## 1. Processes and CPU

### OS-1 · What an operating system does

_Kernel, user vs kernel mode, system calls, interrupts, booting, types of kernels_  
File: `os_intro.json`

**Key points**

- The OS manages hardware (CPU, memory, disks, devices) and gives programs safe, simple abstractions (processes, files, sockets).
- The kernel runs in privileged kernel mode; apps run in user mode and request services through system calls (read, write, fork, open).
- Interrupts let hardware signal the CPU (keyboard, disk done, timer); the timer interrupt enables multitasking.
- Kernel types: monolithic (Linux), microkernel (minimal kernel, services in user space), hybrid (Windows, macOS).
- Boot: firmware (BIOS/UEFI) -> bootloader -> kernel -> init/systemd -> user programs.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is an operating system, and what does it do? | manages hardware resources; provides abstractions: processes, files, memory; isolates and protects programs; schedules CPU time |
| 2 | Fundamentals | Theory | What is the kernel? | core of the OS; runs in privileged mode; manages CPU, memory, devices; always resident in memory |
| 3 | Fundamentals | Daily life | Explain the OS with a daily-life example. | a hotel manager; guests (apps) don't access the kitchen or wiring directly; they request services from reception (system calls); manager allocates rooms and staff fairly |
| 4 | Fundamentals | Theory | What is a system call? | the way a program asks the kernel for a service; e.g. open, read, write, fork; switches from user mode to kernel mode; libraries wrap them |
| 5 | Intermediate | Theory | Why are there user mode and kernel mode? | protect the system from buggy/malicious programs; user mode can't access hardware directly; kernel mode has full privileges; a crash in an app doesn't crash the OS |
| 6 | Intermediate | Theory | What is an interrupt? | signal that makes the CPU pause and handle an event; hardware (keyboard, disk, timer) or software (exceptions, traps); interrupt handler runs; enables responsiveness and multitasking |
| 7 | Intermediate | Theory | Monolithic vs microkernel? | monolithic: drivers and services inside the kernel, fast (Linux); microkernel: minimal kernel, services in user space, more isolation; microkernel has message-passing overhead; hybrids in Windows/macOS |
| 8 | Intermediate | Scenario | What happens when you double-click an app icon, from the OS's point of view? | shell asks the OS to create a process; loads the program from disk into memory; sets up address space and starts a thread; scheduler gives it CPU time |
| 9 | Intermediate | Theory | What happens during booting? | firmware (BIOS/UEFI) checks hardware; bootloader loads the kernel; kernel initialises drivers and memory; starts init/systemd, then services and login |
| 10 | Advanced | Theory | What is the cost of a system call, and why do high-performance programs reduce them? | mode switch and checks add overhead; many small reads/writes are slow; use buffering and batching; newer APIs like io_uring reduce calls |
| 11 | Advanced | Theory | What are device drivers? | kernel code that talks to specific hardware; translate generic requests into device commands; buggy drivers can crash the system; loaded as modules in Linux |
| 12 | Advanced | Theory | What is a virtual machine vs a container from the OS perspective? | VM: full guest OS on a hypervisor; container: processes isolated by the host kernel (namespaces, cgroups); containers are lighter and faster to start; VMs give stronger isolation |

### OS-2 · Processes and threads

_Process vs thread, PCB, process states, context switching, fork/exec, user vs kernel threads, multiprocessing vs multithreading_  
File: `os_process_thread.json`

**Key points**

- A process is a running program with its own address space, files and resources; the OS tracks it in a process control block (PCB).
- Threads are units of execution inside a process; they share memory and files but have their own stack and registers.
- Process states: new, ready, running, waiting (blocked), terminated.
- Context switch: save one task's CPU state, load another's; costly (cache effects), cheaper between threads of one process.
- fork() copies a process (copy-on-write); exec() replaces its program. Python's GIL limits CPU-parallel threads: use processes.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is the difference between a process and a thread? | process: independent program with its own memory; thread: execution unit inside a process, shares its memory; threads are lighter to create and switch; a crash in one thread can kill the process |
| 2 | Fundamentals | Theory | What are the states of a process? | new; ready; running; waiting/blocked, terminated |
| 3 | Fundamentals | Daily life | Explain processes and threads with a daily-life example. | a restaurant is a process with its own kitchen (memory); the cooks are threads sharing the same kitchen; another restaurant has its own separate kitchen; cooks must coordinate over shared utensils |
| 4 | Fundamentals | Theory | What is a context switch? | CPU switches from one task to another; save registers/program counter, load the next; overhead with no useful work; too many switches slow the system |
| 5 | Intermediate | Theory | What is in a process control block? | process id and state; program counter and registers; memory info (page tables); open files, scheduling info |
| 6 | Intermediate | Theory | What do fork() and exec() do? | fork creates a child copy of the process; copy-on-write makes it cheap; exec replaces the process's program; shells use fork + exec to run commands |
| 7 | Intermediate | Scenario | Chrome runs each tab as a separate process. Why? | a crashing tab doesn't crash the browser; security isolation between sites; separate memory; costs more memory |
| 8 | Intermediate | Theory | Multiprocessing vs multithreading: when to use each? | threads: shared memory, I/O-bound tasks, lighter; processes: isolation, CPU-bound in Python (GIL); threads need synchronisation; processes communicate via IPC |
| 9 | Intermediate | Theory | What is the Python GIL, and how does it affect threads? | global interpreter lock: one thread runs Python bytecode at a time; threads don't speed up CPU-bound Python code; fine for I/O-bound work; use multiprocessing or native extensions |
| 10 | Advanced | Theory | User-level vs kernel-level threads? | user threads managed by a library, kernel unaware; fast switching but one blocking call can block all; kernel threads scheduled by the OS; modern runtimes map many user tasks onto kernel threads (green threads, coroutines) |
| 11 | Advanced | Theory | What are zombie and orphan processes? | zombie: finished child whose parent hasn't read its exit status; orphan: parent died, adopted by init; zombies waste process table entries; parent should wait() for children |
| 12 | Advanced | Scenario | A server creates a new thread per request and crashes under load. Why, and what is better? | threads use memory (stacks) and scheduling overhead; thousands of threads thrash; use a thread pool; or async I/O / event loop |

### OS-3 · CPU scheduling

_FCFS, SJF, priority, round robin, multilevel queues, preemption, starvation, metrics_  
File: `os_scheduling.json`

**Key points**

- The scheduler decides which ready process/thread runs next on the CPU.
- FCFS (simple, convoy effect), SJF/SRTF (minimal average waiting time, needs burst estimates, can starve long jobs), priority (starvation fixed by aging), round robin (time quantum, fair and responsive).
- Preemptive schedulers can interrupt a running task (timer interrupt); non-preemptive wait for it to yield.
- Metrics: turnaround time, waiting time, response time, throughput, CPU utilisation.
- Real OSes use multilevel feedback queues / fair schedulers (Linux CFS/EEVDF) favouring interactive tasks.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is CPU scheduling, and why is it needed? | many processes, few CPUs; decides who runs next; keeps CPU busy and the system responsive; fairness between tasks |
| 2 | Fundamentals | Theory | Explain FCFS and round robin. | FCFS: in arrival order, simple; long jobs delay short ones (convoy effect); round robin: each gets a time slice in turn; fair and responsive |
| 3 | Fundamentals | Daily life | Explain scheduling algorithms with a daily-life example. | a single doctor with many patients; first come first served: one long case delays everyone; shortest job first: quick check-ups first; emergencies first = priority scheduling |
| 4 | Fundamentals | Theory | Preemptive vs non-preemptive scheduling? | preemptive: OS can interrupt a running task; non-preemptive: task runs until it waits or finishes; preemption improves responsiveness; needs timer interrupts and care with shared data |
| 5 | Intermediate | Theory | Why does SJF minimise average waiting time, and what's its problem? | short jobs finish first, fewer jobs wait behind long ones; need to know/predict burst length; long jobs can starve; SRTF is the preemptive version |
| 6 | Intermediate | Theory | What is starvation, and how does aging fix it? | low-priority tasks never get CPU; aging increases priority as they wait; eventually they run; fairness |
| 7 | Intermediate | Theory | How does the time quantum affect round robin? | too small: many context switches, overhead; too large: behaves like FCFS, poor response; typically milliseconds; balance responsiveness and overhead |
| 8 | Intermediate | Theory | Turnaround time vs waiting time vs response time? | turnaround: completion - arrival; waiting: time spent in the ready queue; response: time until first run; interactive systems care about response |
| 9 | Intermediate | Scenario | Why does your laptop stay responsive to typing while a big compile runs? | interactive tasks get priority/boosts; preemptive scheduling with time slices; compile uses its share; multiple cores |
| 10 | Advanced | Theory | What is a multilevel feedback queue? | several queues with different priorities and quanta; new/interactive tasks start high; CPU-heavy tasks move down; adapts without knowing burst times |
| 11 | Advanced | Theory | What is priority inversion? | low-priority task holds a lock a high-priority task needs; medium-priority tasks run in between; high-priority task waits too long; fix: priority inheritance |
| 12 | Advanced | Scenario | How does scheduling relate to a web server's thread pool and request queue? | requests wait in a queue (like a ready queue); pool size = number of 'CPUs'; FIFO by default, priority for important requests; long requests can starve short ones without separate pools |

---

## 2. Concurrency

### OS-4 · Synchronisation: race conditions, mutexes and semaphores

_Critical sections, race conditions, mutex, semaphore (binary/counting), monitors, condition variables, atomic operations_  
File: `os_sync.json`

**Key points**

- A race condition happens when threads access shared data concurrently and the result depends on timing.
- Critical section: code that touches shared data; requirements: mutual exclusion, progress, bounded waiting.
- Mutex: lock owned by one thread at a time. Semaphore: counter allowing up to N threads (binary semaphore ~ lock, counting for pools).
- Condition variables let threads wait for a condition while releasing the lock; monitors bundle lock + conditions (Java synchronized).
- Atomic operations (compare-and-swap) enable lock-free counters; spinlocks busy-wait (only for very short waits).

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is a race condition? | concurrent access to shared data; result depends on timing; e.g. two threads incrementing a counter lose updates; fix with synchronisation |
| 2 | Fundamentals | Theory | What is a critical section? | code accessing shared resources; only one thread at a time should run it; protected by a lock; keep it short |
| 3 | Fundamentals | Daily life | Explain a mutex vs a semaphore with a daily-life example. | mutex: the single key to a washroom, one person at a time; semaphore: a parking lot with 10 spaces and a counter; the counter lets 10 cars in, then others wait; key holder must return the key |
| 4 | Fundamentals | Theory | What is a mutex? | mutual exclusion lock; one thread holds it at a time; others block until released; owner must unlock |
| 5 | Intermediate | Theory | Binary vs counting semaphore? | binary: 0/1, like a lock; counting: allows up to N concurrent users; wait (P) decrements, signal (V) increments; counting for connection pools/limits |
| 6 | Intermediate | Theory | Why is 'count++' not thread-safe? | it's read, add, write: three steps; two threads read the same value; one update is lost; use a lock or atomic increment |
| 7 | Intermediate | Theory | What is a condition variable? | lets a thread wait until a condition is true; releases the lock while waiting; another thread signals/notifies; used in producer-consumer queues |
| 8 | Intermediate | Scenario | A web server limits outgoing calls to an API to 5 at a time. Which primitive would you use? | counting semaphore with 5 permits; acquire before the call, release after; extra callers wait; asyncio.Semaphore in async code |
| 9 | Intermediate | Theory | What is a spinlock, and when is it appropriate? | lock that busy-waits in a loop; no sleep/wake overhead; only for very short critical sections on multi-core; wastes CPU otherwise |
| 10 | Advanced | Theory | What is compare-and-swap (CAS)? | atomic instruction: update only if the value is still expected; basis of lock-free structures and atomic counters; retry on failure; ABA problem |
| 11 | Advanced | Theory | What are the requirements for a correct critical-section solution? | mutual exclusion; progress (no unnecessary blocking); bounded waiting (no starvation); Peterson's algorithm as a classic example |
| 12 | Advanced | Scenario | Async single-threaded code (Dart/JS/Python asyncio) can still have race conditions. How? | state can change between awaits; two tasks interleave at await points; check-then-act across an await is unsafe; use locks (asyncio.Lock) or design without shared mutable state |

### OS-5 · Deadlocks

_Four Coffman conditions, resource allocation graphs, prevention, avoidance (banker's algorithm), detection and recovery, livelock_  
File: `os_deadlock.json`

**Key points**

- Deadlock: a set of processes each waiting for a resource held by another, so none can proceed.
- Four necessary conditions: mutual exclusion, hold and wait, no preemption, circular wait.
- Prevention: break a condition (e.g. global lock ordering breaks circular wait; request all resources at once).
- Avoidance: only grant requests that keep the system in a safe state (banker's algorithm). Detection: find cycles in a wait-for graph, then recover (kill/rollback).
- Livelock: tasks keep reacting to each other without progress; starvation: one task never gets resources.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is a deadlock? | processes waiting for each other forever; each holds a resource the other needs; no progress; needs outside intervention |
| 2 | Fundamentals | Theory | What are the four conditions for deadlock? | mutual exclusion; hold and wait; no preemption; circular wait |
| 3 | Fundamentals | Daily life | Explain deadlock with a daily-life example. | four cars at a 4-way junction, each waiting for the car on its right; nobody moves; each holds its spot and wants another; someone must back up to break it |
| 4 | Fundamentals | Theory | How can you prevent deadlocks in your code? | acquire locks in a fixed global order; hold locks briefly; use timeouts/tryLock; avoid nested locks |
| 5 | Intermediate | Theory | Deadlock prevention vs avoidance vs detection? | prevention: design so a condition can't happen; avoidance: check each request keeps a safe state; detection: allow, find cycles, recover; trade-offs in overhead and flexibility |
| 6 | Intermediate | Theory | What is the banker's algorithm (idea)? | processes declare maximum needs; grant a request only if a safe sequence still exists; otherwise wait; rarely used in general OSes (needs max needs) |
| 7 | Intermediate | Theory | Deadlock vs livelock vs starvation? | deadlock: everyone blocked; livelock: everyone active but no progress (polite people stepping aside); starvation: one task never gets a turn; different fixes |
| 8 | Intermediate | Scenario | Transfer(A, B) locks A then B; Transfer(B, A) locks B then A. What can happen, and how do you fix it? | deadlock when both run at once; each holds one lock; always lock accounts in id order; or a single lock / tryLock with retry |
| 9 | Intermediate | Theory | How do databases deal with deadlocks? | detect cycles in the wait-for graph; abort one transaction; the app retries; keep transactions short and ordered |
| 10 | Advanced | Theory | How do you detect deadlock in a running program? | thread dumps show threads waiting on locks; look for a cycle; tools in JVM/Go detect some; logs with lock timeouts |
| 11 | Advanced | Theory | Why do most operating systems ignore deadlocks (ostrich approach)? | prevention/avoidance cost too much; deadlocks are rare in general use; users restart the process; critical systems use stricter approaches |
| 12 | Advanced | Scenario | Design a dining philosophers solution without deadlock. | order resources: always pick up the lower-numbered fork first; or allow at most N-1 philosophers to sit; or a waiter (arbitrator); avoid starvation too |

### OS-6 · Classic concurrency problems and IPC

_Producer-consumer, readers-writers, dining philosophers, sleeping barber; pipes, message queues, shared memory, sockets, signals_  
File: `os_classic_problems.json`

**Key points**

- Producer-consumer (bounded buffer): producers wait when full, consumers wait when empty; solved with a mutex + two semaphores/condition variables or a blocking queue.
- Readers-writers: many readers or one writer; choose reader or writer preference (starvation risk).
- Dining philosophers: deadlock and starvation with shared resources; fixed by ordering or limiting diners.
- IPC (inter-process communication): pipes, message queues, shared memory (fastest, needs sync), sockets (also across machines), signals.
- These patterns appear in real systems: job queues, caches with read-write locks, connection pools.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is the producer-consumer problem? | producers add items to a shared buffer; consumers remove them; buffer has limited size; must avoid overflow, underflow and races |
| 2 | Fundamentals | Theory | What is IPC, and why is it needed? | inter-process communication; processes have separate memory; need to exchange data or signals; pipes, sockets, shared memory, message queues |
| 3 | Fundamentals | Daily life | Explain producer-consumer with a daily-life example. | a bakery: bakers put bread on a shelf, customers take it; shelf has limited space; bakers wait if full, customers wait if empty; the shelf must be shared safely |
| 4 | Fundamentals | Theory | Name common IPC mechanisms. | pipes; message queues; shared memory; sockets and signals |
| 5 | Intermediate | Theory | How do you solve producer-consumer with semaphores? | mutex for buffer access; 'empty' semaphore counts free slots; 'full' semaphore counts items; producer waits on empty, consumer on full |
| 6 | Intermediate | Theory | What is the readers-writers problem? | many readers can read together; writers need exclusive access; reader preference can starve writers; read-write locks |
| 7 | Intermediate | Theory | Shared memory vs message passing? | shared memory: fastest, needs synchronisation; message passing: simpler, safer, copying cost; sockets work across machines; choose by speed vs safety |
| 8 | Intermediate | Scenario | Where do you see producer-consumer in web backends? | request handlers producing jobs for background workers; Celery/RQ queues; logging pipelines; Kafka producers and consumers |
| 9 | Intermediate | Theory | What is a pipe? | one-way byte stream between processes; e.g. 'ls / grep txt' in a shell; anonymous or named (FIFO); kernel buffers the data |
| 10 | Advanced | Theory | What are signals in Unix? | asynchronous notifications to a process; SIGINT (Ctrl+C), SIGTERM, SIGKILL; handlers can catch most (not SIGKILL); graceful shutdown on SIGTERM |
| 11 | Advanced | Scenario | How would you implement a bounded job queue in Python for an API that calls a rate-limited provider? | queue.Queue/asyncio.Queue with maxsize; worker tasks consume; semaphore limits concurrent calls; back-pressure when the queue is full |
| 12 | Advanced | Theory | What is the sleeping barber problem, and what does it model? | barber sleeps when no customers; limited waiting chairs; customers leave if full; models servers with limited queues |

---

## 3. Memory, storage and I/O

### OS-7 · Memory management and virtual memory

_Address spaces, paging, page tables, TLB, virtual memory, segmentation, fragmentation, stack vs heap_  
File: `os_memory.json`

**Key points**

- Each process sees its own virtual address space; the OS and MMU map virtual pages to physical frames using page tables.
- Paging splits memory into fixed-size pages (e.g. 4 KB): no external fragmentation, some internal fragmentation.
- The TLB caches recent translations to make address translation fast.
- Virtual memory lets processes use more memory than RAM by keeping some pages on disk; a page fault loads a page when needed (demand paging).
- Process memory layout: code, data, heap (dynamic, grows up), stack (function calls, grows down).

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is virtual memory? | each process gets its own large address space; mapped to physical RAM by the OS; pages not in use can live on disk; isolation and more usable memory |
| 2 | Fundamentals | Theory | What is paging? | memory split into fixed-size pages and frames; page table maps virtual pages to frames; no external fragmentation; pages loaded on demand |
| 3 | Fundamentals | Daily life | Explain virtual memory with a daily-life example. | a library where you see a full catalogue (virtual space); only some books are on your desk (RAM); others are fetched from storage when needed (page fault); fetching from storage is slow |
| 4 | Fundamentals | Theory | Stack vs heap memory? | stack: function frames, local variables, automatic, fast; heap: dynamic allocation, managed by allocator/GC; stack limited in size; heap can fragment and leak |
| 5 | Intermediate | Theory | What is a page fault? | accessing a page not in RAM; OS loads it from disk; then the instruction retries; many page faults slow everything |
| 6 | Intermediate | Theory | What is the TLB? | translation lookaside buffer; cache of recent page translations; avoids walking the page table each access; TLB misses are costly |
| 7 | Intermediate | Theory | Internal vs external fragmentation? | internal: wasted space inside allocated blocks; external: free memory split into small unusable holes; paging removes external fragmentation; compaction fixes external at a cost |
| 8 | Intermediate | Theory | How does virtual memory provide isolation and security? | processes can't see each other's memory; page permissions (read/write/execute); kernel memory protected; segmentation faults on invalid access |
| 9 | Intermediate | Scenario | Your app crashes with 'stack overflow'. What happened? | too deep recursion or huge local arrays; stack has a fixed limit; convert recursion to iteration; or increase the stack size carefully |
| 10 | Advanced | Theory | What is copy-on-write? | fork shares pages between parent and child; pages copied only when one writes; fast process creation; used in many systems (snapshots, Docker layers) |
| 11 | Advanced | Theory | What is memory-mapped I/O / mmap? | map a file into the address space; read/write like memory; OS pages data in and out; used by databases and large-file processing |
| 12 | Advanced | Theory | Paging vs segmentation? | paging: fixed-size blocks, invisible to programs; segmentation: variable-size logical segments (code, stack); segmentation causes external fragmentation; modern systems mostly use paging |

### OS-8 · Page replacement and thrashing

_FIFO, LRU, optimal, clock algorithm, Belady's anomaly, working set, thrashing_  
File: `os_page_replacement.json`

**Key points**

- When RAM is full and a new page is needed, the OS evicts a page using a replacement policy.
- Optimal (evict the page used farthest in future) is the theoretical best; FIFO is simple but suffers Belady's anomaly; LRU approximates optimal.
- Real OSes use approximations like the clock (second-chance) algorithm with reference bits.
- Working set: pages a process actively uses; if total working sets exceed RAM, the system thrashes (constantly paging, little real work).
- Fix thrashing: reduce the number of processes, add RAM, improve locality.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | Why do we need page replacement algorithms? | RAM is limited; new pages need free frames; choose which page to evict; good choices reduce page faults |
| 2 | Fundamentals | Theory | Explain FIFO and LRU page replacement. | FIFO: evict the oldest loaded page; LRU: evict the least recently used page; LRU uses access history; LRU usually performs better |
| 3 | Fundamentals | Daily life | Explain LRU replacement with a daily-life example. | a small study desk with room for 5 books; when you need a 6th, you put back the one you haven't touched longest; recently used books stay; fewer trips to the shelf |
| 4 | Fundamentals | Theory | What is the optimal page replacement algorithm? | evict the page that won't be used for the longest time; needs future knowledge; used as a benchmark; not implementable in practice |
| 5 | Intermediate | Theory | What is thrashing? | system spends most time swapping pages; processes don't have enough frames for their working set; CPU utilisation drops; everything slows down dramatically |
| 6 | Intermediate | Theory | What is the clock (second-chance) algorithm? | pages in a circular list with a reference bit; pointer skips pages with bit 1 (clearing it); evicts the first page with bit 0; cheap approximation of LRU |
| 7 | Intermediate | Theory | What is Belady's anomaly? | more frames can cause more page faults; happens with FIFO; not with stack algorithms like LRU; shows FIFO's weakness |
| 8 | Intermediate | Scenario | Your laptop becomes extremely slow with many Chrome tabs open, and the disk light is constantly on. What is happening? | memory is full; OS is paging/swapping constantly (thrashing); close tabs/apps to reduce the working set; add RAM |
| 9 | Intermediate | Theory | What is the working set? | pages a process actively uses in a time window; if it fits in RAM, few page faults; OS can allocate frames by working set; basis for preventing thrashing |
| 10 | Advanced | Theory | Why is exact LRU expensive to implement in hardware/OS? | needs updating order on every memory access; too costly; approximations with reference bits; clock/aging algorithms |
| 11 | Advanced | Scenario | How do page replacement ideas relate to application caches? | same problem: limited fast storage; LRU/LFU eviction in Redis and app caches; working set = hot data; cache thrashing when hot data exceeds capacity |
| 12 | Advanced | Theory | How does locality of reference affect performance? | temporal: recently used data is used again; spatial: nearby data is used soon; caches and paging exploit locality; good data layouts run faster |

### OS-9 · File systems and I/O

_Files, directories, inodes, allocation methods, journaling, buffering and caching, blocking vs non-blocking I/O, disk vs SSD_  
File: `os_files_io.json`

**Key points**

- A file system organises data on disk into files and directories; metadata (size, permissions, block locations) lives in inodes (Unix).
- Allocation: contiguous (fast, fragmentation), linked, indexed (inodes with block pointers).
- Journaling (ext4, NTFS) logs changes before applying them so the file system recovers consistently after a crash.
- The OS caches file data in RAM (page cache) and buffers writes; fsync forces data to disk.
- I/O models: blocking, non-blocking, I/O multiplexing (select/epoll), async I/O; event loops (Node, asyncio) build on epoll/kqueue/IOCP.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is a file system? | organises data into files and directories; tracks where data is on disk; permissions and metadata; e.g. ext4, NTFS, APFS |
| 2 | Fundamentals | Theory | What is an inode? | data structure storing a file's metadata; size, owner, permissions, timestamps; pointers to data blocks; file names live in directories, not in the inode |
| 3 | Fundamentals | Daily life | Explain a file system with a daily-life example. | a library catalogue card for each book (metadata); shelves hold the books (blocks); sections are directories; the catalogue tells you where to find everything |
| 4 | Fundamentals | Theory | Blocking vs non-blocking I/O? | blocking: the call waits until data is ready; non-blocking: returns immediately if not ready; non-blocking + event loop handles many connections; blocking is simpler |
| 5 | Intermediate | Theory | What is journaling, and why does it matter? | log changes before applying them; after a crash, replay/rollback the journal; keeps the file system consistent; avoids long checks (fsck) |
| 6 | Intermediate | Theory | What is the page cache, and why does 'write' not mean 'on disk'? | OS caches file data in RAM; writes go to memory first, flushed later; fast but a crash can lose recent writes; fsync forces it to disk (databases rely on it) |
| 7 | Intermediate | Theory | What is I/O multiplexing (select/epoll)? | one thread watches many sockets/files; OS reports which are ready; handles thousands of connections; basis of Node.js and asyncio |
| 8 | Intermediate | Scenario | Your program writes a log line with a separate file write call for each line and is slow. Why, and how do you fix it? | each write is a system call; buffer lines and write in batches; use buffered I/O; async logging |
| 9 | Intermediate | Theory | HDD vs SSD from the OS's view? | HDD: moving head, slow random access, good sequential; SSD: no seek time, fast random access; SSDs have write wear and erase blocks (TRIM); algorithms optimised for HDD (sequential) matter less on SSD |
| 10 | Advanced | Theory | What is DMA (direct memory access)? | devices transfer data to memory without the CPU copying it; CPU is interrupted when done; frees CPU for other work; used by disks and network cards |
| 11 | Advanced | Theory | Hard links vs symbolic links? | hard link: another name for the same inode; symlink: a file containing a path; hard links can't cross file systems or link directories; deleting the target breaks a symlink |
| 12 | Advanced | Scenario | Why do databases call fsync, and what's the trade-off? | guarantee committed data is on disk; survive crashes (durability); fsync is slow; group commit batches many transactions per fsync |

### OS-10 · Linux and OS knowledge for developers

_Processes and ports in practice, permissions, environment variables, signals, resource limits, containers (namespaces, cgroups), debugging tools_  
File: `os_linux_for_devs.json`

**Key points**

- Everyday OS knowledge: find processes (ps, top/htop), ports (ss/netstat, lsof), kill or signal them, check disk (df, du) and memory (free).
- Permissions: owner/group/others with read/write/execute; run services with least privilege, not as root.
- Environment variables configure processes; stdout/stderr and exit codes matter for scripts and containers.
- Containers use kernel namespaces (isolation of processes, network, files) and cgroups (CPU/memory limits).
- Resource limits: open files (ulimit), memory limits cause OOM kills.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | How do you find which process is using a port? | ss -ltnp / netstat on Linux; lsof -i :8000; netstat -ano on Windows; then kill or stop it |
| 2 | Fundamentals | Theory | Explain Linux file permissions (rwx). | read, write, execute; for owner, group, others; chmod changes them; e.g. 755, 644 |
| 3 | Fundamentals | Daily life | Explain containers with a daily-life example. | flats in one apartment building; each family has its own space (namespaces); they share the building's foundation and water (the kernel); each has limits on electricity use (cgroups) |
| 4 | Fundamentals | Theory | What are environment variables used for? | configuration passed to processes; API keys, URLs, modes; inherited by child processes; don't hard-code settings |
| 5 | Intermediate | Theory | What are namespaces and cgroups? | namespaces: isolate what a process sees (pids, network, mounts); cgroups: limit resources (CPU, memory); together they make containers; lighter than VMs |
| 6 | Intermediate | Theory | SIGTERM vs SIGKILL? | SIGTERM asks the process to stop gracefully; can be handled (cleanup); SIGKILL stops immediately, can't be caught; containers send SIGTERM first, then SIGKILL |
| 7 | Intermediate | Scenario | Your container keeps getting killed with exit code 137. What does it mean? | killed by SIGKILL; usually the OOM killer: memory limit exceeded; check memory usage and limits; fix leaks or raise the limit |
| 8 | Intermediate | Theory | What does 'too many open files' mean? | process hit its file descriptor limit; sockets also count; leaked connections or high concurrency; raise ulimit and fix leaks |
| 9 | Intermediate | Theory | Why shouldn't services run as root? | a bug or exploit gets full system control; least privilege limits damage; use a dedicated user; containers: non-root users |
| 10 | Advanced | Scenario | A server's CPU is at 100%. How do you find the cause? | top/htop to find the process; profile the process (py-spy, perf); check recent deploys and traffic; look for busy loops or heavy requests |
| 11 | Advanced | Theory | What is the difference between stdout and stderr, and why do they matter in production? | separate output streams; logs collected from both by containers; errors to stderr; structured logs to stdout |
| 12 | Advanced | Theory | What are exit codes, and how are they used? | 0 means success, non-zero means failure; scripts and CI check them; orchestrators restart failed processes; specific codes signal specific errors |
