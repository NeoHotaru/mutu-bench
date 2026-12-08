The following two bugs were reported against the repository in `/work` (the `rollup` bundler). Fix both of them.
Your work is checked with hidden regression tests for each problem, together with the repository's existing tests.

---

## Problem 1: Deleting a property on a namespace import emits `delete id`, causing a SyntaxError

### Rollup Version

4.68.0

### Operating System (or Browser)

macOS (Darwin 25.3.0)

### Node Version (if applicable)

v24.14.1

### Reproduction

`main.js`:

```js
import * as ns from './m.js';
try {
  delete ns.b;
} catch (e) {
  console.log(e.constructor.name);
}
```

`m.js`:

```js
export const b = 1;
```

Options: `output.format: 'es'`.

### Expected Behaviour

Given a module that deletes an exported property on a namespace import:

```js
// m.mjs
export const b = 1;

// main.mjs
import * as ns from './m.mjs';
try {
  delete ns.b;
} catch (e) {
  console.log(e.constructor.name);
}
```

Running `node main.mjs` directly catches a runtime `TypeError` and logs `TypeError` (deleting a property on a module namespace object returns `false`, which throws a `TypeError` in strict mode). The bundled output should preserve valid syntax and throw a runtime `TypeError` when evaluated.

### Actual Behaviour

Running `rollup main.mjs --format es` logs an `ILLEGAL_REASSIGNMENT` warning and rewrites `ns.b` directly to the bound identifier `b` inside the `delete` expression:

```js
const b = 1;

try {
  delete b;
} catch (e) {
  console.log(e.constructor.name);
}
```

Loading this bundle fails at parse time with `SyntaxError: Delete of an unqualified identifier in strict mode` instead of throwing a runtime `TypeError`.

---

## Problem 2: `system` format: destructuring assignment to an exported `let` is a SyntaxError, and for-of/for-in assignments are not exported

### Rollup Version

4.68.0 (also 5.0.0-2)

### Operating System (or Browser)

Linux

### Node Version (if applicable)

v26.13.0

### Reproduction

`main.js`:

```js
import { a, b, c, run } from './m.js';
run();
console.log(a, b, c);
```

`m.js`:

```js
export let a = 0, b = 0, c = 0;
export function run() {
  [a] = [1];
  for (b of [2]);
  for (c in { 3: 0 });
}
```

Options: `output.format: 'system'`, `output.preserveModules: true`.

### Expected Behaviour

Assignments to an exported `let` should update the export in `system` output, and the output should parse.

### Actual Behaviour

1. An array destructuring assignment used as a statement is wrapped in an unparenthesized function expression:

```js
// counter.js
export let count = 0;
export function reset(values) {
  [count] = values;
}
```

`rollup counter.js -f system` gives

```js
let count = exports("count", 0);
function reset(values) {
  function (v) { return exports("count", count), v; }([count] = values);
}
```

which fails to load with `SyntaxError: Function statements require a function name`. (`({ count } = obj);` is fine because the statement already starts with a parenthesis.)

2. Assignments in `for...of` / `for...in` heads are not reported with `exports(...)`, so importers keep the old value:

```js
// m.js
export let current, key;
export function run() {
  for (current of ['a', 'b']);
  for (key in { k: 1 });
}

// main.js
import { current, key, run } from './m.js';
run();
console.log(current, key);
```

`node main.js` prints `b k`. With `rollup main.js -f system --preserveModules -d out`, `m.js` keeps the loops unchanged:

```js
let current, key; exports({ current: current, key: key });
function run() {
  for (current of ['a', 'b']);
  for (key in { k: 1 });
}
```

and loading `out/main.js` with SystemJS 6.15.1 prints `undefined undefined`. The `cjs` and `es` outputs print `b k`.

Found with a differential-testing tool; the report was drafted with AI assistance and reviewed and edited by the reporter.

Note from the maintainers: the same applies when a `for...of` / `for...in` head declares the exported binding with `var` (for example `export var current; for (var current of ['a', 'b']) { ... }`): the `system` output must parse and the export must be updated for every value the loop assigns.
