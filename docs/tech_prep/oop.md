# Technical prep: OOP

_Generated from `backend/app/learn/tech/oop/` (edit the JSON, then re-run `scripts/tech_bank_md.py`)._

Source: Drafted for SpeakRight (owner review pending): object-oriented programming concepts and design principles (Java/Python/Dart examples).

10 topics, 120 questions. Each question: depth, type, and the points a good answer covers (the judge's checklist).

## Contents

- **1. Core OOP**: OOP-1 Classes and objects, OOP-2 Encapsulation, OOP-3 Inheritance, OOP-4 Polymorphism, OOP-5 Abstraction, interfaces and abstract classes
- **2. Design principles**: OOP-6 Composition vs inheritance, OOP-7 SOLID principles, OOP-8 Coupling, cohesion and clean design principles, OOP-9 Object lifecycle, memory and errors, OOP-10 OOP in interviews and real projects

---

## 1. Core OOP

### OOP-1 · Classes and objects

_Class vs object, fields and methods, constructors, instance vs static members, why OOP_  
File: `oop_classes_objects.json`

**Key points**

- A class is a blueprint (fields + methods); an object is an instance with its own state.
- Constructors initialise objects; overloading/named constructors give alternatives.
- Instance members belong to each object; static members belong to the class (shared).
- OOP organises code around data and the behaviour that works on it; the four pillars are encapsulation, abstraction, inheritance and polymorphism.
- Alternatives: procedural and functional programming; most modern languages mix styles.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is the difference between a class and an object? | class: blueprint/template; object: concrete instance with its own data; many objects from one class; objects live in memory at runtime |
| 2 | Fundamentals | Theory | What are the four pillars of OOP? | encapsulation; abstraction; inheritance; polymorphism |
| 3 | Fundamentals | Daily life | Explain classes and objects with a daily-life example. | a car model's design (class) vs actual cars on the road (objects); each car has its own colour and mileage (state); all can start, brake, accelerate (methods); built from the same blueprint |
| 4 | Fundamentals | Theory | What is a constructor? | special method that runs when an object is created; initialises fields; can be overloaded or named; ensures objects start in a valid state |
| 5 | Intermediate | Theory | Static vs instance members? | instance: per object; static: shared by the class; static methods can't use instance fields; use static for utilities and constants |
| 6 | Intermediate | Theory | Why use OOP instead of procedural code? | groups data with behaviour; models real-world entities; reuse via composition/inheritance; easier to maintain large codebases |
| 7 | Intermediate | Theory | What does 'this' (or 'self') refer to? | the current object; access its fields and methods; distinguish fields from parameters; pass the object to others |
| 8 | Intermediate | Scenario | Model a 'BankAccount' class. What fields and methods would it have? | fields: account number, owner, balance (private); methods: deposit, withdraw, getBalance; validation (no negative deposits, no overdraft); constructor sets initial state |
| 9 | Intermediate | Theory | What is method overloading? | same method name with different parameters; resolved at compile time; e.g. add(int, int) and add(double, double); Python/Dart use default/optional parameters instead |
| 10 | Advanced | Theory | When is OOP a poor fit, and what alternatives exist? | simple scripts and data pipelines; heavy data transformations: functional style; deep class hierarchies become rigid; mix paradigms as needed |
| 11 | Advanced | Theory | What is an immutable object, and why is it useful? | state can't change after creation; thread-safe by default; easier to reason about; e.g. String, Dart const objects, records |
| 12 | Advanced | Theory | What are equality vs identity for objects? | identity: same object in memory; equality: same value by definition; override equals/hashCode (Java) or == (Dart); must be consistent for hash maps |

### OOP-2 · Encapsulation

_Hiding internal state, access modifiers, getters/setters, invariants, information hiding_  
File: `oop_encapsulation.json`

**Key points**

- Encapsulation bundles data with the methods that operate on it and hides internal details.
- Access modifiers (private, protected, public; _ in Dart/Python by convention) control who can touch what.
- Objects protect their invariants: changes go through methods that validate (withdraw can't go below zero).
- Getters/setters are not automatically encapsulation; expose behaviour, not raw fields.
- Benefit: you can change the inside without breaking code that uses the class.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is encapsulation? | bundling data and methods together; hiding internal state; access only through methods; protects data integrity |
| 2 | Fundamentals | Daily life | Explain encapsulation with a daily-life example. | an ATM: you can't open the cash box; you use buttons (methods) to withdraw; the machine checks your balance and PIN; internal parts can change without changing how you use it |
| 3 | Fundamentals | Theory | What are access modifiers? | private: only inside the class; protected: class and subclasses; public: everyone; package/library-level in some languages |
| 4 | Fundamentals | Theory | Why make fields private? | prevent invalid changes from outside; enforce rules through methods; change implementation freely; fewer bugs |
| 5 | Intermediate | Theory | Are getters and setters always good encapsulation? | setters for every field expose internals; better to expose meaningful behaviour (deposit, not setBalance); getters can leak mutable objects; design methods around use cases |
| 6 | Intermediate | Theory | What is a class invariant? | a rule that must always hold (balance >= 0); constructor establishes it; methods preserve it; encapsulation enforces it |
| 7 | Intermediate | Scenario | A list field is returned from a getter and callers modify it. What's the problem, and how do you fix it? | internal state changed from outside; breaks invariants; return an unmodifiable view or copy; or expose specific methods |
| 8 | Intermediate | Theory | How do Python and Dart handle privacy? | Python: _name convention, __name mangling, no true private; Dart: _name is private to the library; enforcement by convention vs compiler; document intended use |
| 9 | Intermediate | Theory | What is information hiding? | hide design decisions likely to change; expose a stable interface; callers don't depend on internals; reduces ripple effects of changes |
| 10 | Advanced | Scenario | How does encapsulation help when you later change how data is stored (e.g. from a list to a database)? | callers use methods, not the storage; only the class changes; interface stays the same; fewer breaking changes |
| 11 | Advanced | Theory | What is the 'tell, don't ask' principle? | tell objects what to do instead of asking for data and deciding outside; logic stays with the data; less coupling; e.g. account.withdraw(x) instead of checking balance outside |
| 12 | Advanced | Theory | What is the Law of Demeter? | talk only to your immediate friends; avoid a.getB().getC().doX(); reduces coupling to internal structure; add a method on a instead |

### OOP-3 · Inheritance

_is-a relationships, method overriding, super, single vs multiple inheritance, problems with deep hierarchies_  
File: `oop_inheritance.json`

**Key points**

- Inheritance lets a subclass reuse and extend a parent class (an is-a relationship: Dog is an Animal).
- Subclasses can override methods; super calls the parent's version.
- Some languages allow only single class inheritance (Java, Dart) plus interfaces/mixins; Python and C++ allow multiple inheritance (diamond problem, MRO).
- Deep hierarchies become fragile (fragile base class problem); prefer composition when the relationship is has-a or behaviour varies.
- Inheritance must respect Liskov substitution: a subclass must work wherever the parent is expected.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is inheritance? | a class derives from another; reuses fields and methods; can add or override behaviour; is-a relationship |
| 2 | Fundamentals | Daily life | Give a daily-life example of inheritance. | all vehicles have wheels and can move; a car and a bike are vehicles with extra features; they inherit common traits; each adds its own |
| 3 | Fundamentals | Theory | What is method overriding? | subclass provides its own version of a parent method; same signature; called at runtime based on the object type; super calls the parent version |
| 4 | Fundamentals | Theory | What is the super keyword for? | call the parent's constructor; call the parent's method; reuse parent behaviour; extend rather than replace |
| 5 | Intermediate | Theory | Why do Java and Dart avoid multiple class inheritance? | diamond problem: two parents with the same method; ambiguity about which one to use; use interfaces/mixins instead; simpler language rules |
| 6 | Intermediate | Theory | What is the diamond problem, and how does Python handle it? | class inherits from two classes sharing a base; which method wins?; Python uses method resolution order (C3 linearisation); super() follows the MRO |
| 7 | Intermediate | Scenario | Is 'Square extends Rectangle' a good design? Why or why not? | setting width on a square must change height; breaks expectations of Rectangle code; violates Liskov substitution; better: separate classes or a common Shape interface |
| 8 | Intermediate | Theory | What are mixins (Dart) / traits? | reusable bundles of methods added to classes; without being a parent class; avoid deep hierarchies; e.g. Dart 'with' keyword |
| 9 | Intermediate | Theory | What is the fragile base class problem? | changes in a parent break subclasses unexpectedly; subclasses depend on internal behaviour; deep hierarchies amplify it; prefer composition, final classes |
| 10 | Advanced | Scenario | You see a 6-level class hierarchy in a codebase. What problems do you expect, and how would you refactor? | hard to understand and change; subclasses inherit things they don't need; extract behaviours into composed objects/interfaces; flatten the hierarchy step by step |
| 11 | Advanced | Theory | When is inheritance the right choice? | true is-a relationship; shared behaviour that rarely changes; framework extension points (e.g. StatelessWidget); subclass fully honours the parent's contract |
| 12 | Advanced | Theory | What is the difference between interface inheritance and implementation inheritance? | interface: inherit a contract only; implementation: inherit code too; interface inheritance is more flexible; implementation inheritance couples more |

### OOP-4 · Polymorphism

_Compile-time vs runtime polymorphism, overloading vs overriding, dynamic dispatch, duck typing, generics_  
File: `oop_polymorphism.json`

**Key points**

- Polymorphism: one interface, many forms; code works with a general type while each object behaves in its own way.
- Compile-time (static): method overloading, generics. Runtime (dynamic): overriding with dynamic dispatch.
- Lets you add new types without changing the code that uses them (open/closed).
- Dynamic languages use duck typing: if it has the method, it works.
- Replaces long if/else or switch on type with method calls.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is polymorphism? | one interface, many implementations; code uses a general type; each object responds in its own way; e.g. shape.area() for circles and squares |
| 2 | Fundamentals | Daily life | Explain polymorphism with a daily-life example. | a 'play' button works for music, video and podcasts; you press the same button; each media type plays in its own way; you don't need to know the type |
| 3 | Fundamentals | Theory | Compile-time vs runtime polymorphism? | compile-time: overloading, generics, decided by the compiler; runtime: overriding, decided by the actual object type; runtime uses dynamic dispatch; both reduce duplicated code |
| 4 | Fundamentals | Theory | Overloading vs overriding? | overloading: same name, different parameters, same class; overriding: subclass redefines a parent method; overloading: compile time; overriding: runtime |
| 5 | Intermediate | Scenario | A payment module has a big switch on paymentType (card, wallet, bank). How would polymorphism improve it? | PaymentMethod interface with pay(); Card, Wallet, Bank classes implement it; caller just calls pay(); new methods added without editing the switch |
| 6 | Intermediate | Theory | What is dynamic dispatch? | method to run is chosen at runtime by the object's type; via virtual method tables in many languages; enables overriding; small runtime cost |
| 7 | Intermediate | Theory | What is duck typing? | type checked by behaviour, not declared type; if it walks like a duck...; Python, JavaScript; flexible, errors found at runtime |
| 8 | Intermediate | Theory | How do generics relate to polymorphism? | write code once for many types; List<T>, Repository<T>; type-safe at compile time; parametric polymorphism |
| 9 | Intermediate | Scenario | Flutter: how is polymorphism used in the widget system? | every widget is a Widget; build() returns any widget subtype; framework treats them uniformly; new widgets plug in without changing Flutter |
| 10 | Advanced | Theory | How does polymorphism support the open/closed principle? | add new subclasses for new behaviour; existing code doesn't change; depends on abstractions; reduces regression risk |
| 11 | Advanced | Theory | What are the downsides of overusing polymorphism? | too many tiny classes; harder to follow the flow; indirection costs; use simple conditionals when variation is small and stable |
| 12 | Advanced | Theory | What is covariance/contravariance (briefly)? | rules for when a generic of a subtype can be used as a generic of a supertype; return types can be more specific (covariant); parameter types can be more general (contravariant); matters for type-safe collections |

### OOP-5 · Abstraction, interfaces and abstract classes

_Hiding complexity, interfaces vs abstract classes, programming to an interface, contracts_  
File: `oop_abstraction.json`

**Key points**

- Abstraction shows what an object does and hides how it does it.
- An interface is a pure contract (method signatures). An abstract class can hold shared code and state but can't be instantiated.
- A class can implement many interfaces but extend one abstract class (in Java/Dart).
- Programming to an interface lets you swap implementations (e.g. a fake provider in tests, Groq vs Gemini).
- Good abstractions are small and stable; leaky abstractions force callers to know internals.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is abstraction in OOP? | show essential features, hide details; users know what, not how; simplifies complex systems; via interfaces and abstract classes |
| 2 | Fundamentals | Daily life | Explain abstraction with a daily-life example. | driving a car with a steering wheel and pedals; you don't need to know how the engine works; the interface stays the same for petrol or electric; details are hidden |
| 3 | Fundamentals | Theory | What is an interface? | a contract of methods a class must implement; no state (mostly); many interfaces per class; enables polymorphism |
| 4 | Fundamentals | Theory | What is an abstract class? | can't be instantiated; can have implemented methods and fields; subclasses fill in abstract methods; for shared base behaviour |
| 5 | Intermediate | Theory | Interface vs abstract class: when to use each? | interface: capability/contract across unrelated classes; abstract class: shared code among closely related classes; multiple interfaces, single base class; prefer interfaces for flexibility |
| 6 | Intermediate | Scenario | Your app calls Groq and Gemini for LLMs. How would you design the code with abstraction? | LlmProvider interface: generate(prompt) -> result; GroqProvider and GeminiProvider implement it; rest of the code depends on the interface; fallback wrapper and fakes for tests |
| 7 | Intermediate | Theory | What does 'program to an interface, not an implementation' mean? | depend on the contract type; implementation can be swapped; easier testing with mocks; less coupling |
| 8 | Intermediate | Theory | What is a leaky abstraction? | internal details leak through the interface; callers must know them to use it correctly; e.g. ORM hiding SQL until performance matters; design interfaces around real needs |
| 9 | Intermediate | Theory | How do abstraction and encapsulation differ? | abstraction: what is exposed (design level); encapsulation: how internals are protected (implementation); work together; both reduce complexity |
| 10 | Advanced | Theory | What makes a good interface? | small and focused; named after behaviour; stable over time; easy to implement and fake |
| 11 | Advanced | Scenario | How does abstraction make unit testing easier? | inject a fake implementation of the interface; no network or database in tests; deterministic results; test error paths easily |
| 12 | Advanced | Theory | Dart has no 'interface' keyword. How do you define one? | every class defines an implicit interface; use 'abstract class' with abstract methods; implement with 'implements'; Dart 3 'interface class' modifier |

---

## 2. Design principles

### OOP-6 · Composition vs inheritance

_has-a vs is-a, delegation, favouring composition, strategy via composition, flexibility at runtime_  
File: `oop_composition.json`

**Key points**

- Composition builds objects from other objects (has-a): a Car has an Engine.
- Favour composition over inheritance: behaviours can be swapped at runtime, fewer fragile hierarchies.
- Delegation: an object forwards work to a contained object.
- Inheritance fixes behaviour at compile time and exposes the parent's internals to subclasses.
- Use inheritance for true is-a relationships with stable contracts; composition for everything else.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is composition? | an object contains other objects; has-a relationship; uses their behaviour by delegation; built from parts |
| 2 | Fundamentals | Daily life | Explain composition vs inheritance with a daily-life example. | a smartphone has a camera, GPS and battery (composition); you can upgrade the camera without a new phone design; inheritance would be 'a camera-phone is a phone'; composition is more flexible |
| 3 | Fundamentals | Theory | What does 'favour composition over inheritance' mean? | prefer building from parts; avoid deep hierarchies; swap behaviours easily; fewer coupling problems |
| 4 | Fundamentals | Theory | How do you decide between is-a and has-a? | is-a: subclass can fully replace the parent; has-a: object uses another as a part; test with substitution; most relationships are has-a |
| 5 | Intermediate | Scenario | A game has Characters that can fly, swim or both. Inheritance leads to FlyingSwimmingCharacter classes. How does composition fix it? | give characters movement behaviour objects; FlyBehaviour, SwimBehaviour; combine any set; change at runtime |
| 6 | Intermediate | Theory | What is delegation? | object passes a request to another object; the wrapper adds or reuses behaviour; basis of decorator and strategy; explicit instead of inherited |
| 7 | Intermediate | Theory | What are the downsides of composition? | more objects and wiring; indirection; may need forwarding methods; dependency injection helps |
| 8 | Intermediate | Theory | How does Flutter favour composition? | widgets are composed, not subclassed for features; Padding(child: Text(...)); small widgets combine into screens; inheritance only for the base widget types |
| 9 | Intermediate | Scenario | Your Logger class needs file, console and remote outputs in different combinations. How do you design it? | Logger composes a list of output/sink objects; each sink implements write(); add or remove sinks; no subclass for each combination |
| 10 | Advanced | Theory | How does composition improve testability? | inject fake parts; test each part alone; swap dependencies; less hidden inherited behaviour |
| 11 | Advanced | Theory | When is inheritance still the better choice? | stable is-a with shared implementation; framework base classes; template method pattern; when composition adds needless boilerplate |
| 12 | Advanced | Scenario | Refactor 'class AdminUser extends User' when admins, moderators and premium users can overlap. | roles/permissions as composed objects; User has a set of roles; no subclass explosion; permissions checked through roles |

### OOP-7 · SOLID principles

_Single responsibility, open/closed, Liskov substitution, interface segregation, dependency inversion_  
File: `oop_solid.json`

**Key points**

- S - Single responsibility: a class has one reason to change.
- O - Open/closed: open for extension, closed for modification (add new classes instead of editing old ones).
- L - Liskov substitution: subclasses must be usable wherever the parent is, without surprises.
- I - Interface segregation: many small interfaces beat one fat interface.
- D - Dependency inversion: high-level code depends on abstractions; dependencies are injected.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What does SOLID stand for? | Single responsibility; Open/closed; Liskov substitution; Interface segregation, Dependency inversion |
| 2 | Fundamentals | Theory | Explain the single responsibility principle. | a class should have one reason to change; one job; e.g. separate report generation from report saving; smaller, focused classes |
| 3 | Fundamentals | Daily life | Explain single responsibility with a daily-life example. | a restaurant: chef cooks, waiter serves, cashier bills; if the chef also did billing, a tax change would affect cooking; each role changes for its own reasons; easier to replace one person |
| 4 | Fundamentals | Theory | Explain the open/closed principle. | add behaviour by adding code, not editing working code; use abstractions/polymorphism; e.g. new payment type = new class; less risk of breaking things |
| 5 | Intermediate | Theory | Explain Liskov substitution with an example of a violation. | subtype must honour the parent's contract; Square extending Rectangle breaks setWidth expectations; or a ReadOnlyList that throws on add; violations cause surprising bugs |
| 6 | Intermediate | Theory | Explain interface segregation. | clients shouldn't depend on methods they don't use; split fat interfaces; e.g. Printer vs Scanner instead of MultiFunctionDevice; smaller, focused contracts |
| 7 | Intermediate | Theory | Explain dependency inversion. | high-level modules depend on abstractions, not concrete classes; details implement the abstractions; inject dependencies (constructor injection); swap implementations and test easily |
| 8 | Intermediate | Scenario | A class 'UserService' validates input, saves to the DB, sends emails and logs. Which principle does it break, and how do you fix it? | single responsibility; split into validator, repository, email sender, logger; UserService coordinates them; each testable alone |
| 9 | Intermediate | Scenario | Every time a new notification channel is added, you edit a big if/else in NotificationService. Which principle and fix? | open/closed; Channel interface with send(); register channels; new channel = new class |
| 10 | Advanced | Theory | What is dependency injection, and how does it relate to dependency inversion? | DI: dependencies provided from outside (constructor, provider); DIP is the principle, DI is a technique; frameworks/containers (Riverpod providers, FastAPI Depends); enables testing with fakes |
| 11 | Advanced | Theory | Can you over-apply SOLID? | too many tiny classes and interfaces; indirection hurts readability; apply where change is likely; balance with simplicity (KISS, YAGNI) |
| 12 | Advanced | Scenario | How do SOLID principles show up in a Flutter + FastAPI project like an interview coach? | providers depend on interfaces (LlmProvider, TtsProvider); repositories separate data access; new providers added without editing callers; dependencies injected (Riverpod, Depends) |

### OOP-8 · Coupling, cohesion and clean design principles

_Low coupling, high cohesion, DRY, KISS, YAGNI, separation of concerns, code smells and refactoring_  
File: `oop_clean_design.json`

**Key points**

- Cohesion: how strongly the parts of a module belong together (want high). Coupling: how much modules depend on each other (want low).
- DRY: don't repeat knowledge (but don't merge things that only look alike). KISS: keep it simple. YAGNI: don't build what you don't need yet.
- Separation of concerns: UI, business logic and data access in different layers.
- Code smells: long methods, god classes, feature envy, duplicated code, long parameter lists.
- Refactor in small steps with tests.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What are coupling and cohesion? | coupling: dependency between modules (keep low); cohesion: relatedness inside a module (keep high); low coupling makes changes local; high cohesion makes modules understandable |
| 2 | Fundamentals | Theory | What do DRY, KISS and YAGNI mean? | DRY: don't repeat yourself; KISS: keep it simple; YAGNI: you aren't gonna need it; avoid over-engineering |
| 3 | Fundamentals | Daily life | Explain low coupling with a daily-life example. | phone chargers with a standard USB-C port; you can swap chargers and phones independently; a phone with a built-in, unique cable is tightly coupled; standard interfaces reduce coupling |
| 4 | Fundamentals | Theory | What is separation of concerns? | each part handles one concern; UI, logic, data access separated; changes stay local; easier testing |
| 5 | Intermediate | Theory | What is a god class, and why is it bad? | one class that does everything; huge, hard to understand and test; changes for many reasons; split by responsibility |
| 6 | Intermediate | Theory | When can DRY go wrong? | merging code that only looks similar but changes for different reasons; creates coupling; premature abstraction; duplicate a little before abstracting |
| 7 | Intermediate | Scenario | You find a 400-line function. How would you refactor it safely? | add tests around current behaviour; extract smaller functions with clear names; remove duplication; refactor in small steps, run tests each time |
| 8 | Intermediate | Theory | Name common code smells. | long methods and classes; duplicated code; long parameter lists; feature envy, primitive obsession |
| 9 | Intermediate | Scenario | Where should business logic live in a Flutter app: in widgets or elsewhere? | not in widgets (UI only); controllers/providers hold logic; repositories handle data; widgets stay simple and testable |
| 10 | Advanced | Theory | How do you measure or notice high coupling in a codebase? | changing one module forces changes in many; circular dependencies; hard to test without many mocks; dependency graphs show it |
| 11 | Advanced | Theory | What is technical debt, and how do you manage it? | shortcuts that make future changes harder; sometimes taken deliberately for speed; track it, pay down regularly; refactor when touching the code |
| 12 | Advanced | Scenario | An interviewer asks: 'how do you know your design is good?' How do you answer? | easy to change for likely requirements; easy to test; easy to understand for others; low coupling, high cohesion, no needless complexity |

### OOP-9 · Object lifecycle, memory and errors

_Stack vs heap, references, garbage collection, object lifetime, exceptions and error handling in OO code_  
File: `oop_memory_lifecycle.json`

**Key points**

- Local variables/references usually live on the stack; objects live on the heap.
- Garbage collectors free objects no longer reachable; reference cycles are handled by tracing GCs (Java, Dart), Python uses reference counting + a cycle collector.
- Memory leaks still happen when references are kept unintentionally (listeners, caches, static collections).
- Exceptions separate error handling from normal flow; throw specific exceptions, catch where you can handle them, clean up with finally/try-with-resources.
- Dispose resources explicitly (streams, controllers, file handles).

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | Where do objects live in memory, stack or heap? | objects on the heap; references/local variables on the stack; stack frames removed when functions return; heap managed by the GC |
| 2 | Fundamentals | Theory | What is garbage collection? | automatic freeing of unreachable objects; no manual free/delete; pauses or background work; Java, Dart, Python, JavaScript |
| 3 | Fundamentals | Daily life | Explain garbage collection with a daily-life example. | a cleaner who removes items nobody is using any more; items still linked to someone stay; you don't throw things away yourself; but hoarding (keeping references) defeats the cleaner |
| 4 | Fundamentals | Theory | What is an exception? | an object representing an error; thrown to stop normal flow; caught by a handler; carries a message and stack trace |
| 5 | Intermediate | Theory | How can memory leaks happen in garbage-collected languages? | references kept unintentionally; listeners and subscriptions not removed; growing static caches; closures holding large objects |
| 6 | Intermediate | Theory | When should you catch an exception, and when let it propagate? | catch where you can handle or add context; don't swallow exceptions silently; let it propagate to a boundary that reports it; catch specific types |
| 7 | Intermediate | Scenario | In Flutter, why must you dispose controllers (TextEditingController, AnimationController, streams)? | they hold resources and listeners; not disposing causes leaks; dispose in State.dispose(); or use widgets/providers that auto-dispose |
| 8 | Intermediate | Theory | Checked vs unchecked exceptions (Java)? | checked: must be declared or caught (IOException); unchecked: runtime errors (NullPointerException); checked force handling; many modern languages only use unchecked |
| 9 | Intermediate | Theory | What is the purpose of finally / try-with-resources / context managers? | code that always runs; release resources (files, connections); even on exceptions; Python 'with', Java try-with-resources |
| 10 | Advanced | Theory | Reference counting vs tracing garbage collection? | reference counting frees when count hits zero, immediate; can't free cycles alone; tracing GC marks reachable objects from roots; Python uses both |
| 11 | Advanced | Theory | What are custom exceptions, and when are they useful? | your own exception types; express domain errors (InsufficientFunds); callers catch precisely; carry extra information |
| 12 | Advanced | Scenario | An app's memory keeps growing during a long session. How do you investigate? | memory profiler / DevTools heap snapshots; compare snapshots over time; find retained objects and who holds them; fix listeners, caches, disposals |

### OOP-10 · OOP in interviews and real projects

_Modelling a domain, identifying classes, relationships, explaining design choices, common OOP interview questions_  
File: `oop_in_practice.json`

**Key points**

- Start from requirements: nouns become candidate classes, verbs become methods.
- Identify relationships: inheritance (is-a), composition/aggregation (has-a), association (uses).
- Keep classes small with clear responsibilities; hide state; depend on interfaces.
- Explain choices with trade-offs; mention patterns only when they solve a real problem.
- Common questions: four pillars with examples, interface vs abstract class, overloading vs overriding, composition vs inheritance, SOLID.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | How do you identify classes from a problem statement? | nouns are candidate classes; verbs are candidate methods; remove duplicates and attributes; check responsibilities |
| 2 | Fundamentals | Theory | What are association, aggregation and composition? | association: objects use each other; aggregation: has-a, parts can exist independently (team-players); composition: has-a, parts die with the whole (house-rooms); strength of ownership differs |
| 3 | Fundamentals | Daily life | Model a library from daily life: what classes would you create? | Book, Member, Loan, Library; Member borrows Book creating a Loan; Library manages books and members; fines when returns are late |
| 4 | Fundamentals | Theory | Explain the four pillars of OOP with one example each. | encapsulation: private balance with deposit(); abstraction: Payment interface; inheritance: SavingsAccount extends Account; polymorphism: shape.area() |
| 5 | Intermediate | Scenario | Design classes for a food ordering app's cart and checkout. | Cart has CartItems (product, quantity); Order created from the Cart; PaymentMethod interface; prices and totals computed in the domain |
| 6 | Intermediate | Theory | How do you explain a design choice in an interview? | state the requirement; options considered; chosen option and trade-off; when you'd change it |
| 7 | Intermediate | Scenario | How would you model users who can be both a driver and a rider in a ride app? | one User with roles/profiles (composition); DriverProfile and RiderProfile objects; avoid Driver extends User + Rider extends User conflict; permissions by role |
| 8 | Intermediate | Theory | What are common mistakes in OOP designs? | deep inheritance; god classes; public mutable fields; anaemic models with all logic in services |
| 9 | Intermediate | Theory | What is an anaemic domain model? | classes with only data, no behaviour; logic scattered in services; loses encapsulation; move behaviour to where the data is |
| 10 | Advanced | Scenario | Your OOP design must support a feature nobody has defined yet. How do you prepare without over-engineering? | keep code simple and well-tested; small interfaces at points of likely change; YAGNI for speculative features; refactor when the need is real |
| 11 | Advanced | Theory | How does OOP compare with functional programming for business logic? | OOP: state + behaviour together; FP: pure functions, immutable data; FP easier to test and reason about concurrency; most code mixes both |
| 12 | Advanced | Scenario | Explain a class design from your own project and what you'd change now. | describe the main classes and responsibilities; a decision that worked; a weakness discovered later; how you'd refactor it |
