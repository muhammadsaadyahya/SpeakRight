# Technical prep: Low Level Design

_Generated from `backend/app/learn/tech/lld/` (edit the JSON, then re-run `scripts/tech_bank_md.py`)._

Source: Drafted for SpeakRight (owner review pending): LLD approach, UML, design patterns, concurrency and classic machine-coding case studies.

12 topics, 144 questions. Each question: depth, type, and the points a good answer covers (the judge's checklist).

## Contents

- **1. Approach and patterns**: LLD-1 How to approach an LLD interview, LLD-2 UML and class relationships, LLD-3 Creational patterns, LLD-4 Structural patterns, LLD-5 Behavioural patterns, LLD-6 Concurrency in low level design
- **2. Case studies (machine coding)**: LLD-7 Design a parking lot, LLD-8 Design an elevator system, LLD-9 Design a movie ticket booking system (BookMyShow), LLD-10 Design Splitwise (expense sharing), LLD-11 Design an LRU cache and a rate limiter (class level), LLD-12 Design a game: Tic-tac-toe / Snake and ladder

---

## 1. Approach and patterns

### LLD-1 · How to approach an LLD interview

_Clarify requirements, identify entities, relationships, class diagram, APIs/methods, patterns, extensibility, code_  
File: `lld_approach.json`

**Key points**

- LLD = designing the classes, interfaces and interactions inside one component so the code is correct, extensible and testable.
- Steps: clarify requirements and scope -> list entities (nouns) and actions (verbs) -> relationships -> class diagram -> key methods and flows -> apply patterns where they help -> discuss concurrency/edge cases -> write core code.
- Interviewers check OOP/SOLID, clear responsibilities, extensibility (new vehicle type, new payment method) and working code.
- Use enums for fixed types, interfaces for variation, and keep state changes inside the owning class.
- Talk through trade-offs and keep it simple; patterns are tools, not goals.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is low level design, and how is it different from high level design? | LLD: classes, methods, interactions inside a component; HLD: services, databases, scaling; LLD focuses on code structure; both are tested in interviews |
| 2 | Fundamentals | Theory | What steps do you follow in an LLD round? | clarify requirements; identify entities and relationships; class diagram and key methods; patterns, edge cases, then code |
| 3 | Fundamentals | Daily life | Explain LLD with a daily-life example. | HLD is the city map (where buildings and roads go); LLD is the floor plan of one building (rooms, doors, wiring); both needed; LLD must make daily use easy |
| 4 | Fundamentals | Theory | What do interviewers evaluate in LLD? | OOP and SOLID usage; clean responsibilities; extensibility; working, readable code |
| 5 | Intermediate | Theory | How do you identify entities and their responsibilities? | nouns in requirements; group attributes and behaviour; assign each behaviour to the class owning the data; check single responsibility |
| 6 | Intermediate | Theory | When should you use an enum vs a class hierarchy? | enum: fixed set without different behaviour (status, size); classes/interfaces: types with different behaviour; enum with behaviour can be fine for small sets; hierarchy when new types are expected |
| 7 | Intermediate | Scenario | The interviewer adds a new requirement mid-way. How do you handle it? | clarify the impact; show how the design extends (new class implementing an interface); avoid rewriting; mention trade-offs |
| 8 | Intermediate | Theory | Why discuss concurrency in LLD? | many users act at the same time (booking, parking); shared state needs protection; locks/atomic operations/synchronised methods; interviewers expect awareness |
| 9 | Intermediate | Theory | What's a common mistake in LLD interviews? | jumping into code without requirements; forcing patterns everywhere; god classes; ignoring edge cases |
| 10 | Advanced | Scenario | How do you decide which design patterns to use? | identify the variation or problem first; apply a pattern that addresses it (strategy for algorithms, observer for notifications); explain why; avoid patterns without a need |
| 11 | Advanced | Theory | How do you keep an LLD extensible without over-engineering? | interfaces at points of likely change; composition over inheritance; no speculative features; refactor when requirements change |
| 12 | Advanced | Scenario | How would you manage time in a 60-minute machine coding round? | 10 min requirements and design; 35 min core code with the main flow working; 10 min extensions and edge cases; 5 min walk-through |

### LLD-2 · UML and class relationships

_Class diagrams, association, aggregation, composition, inheritance, dependency, multiplicity, sequence diagrams_  
File: `lld_uml.json`

**Key points**

- Class diagrams show classes (name, fields, methods), and relationships between them.
- Association: a class uses/knows another. Aggregation (hollow diamond): whole-part, parts live independently. Composition (filled diamond): part dies with the whole.
- Inheritance (hollow triangle arrow) and interface realisation (dashed arrow). Dependency: temporary use (dashed arrow).
- Multiplicity: 1, 0..1, *, 1..* on each end.
- Sequence diagrams show the order of calls between objects for one use case.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is a UML class diagram? | shows classes with fields and methods; relationships between classes; multiplicity; blueprint of the code structure |
| 2 | Fundamentals | Theory | Aggregation vs composition? | both are has-a; aggregation: part can exist without the whole (team-player); composition: part's life tied to the whole (order-order items); hollow vs filled diamond |
| 3 | Fundamentals | Daily life | Give daily-life examples of aggregation and composition. | aggregation: a university and its professors (professors exist without it); composition: a house and its rooms (rooms don't exist alone); ownership strength differs; affects deletion logic |
| 4 | Fundamentals | Theory | What is multiplicity? | how many objects participate in a relationship; 1, 0..1, *, 1..*; e.g. one Order has 1..* OrderItems; guides collections in code |
| 5 | Intermediate | Theory | What is a sequence diagram used for? | shows interactions over time for a scenario; objects and the messages between them; clarifies flows like 'book a ticket'; helps spot missing responsibilities |
| 6 | Intermediate | Theory | Association vs dependency? | association: long-lived link (field); dependency: temporary use (method parameter/local); dependency is weaker; both shown with arrows |
| 7 | Intermediate | Scenario | Draw (describe) the class relationships for an online shopping cart. | User has one Cart (composition); Cart has many CartItems (composition); CartItem references a Product (association); Order created from Cart |
| 8 | Intermediate | Theory | How do relationships translate into code? | association/aggregation: field references; composition: owner creates and manages the part; inheritance: extends; multiplicity: lists/sets |
| 9 | Intermediate | Theory | Do you need perfect UML in interviews? | no, clear simple diagrams are enough; show classes, key fields/methods, relationships; communicate structure; boxes and arrows with labels work |
| 10 | Advanced | Theory | How does composition affect object deletion and persistence? | deleting the whole deletes the parts; cascade deletes in databases; aggregation parts survive; important for data integrity |
| 11 | Advanced | Scenario | Use a sequence diagram (in words) to describe 'user books a movie seat'. | User -> BookingService: selectSeats; BookingService -> SeatLockManager: lock seats; User -> PaymentService: pay; BookingService confirms and releases/finalises seats |
| 12 | Advanced | Theory | What is a state diagram, and when is it useful in LLD? | shows states and transitions of an object; e.g. order: created -> paid -> shipped -> delivered; clarifies allowed transitions; maps to the State pattern or enums |

### LLD-3 · Creational patterns

_Singleton, factory method, abstract factory, builder, prototype: when to use and their trade-offs_  
File: `lld_creational.json`

**Key points**

- Creational patterns control how objects are created.
- Singleton: exactly one instance (config, logger); risky as hidden global state, hard to test, needs thread safety.
- Factory: centralise creation and return an interface type (NotificationFactory.create('sms')).
- Builder: construct complex objects step by step with readable optional parameters (HTTP request, pizza order).
- Abstract factory creates families of related objects; prototype clones existing objects.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is the singleton pattern? | only one instance of a class; global access point; e.g. configuration, logger; private constructor + static instance |
| 2 | Fundamentals | Theory | What is the factory pattern? | a method/class that creates objects; caller asks for a type, gets an interface; hides concrete classes; new types added in one place |
| 3 | Fundamentals | Daily life | Explain the builder pattern with a daily-life example. | ordering a custom burger step by step; choose bun, patty, toppings, sauce; optional choices are clear; final burger built at the end |
| 4 | Fundamentals | Theory | Why do we need creational patterns? | object creation can be complex; decouple callers from concrete classes; control the number of instances; readable construction |
| 5 | Intermediate | Theory | What are the problems with singletons? | hidden global state; hard to mock in tests; concurrency issues in lazy creation; prefer dependency injection with a single instance |
| 6 | Intermediate | Theory | How do you make a singleton thread-safe? | eager initialisation; synchronised lazy creation / double-checked locking with volatile; enum singleton in Java; language-level guarantees (Dart static final) |
| 7 | Intermediate | Scenario | A notification system sends email, SMS and push. How would a factory help? | NotificationFactory returns a Notifier for a channel; callers use the Notifier interface; new channel = new class + factory entry; creation logic in one place |
| 8 | Intermediate | Theory | Builder vs a constructor with many parameters? | many parameters are error-prone (telescoping constructors); builder names each step; supports optional fields and validation; Dart/Python named parameters reduce the need |
| 9 | Intermediate | Theory | Factory method vs abstract factory? | factory method: one product type; abstract factory: families of related products; e.g. UI widgets for Android vs iOS; abstract factory ensures consistency |
| 10 | Advanced | Theory | What is the prototype pattern? | create objects by cloning an existing one; useful when creation is expensive; deep vs shallow copy matters; e.g. game objects, document templates |
| 11 | Advanced | Scenario | Where have you seen creational patterns in frameworks? | Flutter ThemeData.copyWith (prototype-like); Dio/HTTP client builders; factory constructors in Dart; dependency injection containers |
| 12 | Advanced | Theory | How does dependency injection replace many singletons? | create one instance at app start; inject it where needed; tests inject fakes; lifetime managed by the container/provider |

### LLD-4 · Structural patterns

_Adapter, decorator, facade, proxy, composite: wrapping and combining objects_  
File: `lld_structural.json`

**Key points**

- Structural patterns compose classes and objects into larger structures.
- Adapter: converts one interface to another (wrap a third-party SDK to match your interface).
- Decorator: adds behaviour by wrapping an object with the same interface (logging, caching, retries).
- Facade: a simple interface over a complex subsystem. Proxy: a stand-in controlling access (lazy loading, caching, access checks).
- Composite: treat individual objects and groups the same way (files and folders, UI trees).

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is the adapter pattern? | converts an interface into one the client expects; wraps an incompatible class; no change to either side; e.g. adapting different payment SDKs |
| 2 | Fundamentals | Daily life | Explain adapter and facade with daily-life examples. | adapter: a travel plug adapter for a foreign socket; facade: a hotel reception desk handling rooms, food and taxis for you; adapter converts, facade simplifies; both hide complexity |
| 3 | Fundamentals | Theory | What is the decorator pattern? | wrap an object to add behaviour; same interface as the wrapped object; stack several decorators; alternative to subclassing |
| 4 | Fundamentals | Theory | What is the facade pattern? | one simple interface to a complex subsystem; clients don't deal with many classes; reduces coupling; e.g. VideoConverter facade over codecs |
| 5 | Intermediate | Theory | What is the proxy pattern, and what kinds exist? | object standing in for another; virtual proxy: lazy loading; protection proxy: access control; caching/remote proxies |
| 6 | Intermediate | Scenario | You want logging, caching and retries around an LLM provider without changing it. Which pattern? | decorator; LoggingProvider, CachingProvider, RetryProvider wrap the real one; all implement LlmProvider; compose in any order |
| 7 | Intermediate | Theory | What is the composite pattern? | tree of objects where leaves and groups share an interface; client treats them uniformly; files and folders: size(); UI widget trees |
| 8 | Intermediate | Theory | Decorator vs inheritance for adding features? | inheritance fixed at compile time, class explosion for combinations; decorators combine at runtime; single responsibility per decorator; more objects |
| 9 | Intermediate | Scenario | Two payment gateways have different APIs. How do you integrate them cleanly? | define your PaymentGateway interface; adapter per gateway; rest of the app uses the interface; swap or add gateways easily |
| 10 | Advanced | Theory | Decorator vs proxy: what's the difference? | both wrap with the same interface; decorator adds behaviour; proxy controls access/lifecycle; intent differs more than structure |
| 11 | Advanced | Theory | Where does the composite pattern appear in Flutter or the DOM? | widget tree: single widgets and multi-child widgets; DOM nodes with children; operations recurse over the tree; uniform treatment |
| 12 | Advanced | Scenario | An app calls a slow image API. Which structural pattern helps, and how? | caching proxy; same interface as the real client; returns cached images or fetches; transparent to callers |

### LLD-5 · Behavioural patterns

_Strategy, observer, state, command, chain of responsibility, template method_  
File: `lld_behavioural.json`

**Key points**

- Behavioural patterns organise how objects communicate and share responsibilities.
- Strategy: swap algorithms behind an interface (pricing, fare calculation, sorting).
- Observer: subscribers get notified when a subject changes (events, UI updates, pub/sub).
- State: an object changes behaviour with its internal state (order lifecycle, vending machine, elevator).
- Command: an action as an object (undo/redo, queues). Chain of responsibility: pass a request along handlers (middleware). Template method: fixed skeleton with overridable steps.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is the strategy pattern? | family of interchangeable algorithms; each behind a common interface; chosen at runtime; removes if/else on algorithm type |
| 2 | Fundamentals | Theory | What is the observer pattern? | subject keeps a list of observers; notifies them on change; loose coupling; events, listeners, streams |
| 3 | Fundamentals | Daily life | Explain the observer pattern with a daily-life example. | subscribing to a YouTube channel; you get notified when a new video is posted; the channel doesn't know details of each subscriber; unsubscribe any time |
| 4 | Fundamentals | Theory | What is the state pattern? | behaviour depends on the current state; each state is a class; transitions change the state object; replaces big state switches |
| 5 | Intermediate | Scenario | A ride app charges differently for normal, surge and night hours. Which pattern? | strategy: FareStrategy interface; NormalFare, SurgeFare, NightFare; selected at runtime; new pricing without changing the ride code |
| 6 | Intermediate | Theory | What is the command pattern, and how does it enable undo? | requests as objects with execute(); store executed commands in a stack; undo() reverses the last command; also queues and macros |
| 7 | Intermediate | Theory | What is chain of responsibility? | request passed along a chain of handlers; each handles or passes on; e.g. middleware, support escalation levels; decouples sender from handlers |
| 8 | Intermediate | Scenario | Design a vending machine's behaviour with the state pattern. | states: Idle, HasMoney, Dispensing, OutOfStock; each handles insertCoin, select, dispense; invalid actions handled per state; transitions explicit |
| 9 | Intermediate | Theory | What is the template method pattern? | base class defines the steps of an algorithm; subclasses override some steps; skeleton stays fixed; e.g. data import: read, parse, validate, save |
| 10 | Advanced | Theory | Strategy vs state: what's the difference? | strategy: client chooses the algorithm; state: object changes its own state during transitions; states know about each other; similar structure, different intent |
| 11 | Advanced | Theory | What problems can the observer pattern cause? | memory leaks if observers aren't removed; unexpected update order; cascading updates; debugging indirect flows |
| 12 | Advanced | Scenario | Where do you see these patterns in Flutter/Riverpod? | observer: ref.watch / listeners / streams; strategy: TtsProvider implementations; command: undo stacks in editors; state: controllers with phase enums |

### LLD-6 · Concurrency in low level design

_Thread safety, shared state, locks, synchronized methods, atomic variables, producer-consumer, deadlocks in class design_  
File: `lld_concurrency.json`

**Key points**

- When several threads/requests use the same object, shared mutable state can be corrupted (race conditions).
- Make classes thread-safe with locks (synchronized, mutex), atomic variables, concurrent collections, or immutability.
- Keep critical sections small; lock in a consistent order to avoid deadlocks.
- Producer-consumer with a blocking queue decouples producers and workers.
- In LLD interviews, point out shared resources (seats, parking spots, inventory) and how you protect them.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What does thread-safe mean? | correct when used by many threads at once; no corrupted shared state; via locks, atomics or immutability; no race conditions |
| 2 | Fundamentals | Daily life | Explain a lock with a daily-life example. | a single-person washroom with a lock; only one person inside at a time; others wait; forgetting to unlock blocks everyone |
| 3 | Fundamentals | Theory | What is a race condition in class design? | two threads read-modify-write the same field; updates are lost; e.g. two bookings of one seat; fix with synchronisation |
| 4 | Fundamentals | Theory | Why are immutable objects thread-safe? | state never changes after creation; no writes to conflict; share freely; create new objects for changes |
| 5 | Intermediate | Scenario | Two users try to book the same parking spot. How do you design the class to prevent double allocation? | synchronise the allocate method or lock per spot; check-and-set atomically; or use a concurrent map with putIfAbsent; in distributed systems, database constraints |
| 6 | Intermediate | Theory | What are atomic variables? | variables updated atomically without locks (compare-and-set); AtomicInteger, atomic counters; fast for simple updates; not enough for multi-field invariants |
| 7 | Intermediate | Theory | What is the producer-consumer pattern? | producers add tasks to a queue; consumers take and process; blocking queue handles waiting; decouples speeds |
| 8 | Intermediate | Theory | How do you avoid deadlocks in your design? | acquire locks in a consistent order; hold locks briefly; use timeouts / tryLock; avoid nested locks |
| 9 | Intermediate | Theory | Coarse-grained vs fine-grained locking? | coarse: one big lock, simple but less concurrency; fine: many small locks (per spot/seat), more concurrency; fine is complex and deadlock-prone; choose by contention |
| 10 | Advanced | Theory | What is a read-write lock? | many readers at once; writers get exclusive access; good for read-heavy shared data; writer starvation risk |
| 11 | Advanced | Scenario | Design a thread-safe in-memory rate limiter class. | per-user token bucket; lock per user or atomic operations; concurrent map of buckets; refill based on elapsed time |
| 12 | Advanced | Theory | Why might async code (Dart/JS) still have race conditions without threads? | single thread, but awaits interleave tasks; state can change between awaits; e.g. two taps start two requests; guard with flags/queues |

---

## 2. Case studies (machine coding)

### LLD-7 · Design a parking lot

_Floors, spots by size, vehicle types, ticketing, fees, allocation strategy, concurrency_  
File: `lld_parking_lot.json`

**Key points**

- Requirements: multiple floors, spot types (bike, car, truck), park/unpark, tickets, fees by duration, show availability.
- Classes: ParkingLot, Floor, ParkingSpot (type, isFree), Vehicle (type), Ticket (spot, entry time), FeeCalculator, EntryGate/ExitGate.
- Strategy for spot allocation (nearest, per floor) and for pricing (hourly, flat, weekend).
- Concurrency: allocating a spot must be atomic.
- Extensibility: new vehicle types, EV charging spots, payment methods.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What are the requirements of a parking lot system? | park and unpark vehicles; spots of different sizes; tickets and fees; availability per floor |
| 2 | Fundamentals | Theory | Which classes would you create? | ParkingLot, Floor, ParkingSpot; Vehicle with a type; Ticket, Payment; FeeCalculator, gates |
| 3 | Fundamentals | Daily life | Walk through what happens when you enter a mall parking with your car. | get a ticket at the entry gate with time; find a free spot of the right size; pay at exit based on duration; the barrier opens |
| 4 | Fundamentals | Theory | How do you represent vehicle and spot types? | enums for types; spot size compatibility rules; or small class hierarchy if behaviour differs; a car may use a large spot if needed |
| 5 | Intermediate | Theory | How would you choose which spot to assign? | strategy pattern for allocation; nearest to entrance, lowest floor; keep free spots in per-type collections; O(1) or O(log n) lookup |
| 6 | Intermediate | Scenario | How do you calculate fees flexibly (hourly, weekend, first hour free)? | FeeStrategy interface; implementations per rule; ticket stores entry time; strategy chosen by configuration |
| 7 | Intermediate | Theory | How do you make spot allocation safe with multiple entry gates? | synchronise allocation; atomic take from a free-spot set; lock per floor/type; ticket created only after allocation succeeds |
| 8 | Intermediate | Theory | How do you show available spots on a display board? | observer: board subscribes to spot changes; counts per floor and type; updated on park/unpark; no polling |
| 9 | Intermediate | Scenario | Add EV charging spots. What changes? | new spot type with charging; extra fee strategy component; allocation rule for EVs; existing code mostly untouched |
| 10 | Advanced | Theory | What happens if a ticket is lost? | lookup by vehicle number; maximum daily fee policy; Ticket linked to vehicle; edge case handling in the exit flow |
| 11 | Advanced | Scenario | Write the core park(vehicle) method in words. | find a compatible free spot via the strategy; mark it occupied atomically; create a ticket with the time; return the ticket or 'full' |
| 12 | Advanced | Scenario | How would this design change for a city-wide parking app with many lots? | each lot as a service/aggregate; database for spots and tickets; reservations ahead of time; concurrency handled by the database |

### LLD-8 · Design an elevator system

_Elevators, requests, directions, scheduling algorithms, states, controller, extensibility_  
File: `lld_elevator.json`

**Key points**

- Requirements: N elevators, M floors, hall calls (up/down buttons) and car calls (floor buttons), doors, capacity, emergency.
- Classes: ElevatorController (dispatcher), Elevator (current floor, direction, state, request queue), Request, Door, Button/Panel.
- States: idle, moving up, moving down, doors open, maintenance (State pattern).
- Scheduling: assign a hall call to the best elevator (nearest moving in the same direction); serve requests in the current direction first (SCAN/LOOK).
- Strategy pattern for dispatching; observer for displays.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What are the requirements of an elevator system? | multiple elevators and floors; hall calls and in-car requests; doors and capacity; efficient scheduling |
| 2 | Fundamentals | Theory | Which classes would you design? | ElevatorController; Elevator; Request; Door, Panel/Button, Display |
| 3 | Fundamentals | Daily life | Describe how a real elevator decides where to go next. | keeps moving in its current direction while there are requests ahead; stops at requested floors on the way; then reverses; picks up people going the same way |
| 4 | Fundamentals | Theory | What states can an elevator be in? | idle; moving up / moving down; doors open; maintenance/emergency |
| 5 | Intermediate | Theory | Explain the SCAN/LOOK scheduling idea for one elevator. | serve all requests in the current direction; reverse at the last request (LOOK); like a disk head; avoids zigzagging |
| 6 | Intermediate | Scenario | How does the controller choose an elevator for a hall call? | strategy: nearest suitable elevator; prefer one moving toward the floor in the same direction; else nearest idle; consider load |
| 7 | Intermediate | Theory | How would you store pending requests in an elevator? | two sorted sets/heaps: up stops and down stops; min-heap for up, max-heap for down; current direction decides which to use; duplicates ignored |
| 8 | Intermediate | Theory | Why use the state pattern here? | behaviour differs by state (buttons ignored while in maintenance); transitions explicit; avoids big switch statements; easy to add states |
| 9 | Intermediate | Scenario | Add a VIP/fire-emergency mode. What changes? | new state (Emergency) for all elevators; go to the ground floor, doors open; controller broadcasts the mode; normal requests paused |
| 10 | Advanced | Theory | How do you handle concurrency between button presses and the elevator loop? | requests added to thread-safe queues; elevator thread processes them; controller dispatching synchronised; events for state changes |
| 11 | Advanced | Scenario | How would you optimise scheduling for a 50-floor office at 9 am? | peak traffic from the lobby upward; zone elevators (low/high floors); destination dispatch: users enter floor in the lobby; group passengers by destination |
| 12 | Advanced | Theory | How would you test the elevator design? | unit test the scheduling strategy; simulate requests and check order of stops; state transition tests; deterministic time/clock |

### LLD-9 · Design a movie ticket booking system (BookMyShow)

_Movies, theatres, shows, seat maps, seat locking, booking flow, payment, concurrency_  
File: `lld_movie_booking.json`

**Key points**

- Requirements: browse movies by city, choose theatre and show, select seats, temporary hold, pay, get ticket, cancel.
- Classes: City, Theatre, Screen, Seat (type), Movie, Show (movie + screen + time), ShowSeat (status per show), Booking, Payment, User.
- Seat locking: SeatLockService holds seats for N minutes; release on timeout or failed payment.
- Concurrency: lock check-and-set must be atomic; in production the database enforces it.
- Patterns: strategy for pricing (seat type, weekend), observer/notifications, state for booking status.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What are the requirements of a movie booking system? | search movies and shows by city; choose seats on a seat map; hold seats while paying; confirm, cancel, refund |
| 2 | Fundamentals | Theory | Which core classes would you create? | Movie, Theatre, Screen, Seat; Show and ShowSeat; Booking, Payment, User; SeatLockService |
| 3 | Fundamentals | Daily life | Walk through what happens when you book a movie ticket on an app. | choose city, movie, show; pick seats; timer starts; pay; get a ticket/QR code; seats become booked |
| 4 | Fundamentals | Theory | Why do we need ShowSeat separate from Seat? | Seat is physical and permanent; availability differs per show; ShowSeat holds status per show; price can also differ per show |
| 5 | Intermediate | Theory | How does seat locking work? | selected seats marked HELD with user and expiry; others can't select them; released on timeout or failure; booked after payment |
| 6 | Intermediate | Scenario | Two users select the same seat at the same moment. How does your design prevent double booking? | atomic lock in SeatLockService (synchronised / concurrent map); second user gets 'already held'; database unique/conditional update in production; lock all chosen seats together or none |
| 7 | Intermediate | Theory | What states does a Booking go through? | created/pending; confirmed after payment; cancelled / expired; refunded |
| 8 | Intermediate | Scenario | How would you implement different prices for recliner seats and weekend shows? | PricingStrategy interface; seat type and show time as inputs; compose rules; configurable per theatre |
| 9 | Intermediate | Theory | How do you release seats when the hold expires? | expiry time stored with the lock; check on access (lazy); scheduled cleanup; notify the user |
| 10 | Advanced | Scenario | Payment succeeded but the hold had expired and the seat is gone. What happens? | detect at confirmation; auto refund; offer alternative seats; log for reconciliation |
| 11 | Advanced | Theory | Which design patterns fit this system and where? | strategy: pricing, payment methods; observer: notifications; state: booking lifecycle; factory: payment processors |
| 12 | Advanced | Scenario | How would the design change for a huge release (millions of users at once)? | virtual waiting queue; seat holds in Redis with TTL; database constraints for final booking; cache read-heavy movie/show data |

### LLD-10 · Design Splitwise (expense sharing)

_Users, groups, expenses, split types (equal, exact, percent), balances, simplify debts_  
File: `lld_splitwise.json`

**Key points**

- Requirements: users and groups, add expenses paid by one person, split equally/by exact amounts/by percentage, show who owes whom, settle up.
- Classes: User, Group, Expense (payer, amount, splits), Split (abstract) -> EqualSplit, ExactSplit, PercentSplit, BalanceSheet.
- Strategy/factory for split types with validation (exact splits sum to the total, percentages to 100).
- Balances as a map user -> user -> amount; or net balance per user.
- Simplify debts: net each person's balance, then match biggest debtors with biggest creditors (greedy with heaps).

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What are the requirements of Splitwise? | add expenses in groups; different split types; show balances; settle up |
| 2 | Fundamentals | Theory | Which classes would you design? | User, Group; Expense with payer and amount; Split types; BalanceSheet / ledger |
| 3 | Fundamentals | Daily life | Describe how friends split a dinner bill in daily life and how the app models it. | one person pays the full bill; others owe their share; app records payer, amount, shares; balances show who owes whom |
| 4 | Fundamentals | Theory | What split types should be supported? | equal; exact amounts; percentages; shares/ratios |
| 5 | Intermediate | Theory | How do you validate splits? | exact amounts must sum to the total; percentages must sum to 100; rounding: assign leftover paise/cents to someone; reject invalid expenses |
| 6 | Intermediate | Theory | How would you model different split types in code? | Split base class/interface; EqualSplit, ExactSplit, PercentSplit; factory creates by type; each validates and computes shares |
| 7 | Intermediate | Theory | How do you store and update balances? | map of user -> net balance (or pairwise map); on each expense, payer gets credit, others debit; settlement reverses debt; keep expense history for audit |
| 8 | Intermediate | Scenario | How do you handle rounding when Rs 100 is split equally among 3 people? | 33.33 each leaves 0.01; assign the remainder to one person (payer); use integer paise/cents; never use floats for money |
| 9 | Intermediate | Theory | Why should money be stored as integers (paise/cents) rather than floats? | floats can't represent many decimals exactly; rounding errors accumulate; integers are exact; or decimal types |
| 10 | Advanced | Theory | How does 'simplify debts' work? | compute each person's net balance; greedily match the largest debtor with the largest creditor; settle the minimum of the two, repeat; heaps make it efficient |
| 11 | Advanced | Scenario | Add multi-currency expenses. What changes? | expense stores currency; convert at a recorded exchange rate; balances per currency or converted to a base; show original amounts |
| 12 | Advanced | Scenario | Two people edit the same expense at the same time. How do you handle it? | version number on the expense (optimistic locking); second save fails and reloads; balances recalculated from expenses; audit log |

### LLD-11 · Design an LRU cache and a rate limiter (class level)

_Data structure + class design: LRU with hash map + doubly linked list, generic interfaces, eviction policies, token bucket class_  
File: `lld_lru_cache.json`

**Key points**

- LRU cache: get and put in O(1) using a hash map (key -> node) and a doubly linked list (most recent at the head).
- On get: move the node to the head. On put: insert at head; if over capacity, remove the tail.
- Design for extensibility: Cache<K,V> interface, EvictionPolicy strategy (LRU, LFU, FIFO), storage separate from policy.
- Thread safety: lock around operations or use concurrent structures.
- Rate limiter class: RateLimiter interface; TokenBucket keeps tokens and last refill time per key.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What does an LRU cache do? | fixed capacity; evicts the least recently used item when full; get and put; keeps hot items |
| 2 | Fundamentals | Theory | Which data structures give O(1) get and put for LRU? | hash map: key to node; doubly linked list ordered by recency; move to head on access; remove tail on eviction |
| 3 | Fundamentals | Daily life | Explain LRU eviction with a daily-life example. | a small bookshelf next to your bed; when full, you remove the book you haven't touched longest; recently read books stay; limited space forces choices |
| 4 | Fundamentals | Theory | Why a doubly linked list instead of a singly linked list? | remove a node from the middle in O(1); needs the previous pointer; moving to head is O(1); tail removal O(1) |
| 5 | Intermediate | Theory | How would you make the eviction policy pluggable? | EvictionPolicy interface: keyAccessed, keyAdded, evictKey; LRU, LFU, FIFO implementations; Cache uses the policy; strategy pattern |
| 6 | Intermediate | Theory | How do you make the cache thread-safe? | lock around get/put; or segmented locks; read-write lock (but get modifies order); concurrent structures |
| 7 | Intermediate | Theory | How does an LFU cache differ in design? | track frequency per key; evict the least frequently used (ties by LRU); frequency -> linked list buckets; O(1) with careful structures |
| 8 | Intermediate | Scenario | Add a TTL (expiry) to cache entries. What changes? | store expiry time per entry; check on get (lazy); background cleanup; clock abstraction for tests |
| 9 | Intermediate | Scenario | Design a RateLimiter class for an API (per user). | RateLimiter interface: allow(userId); TokenBucket per user: capacity, refill rate, tokens, last refill; refill based on elapsed time; map of user -> bucket, thread-safe |
| 10 | Advanced | Theory | How would you test the LRU cache? | capacity eviction order; get updates recency; update existing key; concurrency and edge cases (capacity 1) |
| 11 | Advanced | Theory | Fixed window vs sliding window vs token bucket at class level? | fixed window: counter per time window, simple; sliding log/window: smoother, more memory; token bucket: allows bursts; strategy to choose |
| 12 | Advanced | Scenario | Where are LRU caches used in real systems? | CPU caches and OS page replacement (approximations); database buffer pools; image caches in apps; Redis allkeys-lru eviction |

### LLD-12 · Design a game: Tic-tac-toe / Snake and ladder

_Board, players, moves, turn management, win detection, extensibility to N x N or new rules_  
File: `lld_games.json`

**Key points**

- Classes: Game, Board, Cell/Piece, Player, Move, and a GameStatus enum.
- Game loop: current player makes a move -> validate -> apply -> check win/draw -> next player (a queue/deque of players).
- Tic-tac-toe win detection in O(1) per move using row/column/diagonal counters; Snake and ladder uses a map of jumps and a Dice.
- Extensibility: N x N boards, more players, different win rules (strategy), bots (Player interface with HumanPlayer/BotPlayer).
- Undo with the command pattern; keep rendering separate from game logic.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | Which classes would you design for tic-tac-toe? | Game, Board; Player, Piece (X/O); Move; GameStatus |
| 2 | Fundamentals | Theory | How do you manage turns between players? | queue/deque of players; take the front, play, push to the back; or index modulo the number of players; supports more players |
| 3 | Fundamentals | Daily life | Describe a board game you played as a child and its objects in code. | e.g. Snake and ladder: board of 100 cells; snakes and ladders as jumps; dice and players with positions; first to reach 100 wins |
| 4 | Fundamentals | Theory | How do you validate a move? | inside the board; cell empty (tic-tac-toe); correct player's turn; game not finished |
| 5 | Intermediate | Theory | How do you check for a win in tic-tac-toe in O(1) per move? | counters for each row, column and the two diagonals per player; increment on move; win when a counter reaches N; no full board scan |
| 6 | Intermediate | Theory | How would you model snakes and ladders? | map from start cell to end cell; after moving, apply the jump; Dice class (random, testable); win at the last cell |
| 7 | Intermediate | Scenario | Make the game support an N x N board and k players. | board size as a parameter; win condition uses N; player list instead of two fixed players; pieces per player |
| 8 | Intermediate | Theory | How would you add a computer player? | Player interface with nextMove(board); HumanPlayer reads input; BotPlayer uses a strategy (random, minimax); game code unchanged |
| 9 | Intermediate | Theory | How do you implement undo? | command pattern: Move with execute/undo; stack of executed moves; undo pops and reverts; redo stack |
| 10 | Advanced | Theory | How do you keep game logic testable? | no I/O inside the game classes; inject Dice/random source; deterministic tests; UI separate |
| 11 | Advanced | Scenario | Turn the game into an online multiplayer game. What changes? | game state on a server; moves sent over WebSockets; server validates moves (never trust clients); handle disconnects and timeouts |
| 12 | Advanced | Theory | Which design patterns appear in game design? | strategy: bot behaviour, win rules; command: moves and undo; observer: UI updates on state change; state: game phases |
