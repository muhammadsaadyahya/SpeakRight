# Technical prep: Frontend

_Generated from `backend/app/learn/tech/frontend/` (edit the JSON, then re-run `scripts/tech_bank_md.py`)._

Source: Drafted for SpeakRight (owner review pending): web fundamentals, JavaScript, React, performance and security, plus Flutter.

11 topics, 132 questions. Each question: depth, type, and the points a good answer covers (the judge's checklist).

## Contents

- **1. Web fundamentals**: FE-1 How browsers render a page, FE-2 HTML semantics, accessibility and CSS layout
- **2. JavaScript**: FE-3 JavaScript core concepts, FE-4 Asynchronous JavaScript and the event loop
- **3. React**: FE-5 React fundamentals, FE-6 React hooks and re-rendering, FE-7 State management and data fetching
- **4. Performance, security and rendering**: FE-8 Web performance, FE-9 Frontend security, FE-10 Rendering strategies: CSR, SSR, SSG, FE-11 Flutter fundamentals

---

## 1. Web fundamentals

### FE-1 · How browsers render a page

_HTML parsing, DOM and CSSOM, render tree, layout, paint, composite, critical rendering path, reflow vs repaint_  
File: `fe_browser_rendering.json`

**Key points**

- The browser downloads HTML, parses it into the DOM, parses CSS into the CSSOM, combines them into the render tree.
- Then layout (sizes and positions), paint (pixels), and composite (layers on the GPU).
- CSS blocks rendering; synchronous scripts block parsing (use defer/async).
- Changing layout properties (width, top) triggers reflow + repaint (expensive); transform/opacity can be composited only (cheap).
- Critical rendering path optimisation: inline critical CSS, defer JS, minimise blocking resources.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What happens after the browser receives HTML? | parse HTML into the DOM; parse CSS into the CSSOM; build the render tree; layout, paint, composite |
| 2 | Fundamentals | Theory | What is the DOM? | tree of objects representing the page; JavaScript can read and change it; built from HTML; changes trigger re-rendering |
| 3 | Fundamentals | Daily life | Explain the rendering steps with a daily-life example. | building a house: blueprint (DOM), interior design rules (CSSOM); measure where each room and furniture goes (layout); paint the walls (paint); assemble finished parts (composite) |
| 4 | Fundamentals | Theory | Why should script tags use defer or async? | normal scripts block HTML parsing; defer: download in parallel, run after parsing in order; async: run as soon as downloaded, any order; faster first render |
| 5 | Intermediate | Theory | Reflow vs repaint: what's the difference? | reflow (layout): recalculating sizes/positions; repaint: redrawing pixels without layout change; reflow is more expensive and can cascade; batch DOM reads/writes |
| 6 | Intermediate | Theory | Why are transform and opacity animations smoother than animating top/left? | they can be handled by the compositor on the GPU; no layout or paint each frame; 60 fps easier; top/left trigger layout |
| 7 | Intermediate | Theory | What is the critical rendering path? | steps needed to show the first pixels; HTML, CSS and blocking JS; minimise and prioritise critical resources; faster first contentful paint |
| 8 | Intermediate | Scenario | A page shows blank for 3 seconds before content appears. What could be blocking? | large render-blocking CSS; synchronous JS in the head; slow server response; heavy fonts; check with DevTools performance |
| 9 | Intermediate | Theory | What is layout thrashing? | reading layout (offsetHeight) then writing styles repeatedly in a loop; forces many synchronous reflows; very slow; batch reads, then writes (or requestAnimationFrame) |
| 10 | Advanced | Theory | What does the browser do differently for elements on their own compositor layer? | painted separately; moved/faded on the GPU without repainting others; will-change hints; too many layers waste memory |
| 11 | Advanced | Theory | How does the browser decide what to download first? | resource priorities (CSS, fonts high; images lower); preload/prefetch hints; fetchpriority attribute; HTTP/2 multiplexing |
| 12 | Advanced | Scenario | How would you investigate a janky scroll on a long list? | DevTools performance recording; look for long tasks, layout and paint; virtualise the list; avoid expensive scroll handlers (passive listeners, throttling) |

### FE-2 · HTML semantics, accessibility and CSS layout

_Semantic HTML, accessibility (a11y), box model, specificity, flexbox vs grid, responsive design_  
File: `fe_html_css.json`

**Key points**

- Semantic tags (header, nav, main, article, button) give meaning to browsers, screen readers and search engines.
- Accessibility: labels for inputs, alt text, keyboard navigation, focus states, colour contrast, ARIA only when needed.
- Box model: content + padding + border + margin; box-sizing: border-box makes widths predictable.
- Specificity decides which CSS rule wins: inline > id > class/attribute > element; avoid !important.
- Flexbox for one-dimensional layouts (rows or columns), Grid for two-dimensional; responsive with media queries, relative units, mobile-first.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is semantic HTML, and why does it matter? | tags that describe meaning (nav, main, button); screen readers understand structure; better SEO; easier to maintain |
| 2 | Fundamentals | Theory | Explain the CSS box model. | content, padding, border, margin; width applies to content by default; box-sizing: border-box includes padding and border; margins can collapse vertically |
| 3 | Fundamentals | Daily life | Explain web accessibility with a daily-life example. | ramps and lifts in a building for wheelchair users; they help everyone (parents with prams, deliveries); on the web: keyboard access, screen readers, contrast; build it in from the start |
| 4 | Fundamentals | Theory | Flexbox vs Grid: when do you use each? | flexbox: one dimension (a row or a column); grid: two dimensions (rows and columns); flexbox for navbars, button groups; grid for page layouts, galleries |
| 5 | Intermediate | Theory | How does CSS specificity work? | inline styles > ids > classes/attributes/pseudo-classes > elements; more specific selector wins; equal specificity: later rule wins; !important overrides (avoid) |
| 6 | Intermediate | Theory | Why use a <button> instead of a clickable <div>? | keyboard focus and Enter/Space work automatically; screen readers announce it as a button; correct semantics; div needs extra work (tabindex, role, key handlers) |
| 7 | Intermediate | Theory | What is responsive design? | layout adapts to screen sizes; media queries, flexible units (%, rem, vw); mobile-first approach; responsive images |
| 8 | Intermediate | Scenario | How would you make a login form accessible? | label elements tied to inputs; clear error messages linked to fields; keyboard navigable, visible focus; sufficient contrast |
| 9 | Intermediate | Theory | rem vs em vs px? | px: fixed; em: relative to the parent font size (compounds); rem: relative to the root font size; rem respects user font settings |
| 10 | Advanced | Theory | When should you use ARIA attributes? | only when native HTML can't express it; custom widgets (tabs, dialogs); wrong ARIA is worse than none; test with a screen reader |
| 11 | Advanced | Theory | What is a stacking context, and why does z-index sometimes 'not work'? | elements are stacked within their stacking context; created by position + z-index, opacity < 1, transform; a child can't escape its parent's context; fix the parent context |
| 12 | Advanced | Scenario | A design looks perfect on desktop but breaks on small phones. How do you fix it systematically? | mobile-first CSS; flexible layouts (flex-wrap, grid auto-fit); test common breakpoints; avoid fixed widths; responsive images and text |

---

## 2. JavaScript

### FE-3 · JavaScript core concepts

_var/let/const, scope and hoisting, closures, this, prototypes, == vs ===, value vs reference_  
File: `fe_js_core.json`

**Key points**

- let/const are block-scoped; var is function-scoped and hoisted (undefined before assignment). Prefer const.
- Closures: a function remembers variables from where it was created; used for private state, callbacks, factories.
- this depends on how a function is called (object method, new, call/apply/bind); arrow functions take this from their surrounding scope.
- Objects inherit through prototypes; classes are syntax over prototypes.
- === compares without type coercion; objects and arrays are compared by reference.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is the difference between var, let and const? | var: function-scoped, hoisted, can be redeclared; let: block-scoped, reassignable; const: block-scoped, can't be reassigned (object contents can change); prefer const, then let |
| 2 | Fundamentals | Theory | == vs ===? | == converts types before comparing; === compares value and type; '0' == 0 is true, '0' === 0 is false; use === |
| 3 | Fundamentals | Daily life | Explain closures with a daily-life example. | a backpack a function carries with it; contains variables from where it was created; still available when the function runs later elsewhere; e.g. a counter remembering its count |
| 4 | Fundamentals | Theory | What is hoisting? | declarations moved to the top of their scope; var is initialised to undefined; let/const are in a temporal dead zone until declared; function declarations are fully hoisted |
| 5 | Intermediate | Theory | How is 'this' determined in JavaScript? | method call: the object before the dot; new: the new object; call/apply/bind: set explicitly; arrow functions: inherit this from the outer scope |
| 6 | Intermediate | Theory | What is prototypal inheritance? | objects link to a prototype object; property lookup walks the prototype chain; classes are syntax sugar over prototypes; methods shared via the prototype |
| 7 | Intermediate | Theory | Value vs reference types? | primitives copied by value; objects/arrays copied by reference; mutating a shared object affects all references; spread/structuredClone to copy |
| 8 | Intermediate | Scenario | A loop with var creates buttons whose click handlers all show the last index. Why, and how do you fix it? | var is function-scoped: one shared variable; handlers run after the loop finished; use let (new binding per iteration); or a closure capturing the value |
| 9 | Intermediate | Theory | What are higher-order functions? Give examples. | functions that take or return functions; map, filter, reduce; callbacks, debounce; enable reusable logic |
| 10 | Advanced | Theory | What are debounce and throttle, and when do you use each? | debounce: run after events stop for X ms (search input); throttle: at most once per X ms (scroll, resize); reduce work and network calls; implemented with closures and timers |
| 11 | Advanced | Theory | What causes memory leaks in JavaScript apps? | forgotten event listeners and timers; closures holding big objects; detached DOM nodes still referenced; growing global caches |
| 12 | Advanced | Theory | What is the difference between shallow and deep copy? | shallow: top level copied, nested objects shared; deep: everything copied; spread/Object.assign are shallow; structuredClone for deep copies |

### FE-4 · Asynchronous JavaScript and the event loop

_Call stack, event loop, callbacks, promises, async/await, microtasks vs macrotasks, fetch, error handling_  
File: `fe_async_js.json`

**Key points**

- JavaScript runs on one thread; long tasks block the UI.
- The event loop runs the call stack, then microtasks (promise callbacks), then the next macrotask (timers, I/O, events).
- Promises represent future values; async/await is syntax over promises. Use try/catch for errors.
- Promise.all runs in parallel and fails fast; Promise.allSettled waits for all; Promise.race takes the first.
- fetch doesn't reject on HTTP errors (check response.ok); use AbortController for cancellation/timeouts.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | Why does JavaScript need asynchronous code? | single thread; waiting for network would freeze the page; async lets other work continue; results handled later via callbacks/promises |
| 2 | Fundamentals | Theory | What is a promise? | object for a value that arrives later; pending, fulfilled or rejected; then/catch or await; chainable |
| 3 | Fundamentals | Daily life | Explain promises with a daily-life example. | a token at a fast-food counter; you don't wait at the counter; when food is ready you're called (resolved); or told it's unavailable (rejected) |
| 4 | Fundamentals | Theory | What does async/await do? | write async code that reads like sync code; await pauses the function until the promise settles; doesn't block the thread; errors with try/catch |
| 5 | Intermediate | Theory | Explain the event loop, microtasks and macrotasks. | call stack runs synchronous code; then all microtasks (promise callbacks); then one macrotask (setTimeout, events); repeat; rendering happens between tasks |
| 6 | Intermediate | Theory | What does this print: console.log(1); setTimeout(() => log(2)); Promise.resolve().then(() => log(3)); console.log(4)? | 1 and 4 first (synchronous); then 3 (microtask); then 2 (macrotask); order: 1, 4, 3, 2 |
| 7 | Intermediate | Theory | Promise.all vs Promise.allSettled vs Promise.race? | all: parallel, rejects on the first failure; allSettled: waits for all, gives each result; race: first to settle wins; choose by error handling needs |
| 8 | Intermediate | Scenario | Three independent API calls are made one after another with await. How do you speed it up? | start them together; await Promise.all; total time = slowest call; handle partial failure |
| 9 | Intermediate | Theory | Why doesn't fetch reject on a 404 or 500? | it only rejects on network failure; HTTP errors are valid responses; check response.ok / status; throw your own error |
| 10 | Advanced | Theory | How do you cancel a fetch request? | AbortController; pass signal to fetch; controller.abort(); useful for search-as-you-type and unmounted components |
| 11 | Advanced | Theory | How do you keep heavy computation from freezing the UI? | split work into chunks (setTimeout/requestIdleCallback); Web Workers on another thread; move it to the server; show progress |
| 12 | Advanced | Scenario | A search box shows results for an older query after a newer one. Why, and how do you fix it? | responses arrive out of order (race); cancel previous requests with AbortController; or ignore responses that aren't for the latest query; debounce input |

---

## 3. React

### FE-5 · React fundamentals

_Components, JSX, props vs state, one-way data flow, virtual DOM and reconciliation, keys, controlled inputs_  
File: `fe_react_basics.json`

**Key points**

- UI = function of state: components return JSX describing the UI; React updates the DOM when state changes.
- Props are inputs from the parent (read-only); state is data a component owns and changes.
- One-way data flow: data goes down via props, events go up via callbacks; lift state up to share it.
- Reconciliation: React compares the new element tree with the old one (virtual DOM diff) and applies minimal DOM changes; stable keys in lists matter.
- Controlled inputs keep form values in state.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is React, and why use it? | library for building UIs from components; declarative: describe UI for a given state; React updates the DOM efficiently; reusable components |
| 2 | Fundamentals | Theory | Props vs state? | props: passed from parent, read-only; state: owned by the component, can change; changing state re-renders; props change when the parent re-renders |
| 3 | Fundamentals | Daily life | Explain components with a daily-life example. | LEGO bricks; small pieces combine into bigger structures; the same brick is reused in many places; each brick has its own shape (props) |
| 4 | Fundamentals | Theory | What is JSX? | HTML-like syntax in JavaScript; compiled to React.createElement / jsx calls; can embed expressions in {}; not required but standard |
| 5 | Intermediate | Theory | What is the virtual DOM, and how does reconciliation work? | lightweight description of the UI; on change, React builds a new tree and diffs it with the old; applies only the needed DOM updates; heuristics: same type = update, different = replace |
| 6 | Intermediate | Theory | Why do list items need stable keys? | help React match items between renders; index keys break with reordering/insertion; wrong state attached to wrong items; use a unique id |
| 7 | Intermediate | Theory | What does 'lifting state up' mean? | move shared state to the closest common parent; pass it down as props; children update via callbacks; single source of truth |
| 8 | Intermediate | Theory | Controlled vs uncontrolled inputs? | controlled: value from state, onChange updates it; uncontrolled: DOM keeps the value, read with a ref; controlled allows validation and formatting; uncontrolled is simpler for basic forms |
| 9 | Intermediate | Scenario | How would you structure components for a product listing page with filters? | page component holds filter state; FilterPanel and ProductList as children; props down, callbacks up; fetch data based on filters |
| 10 | Advanced | Theory | Why should state be treated as immutable in React? | React compares references to detect changes; mutating doesn't trigger re-render reliably; create new objects/arrays (spread, map); enables memoisation |
| 11 | Advanced | Theory | What is prop drilling, and how do you avoid it? | passing props through many layers that don't use them; Context for widely used data; state management libraries; component composition (children) |
| 12 | Advanced | Theory | What is React's rendering model with concurrent features (briefly)? | rendering can be interrupted and prioritised; urgent updates (typing) before transitions; useTransition, Suspense; smoother UIs on slow devices |

### FE-6 · React hooks and re-rendering

_useState, useEffect, dependency arrays, cleanup, useMemo/useCallback, React.memo, custom hooks, rules of hooks_  
File: `fe_react_hooks.json`

**Key points**

- useState stores state; setting it schedules a re-render. useEffect runs side effects after render (fetching, subscriptions) and can return a cleanup.
- The dependency array decides when the effect re-runs; missing deps cause stale values, wrong deps cause loops.
- A component re-renders when its state changes or its parent re-renders; React.memo, useMemo and useCallback avoid unnecessary work when measured as needed.
- Custom hooks extract reusable stateful logic (useFetch, useDebounce).
- Rules of hooks: call at the top level, only in components/custom hooks, same order every render.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What are hooks? | functions that add state and lifecycle features to function components; useState, useEffect, useContext...; replace class lifecycle methods; reusable via custom hooks |
| 2 | Fundamentals | Theory | What does useEffect do, and when does it run? | runs side effects after render; dependency array controls re-runs; empty array: once after mount; cleanup runs before the next effect and on unmount |
| 3 | Fundamentals | Daily life | Explain useEffect cleanup with a daily-life example. | turning off the tap when you leave the kitchen; you started something (subscription/timer); you must stop it when leaving; otherwise it keeps running (leak) |
| 4 | Fundamentals | Theory | What are the rules of hooks? | only call at the top level (not in loops/conditions); only in components or custom hooks; same order every render; React relies on call order |
| 5 | Intermediate | Theory | When does a React component re-render? | its state changes; its parent re-renders; context it uses changes; not when a plain variable changes |
| 6 | Intermediate | Scenario | An effect fetching data runs in an infinite loop. Why? | it sets state that is in its dependency array; or depends on an object recreated every render; fix the dependencies; memoise or move the object |
| 7 | Intermediate | Theory | useMemo vs useCallback vs React.memo? | useMemo: cache a computed value; useCallback: cache a function reference; React.memo: skip re-render if props are equal; use when profiling shows a need |
| 8 | Intermediate | Theory | What is a stale closure in React? | an effect/callback captures old state values; runs later with outdated data; include dependencies or use functional setState; or refs for latest values |
| 9 | Intermediate | Scenario | Write the idea of a custom hook useDebounce(value, delay). | state for the debounced value; effect sets a timer to update after delay; cleanup clears the timer on change; returns the debounced value |
| 10 | Advanced | Theory | Why might fetching in useEffect cause race conditions, and how do you handle it? | older request may finish after a newer one; ignore results with a cancelled flag or AbortController; or use a data library (React Query); handle loading/error states |
| 11 | Advanced | Theory | useRef: what is it for? | mutable value that persists across renders without re-rendering; access DOM elements; store timers, previous values; changing it doesn't trigger render |
| 12 | Advanced | Scenario | A large list re-renders on every keystroke in a search box. How do you fix it? | memoise list items (React.memo) with stable props; debounce the search; virtualise the list; useTransition/useDeferredValue for non-urgent updates |

### FE-7 · State management and data fetching

_Local vs global state, Context, Redux/Zustand, server state (React Query), caching, optimistic updates_  
File: `fe_state_management.json`

**Key points**

- Keep state as local as possible; lift it up only when shared.
- Context passes data deeply without prop drilling (theme, auth) but re-renders all consumers on change.
- Global stores (Redux Toolkit, Zustand) for complex client state shared across many screens.
- Server state (data from APIs) is different: use React Query/SWR for caching, background refetching, deduplication, retries.
- Optimistic updates show the change immediately and roll back if the server fails.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What kinds of state exist in a frontend app? | local UI state (open/closed, input text); global client state (theme, cart); server state (data from APIs); URL state (filters, page) |
| 2 | Fundamentals | Theory | What is React Context for? | share data without passing props through every level; theme, current user, language; provider + consumers; not a full state manager |
| 3 | Fundamentals | Daily life | Explain global state with a daily-life example. | a notice board in an office; everyone reads the same information; one place to update; without it, messages passed person to person (prop drilling) |
| 4 | Fundamentals | Theory | When would you use Redux or Zustand? | many components share complex state; predictable updates and dev tools; large teams and apps; not needed for small apps |
| 5 | Intermediate | Theory | Why treat server state differently from client state? | it lives on the server and can change without you; needs caching, refetching, invalidation; loading and error states; libraries like React Query handle it |
| 6 | Intermediate | Theory | What problem does Context have at scale? | every consumer re-renders when the value changes; big contexts cause many re-renders; split contexts, memoise values; or use a store with selectors |
| 7 | Intermediate | Scenario | A shopping cart must persist across pages and reloads. How do you manage it? | global store for the cart; persist to localStorage (or server for logged-in users); sync on login; derived values (totals) computed |
| 8 | Intermediate | Theory | What are optimistic updates? | update the UI before the server confirms; feels instant; roll back on failure; good for likes, toggles |
| 9 | Intermediate | Scenario | Two components fetch the same user profile at the same time. How do you avoid duplicate requests? | shared cache with request deduplication (React Query/SWR); fetch in a common parent; cache with a stale time; invalidate on update |
| 10 | Advanced | Theory | How does Redux's unidirectional data flow work? | UI dispatches actions; reducers compute new state (pure functions); store notifies subscribers; predictable, time-travel debugging |
| 11 | Advanced | Theory | When should state live in the URL? | filters, search, pagination, selected tab; shareable and bookmarkable links; back button works; read it on load |
| 12 | Advanced | Scenario | How do you keep a list fresh when other users change data (e.g. a team task board)? | refetch on focus/interval; WebSockets/SSE for live updates; invalidate cache on events; handle conflicts |

---

## 4. Performance, security and rendering

### FE-8 · Web performance

_Core Web Vitals, bundle size, code splitting, lazy loading, image optimisation, caching, measuring_  
File: `fe_performance.json`

**Key points**

- Core Web Vitals: LCP (main content load time), INP (responsiveness to input), CLS (layout shifts).
- Reduce JavaScript: code splitting, tree shaking, lazy loading routes/components, remove unused libraries.
- Optimise images: modern formats (WebP/AVIF), correct sizes (srcset), lazy load below the fold, set width/height to prevent shifts.
- Cache static assets with long TTLs and hashed file names; use a CDN; compress (gzip/brotli).
- Measure first with Lighthouse, DevTools and real-user monitoring.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What are Core Web Vitals? | LCP: how fast the main content appears; INP: how quickly the page responds to input; CLS: how much the layout jumps; Google uses them for ranking |
| 2 | Fundamentals | Theory | How do you make images load faster? | compress, modern formats (WebP/AVIF); right size per device (srcset); lazy load off-screen images; CDN |
| 3 | Fundamentals | Daily life | Explain lazy loading with a daily-life example. | a restaurant brings dishes as you need them, not the whole menu at once; the table isn't overloaded; you start eating sooner; later dishes arrive when you get to them |
| 4 | Fundamentals | Theory | What is code splitting? | split the JS bundle into chunks; load only what the current page needs; lazy-load the rest; smaller initial download |
| 5 | Intermediate | Theory | What causes layout shift (CLS), and how do you prevent it? | images/ads without reserved size; fonts swapping; content injected above existing content; set width/height, reserve space |
| 6 | Intermediate | Theory | What is tree shaking? | bundler removes unused exports; needs ES modules; smaller bundles; import only what you use |
| 7 | Intermediate | Scenario | Your React app's first load is 3 MB of JavaScript. How do you reduce it? | analyse the bundle (webpack/vite analyser); route-based code splitting; replace heavy libraries, import selectively; compression and caching |
| 8 | Intermediate | Theory | How do caching headers and hashed file names work together? | hash in file name changes when content changes; cache static files for a year; new deploy = new names = fresh download; HTML not cached long |
| 9 | Intermediate | Theory | What is list virtualisation? | render only visible rows; reuse elements while scrolling; handles thousands of items; react-window, Flutter ListView.builder |
| 10 | Advanced | Theory | What improves INP (interaction responsiveness)? | break up long tasks; avoid heavy work in event handlers; defer non-urgent updates; Web Workers for computation |
| 11 | Advanced | Theory | Lab data vs field data in performance measurement? | lab: Lighthouse in controlled conditions; field: real users (RUM, CrUX); lab for debugging, field for reality; real devices are slower |
| 12 | Advanced | Scenario | Users on slow mobile networks complain the app is slow. What do you prioritise? | reduce bytes: JS, images, fonts; server-side rendering or static generation for first paint; cache aggressively, service worker; measure on throttled networks |

### FE-9 · Frontend security

_XSS, CSRF, CORS, token storage, Content Security Policy, third-party scripts, never trusting the client_  
File: `fe_security.json`

**Key points**

- XSS: attacker's script runs in your page (stealing tokens/data). Frameworks escape output by default; danger is innerHTML/dangerouslySetInnerHTML with user content.
- CSRF: another site triggers requests with the user's cookies; defend with SameSite cookies and CSRF tokens.
- CORS is enforced by browsers based on the server's headers; it doesn't protect the server from non-browser clients.
- Token storage: HttpOnly cookies are safer from XSS than localStorage; never put secrets/API keys in frontend code.
- CSP restricts where scripts can load from; audit third-party scripts; all validation must be repeated on the server.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is XSS? | cross-site scripting; attacker's JavaScript runs in your users' browsers; steals data/tokens, acts as the user; from unescaped user content |
| 2 | Fundamentals | Theory | Why can't you hide an API key in frontend code? | all frontend code is downloaded by users; anyone can read it in DevTools; keys must stay on the backend; use a backend proxy |
| 3 | Fundamentals | Daily life | Explain XSS with a daily-life example. | someone writes instructions on a community notice board; a helper reads the board and follows every instruction; an attacker writes 'give me the keys'; escape content so it's shown, not executed |
| 4 | Fundamentals | Theory | What is CORS, from the frontend's point of view? | browser blocks cross-origin responses unless the server allows them; server decides allowed origins; preflight OPTIONS request for some requests; fix on the server, not by disabling in the browser |
| 5 | Intermediate | Theory | How do React and other frameworks help prevent XSS, and where can you still introduce it? | they escape values in templates by default; dangerouslySetInnerHTML / innerHTML bypass it; javascript: URLs in links; sanitise HTML (DOMPurify) |
| 6 | Intermediate | Theory | Where should you store auth tokens in a web app? | HttpOnly, Secure, SameSite cookies resist XSS theft; localStorage is readable by any script; cookies need CSRF protection; short-lived tokens |
| 7 | Intermediate | Theory | What is a Content Security Policy? | header listing allowed sources of scripts/styles; blocks injected inline scripts; limits damage of XSS; report-only mode to test |
| 8 | Intermediate | Scenario | Your page shows user comments with formatting (bold, links). How do you render them safely? | use a safe markup format (Markdown) and sanitise output; allowlist tags and attributes; strip scripts and event handlers; CSP as a backup |
| 9 | Intermediate | Theory | Why is client-side validation not security? | users can bypass it with DevTools or curl; server must validate everything; client validation is for UX; never trust the client |
| 10 | Advanced | Theory | What risks do third-party scripts (analytics, chat widgets) bring? | they run with full access to your page; a compromised vendor compromises you; Subresource Integrity, CSP; load only what you need |
| 11 | Advanced | Theory | What is clickjacking, and how do you prevent it? | your page loaded invisibly in an iframe to trick clicks; X-Frame-Options / CSP frame-ancestors; deny framing; especially for sensitive actions |
| 12 | Advanced | Scenario | A mobile app (Flutter) stores API keys. Where should they live? | never hard-coded in the app; platform secure storage (Keychain/Keystore); send over HTTPS only; prefer backend-held keys for shared secrets |

### FE-10 · Rendering strategies: CSR, SSR, SSG

_Client-side rendering, server-side rendering, static generation, incremental regeneration, hydration, SEO, Next.js_  
File: `fe_rendering_strategies.json`

**Key points**

- CSR: browser downloads JS and renders everything (SPA). Simple hosting, slower first paint, weaker SEO.
- SSR: server renders HTML per request; fast first paint and SEO; more server work; hydration makes it interactive.
- SSG: HTML built at build time; fastest and cheapest (CDN); stale until rebuilt. ISR rebuilds pages in the background.
- Hydration attaches JavaScript to server-rendered HTML; too much JS still delays interactivity.
- Next.js mixes strategies per page; React Server Components render parts only on the server.

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is client-side rendering (an SPA)? | server sends a mostly empty HTML + JS bundle; browser builds the UI; fast navigation after the first load; slow first paint and SEO challenges |
| 2 | Fundamentals | Theory | What is server-side rendering? | server generates HTML for each request; user sees content quickly; good for SEO; more server load; needs hydration |
| 3 | Fundamentals | Daily life | Explain CSR vs SSR vs SSG with a daily-life example. | CSR: flat-pack furniture you assemble at home; SSR: furniture assembled by the shop when you order; SSG: ready-made furniture waiting in the warehouse; trade-offs in speed, effort and freshness |
| 4 | Fundamentals | Theory | What is static site generation? | pages rendered at build time; served from a CDN; very fast and cheap; content updates need a rebuild (or ISR) |
| 5 | Intermediate | Theory | What is hydration? | JavaScript attaches event handlers to server-rendered HTML; makes the page interactive; costly with large bundles; partial/progressive hydration reduces it |
| 6 | Intermediate | Scenario | Which rendering strategy for (a) a blog, (b) a logged-in dashboard, (c) an e-commerce product page? | blog: SSG; dashboard: CSR (private, interactive); product page: SSR or ISR for SEO and freshness; mix per page |
| 7 | Intermediate | Theory | Why does SEO care about rendering strategy? | crawlers want content in the HTML; CSR content may be indexed late or poorly; SSR/SSG provide ready HTML; meta tags per page |
| 8 | Intermediate | Theory | What is incremental static regeneration (ISR)? | static pages regenerated in the background after a time or on demand; fast like SSG; reasonably fresh; Next.js feature |
| 9 | Intermediate | Theory | What are the costs of SSR? | server compute per request; higher time to first byte if slow data; caching complexity; hydration mismatch bugs |
| 10 | Advanced | Theory | What are React Server Components? | components rendered only on the server; their code isn't sent to the browser; fetch data directly on the server; client components for interactivity |
| 11 | Advanced | Theory | What is a hydration mismatch, and what causes it? | server HTML differs from the first client render; dates, random values, browser-only APIs; React warns and may re-render; render consistent output, use effects for client-only data |
| 12 | Advanced | Scenario | Your marketing site is SSR and slow under traffic. What would you change? | move pages to SSG/ISR; cache rendered HTML at the CDN; reduce server data fetching; edge rendering |

### FE-11 · Flutter fundamentals

_Widgets, Stateless vs Stateful, build method, widget/element/render trees, state management (Riverpod), async UI, performance_  
File: `fe_flutter.json`

**Key points**

- Everything in Flutter is a widget: an immutable description of part of the UI. build() returns widgets for the current state.
- StatelessWidget has no mutable state; StatefulWidget keeps a State object; setState triggers a rebuild of that subtree.
- Three trees: widgets (configuration), elements (instances in the tree), render objects (layout and paint). Rebuilding widgets is cheap.
- State management (Riverpod, Provider, Bloc) separates business logic from UI and shares state; FutureBuilder/AsyncValue for async data.
- Performance: const constructors, ListView.builder for long lists, avoid heavy work in build, keep work off the UI isolate (compute/isolates).

| # | Depth | Type | Question | A good answer covers |
|---|---|---|---|---|
| 1 | Fundamentals | Theory | What is a widget in Flutter? | immutable description of part of the UI; composed into a tree; build() returns widgets; everything is a widget: layout, padding, text |
| 2 | Fundamentals | Theory | StatelessWidget vs StatefulWidget? | stateless: depends only on its inputs; stateful: has a State object that can change; setState triggers a rebuild; use stateless when possible |
| 3 | Fundamentals | Daily life | Explain Flutter's widget rebuild with a daily-life example. | a restaurant menu reprinted when prices change; the menu is a cheap description; the kitchen (render objects) doesn't get rebuilt; only what changed is updated |
| 4 | Fundamentals | Theory | What does the build method do, and when is it called? | returns the widget tree for the current state; called after setState, when parents rebuild, or dependencies change; must be fast and side-effect free; can be called many times |
| 5 | Intermediate | Theory | Explain the widget, element and render object trees. | widgets: immutable configuration; elements: live instances that hold state and link widgets to render objects; render objects: layout and paint; Flutter reuses elements/render objects when the widget type and key match |
| 6 | Intermediate | Theory | Why use a state management solution like Riverpod? | share state across screens; separate logic from UI; testable providers; handles async state (loading/error/data) |
| 7 | Intermediate | Theory | Why are const constructors good for performance? | const widgets are created once; Flutter can skip rebuilding them; less garbage; use const where inputs don't change |
| 8 | Intermediate | Scenario | A list of 5,000 history items scrolls badly. How do you fix it? | ListView.builder builds only visible items; avoid heavy widgets per row; cache images; paginate data loading |
| 9 | Intermediate | Theory | How do you show loading, error and data states from an API call? | FutureBuilder/StreamBuilder or Riverpod AsyncValue; show a spinner while loading; error message with retry; data view when ready |
| 10 | Advanced | Theory | What are keys in Flutter, and when are they needed? | help Flutter match widgets to elements across rebuilds; needed when reordering/removing stateful items in lists; ValueKey, ObjectKey, GlobalKey; wrong/missing keys move state to the wrong item |
| 11 | Advanced | Theory | What is an isolate, and when do you use one? | separate thread with its own memory; for CPU-heavy work (parsing big JSON, image processing); keeps the UI at 60 fps; communicate by messages (compute()) |
| 12 | Advanced | Scenario | How would you structure a medium-size Flutter app (like an interview coach)? | feature folders (interview, report, learn); providers/controllers for logic, widgets for UI; repositories for data (SQLite, API); tests for controllers and widgets |
