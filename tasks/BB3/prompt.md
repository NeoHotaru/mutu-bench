The following three bugs were reported against the repository in `/work` (the Babel monorepo). Fix all three of them.
Your work is checked with hidden regression tests for each problem (they compile small programs with the
plugins named below and check how the compiled code behaves when it runs), together with the repository's
existing tests. Exact output text is not compared, so expected-output fixtures (`output.js`) may be regenerated
where your change alters the generated code.

---

## Problem 1: Missing capturing of `for` loop variable in test/update locations

### How are you using Babel?

Programmatic API (`babel.transform`, `babel.parse`)

### Input code

```js
var f = []; for (let i = 0; f.push(() => i), i < 1; i++); console.log(f[0]());
```

```js
var f = []; for (let i = 0; i < 2; f.push(() => i), i++); console.log(f[0]());
```

### Configuration

Transpile `let` to `var`

### Current and expected behavior

Closures created in the loop's test or update expression should capture the per-iteration binding of `i`,
exactly as when the code runs natively. Natively the first snippet logs `0` and the second logs `1` (the
update expression runs in the next iteration's copy of `i`, so the closure sees the incremented value). After
Babel, every closure shares one binding: the first snippet logs `1` and the second logs `2`.

### Additional context

This is similar to an earlier fix, which made this case work:
```js
for (let i = 0, f = () => i; i++ < 1; ) console.log(f());
```

---

## Problem 2: Spread-call lowering checks a nullish callee before evaluating arguments

> This issue was drafted with the help of LLMs (Claude and Codex); I reviewed it and verified the reproductions.

### How are you using Babel?

`@babel/core` Node API with `@babel/plugin-transform-spread`, without core-js or a polyfill plugin.

### Input code

```js
const events = [];
const method = null;
function argument() {
  events.push('argument');
  return [];
}
try {
  method(...argument());
} catch (error) {
  events.push(error.name);
}
console.log(events);
```

### Configuration

```js
{ babelrc: false, configFile: false, plugins: ['@babel/plugin-transform-spread'] }
```

### Current and expected behavior

Native evaluation logs `['argument', 'TypeError']`. Babel logs `['TypeError']`. The generated call is `method.apply(void 0, _toConsumableArray(argument()))`. Reading `.apply` from `null` throws before the argument expression runs. The same occurs for `undefined`. If the argument throws a RangeError, native evaluation exposes that RangeError; the transformed program still throws TypeError.

A member call behaves the same: with `const obj = { method: null }`, `obj.method(...argument())` throws before `argument()` runs.

### Environment and validation

A matrix of 24 cases was executed in independent VM contexts: nullish, falsy and truthy non-callables, a callable, ordinary versus spread calls, and normal versus throwing arguments. Four spread/nullish cases fail; the other 20 are controls.

### Standalone reproduction

Save the input above as `input.js` and this as `reproduce.mjs`:

```js
import { readFileSync } from 'node:fs';
import { transformSync } from '@babel/core';
import { runInNewContext } from 'node:vm';

const input = readFileSync('input.js', 'utf8');
const { code } = transformSync(input, {
  babelrc: false,
  configFile: false,
  assumptions: {},
  plugins: ['@babel/plugin-transform-spread']
});
runInNewContext(input, { console });
runInNewContext(code, { console });
```

`node reproduce.mjs` prints `[ 'argument', 'TypeError' ]` for the source and `[ 'TypeError' ]` for Babel's output.

---

## Problem 3: Logical assignment and `**=` evaluate a TypeScript-wrapped member target twice

> This issue was drafted with the help of LLMs (Claude and Codex); I reviewed it and verified the reproductions.

### How are you using Babel?

Programmatic API (`@babel/core`).

### Input code

`input.ts`:

```ts
var key = 0;
var obj = {};
obj[++key]! ||= 1;
console.log(key, JSON.stringify(obj));
```

### Configuration

Programmatic options, saved as `options.json`:

```json
{
  "filename": "input.ts",
  "babelrc": false,
  "configFile": false,
  "plugins": [
    "@babel/plugin-transform-typescript",
    "@babel/plugin-transform-logical-assignment-operators"
  ]
}
```

No presets, custom plugins, polyfills, or project configuration are involved. `@babel/preset-env` targeting `chrome 84` or `ie 11` together with `@babel/preset-typescript` produces the same output.

### Current and expected behavior

Expected, including when running the TypeScript input directly with Node's type stripping:

```text
1 {"1":1}
```

Actual after Babel:

```text
2 {"2":1}
```

The computed key should be evaluated once, and the assignment should write to the property whose value was read. Instead, Babel increments `key` again on the assignment branch and writes to a different property. The type-only `!` changes runtime behavior.

### Generated code

Complete output:

```js
var key = 0;
var obj = {};
obj[++key] || (obj[++key] = 1);
console.log(key, JSON.stringify(obj));
```

Removing only `!` from the input produces the correct output with the same configuration:

```js
var _key;
var key = 0;
var obj = {};
obj[_key = ++key] || (obj[_key] = 1);
console.log(key, JSON.stringify(obj));
```

### Reproduction steps

Save the input and configuration above. Save this as `transform.mjs`:

```js
import { readFileSync, writeFileSync } from 'node:fs';
import { transformSync } from '@babel/core';

const options = JSON.parse(readFileSync('options.json', 'utf8'));
const source = readFileSync(options.filename, 'utf8');
const { code } = transformSync(source, options);
writeFileSync('output.js', code + '\n');
```

Then:

```sh
node input.ts
node transform.mjs
node output.js
```

The first execution prints `1 {"1":1}`; the last prints `2 {"2":1}`.

### Additional context

- Reversing the two plugins in the configuration does not fix the output.
- Removing types in a separate `transformSync` call before lowering logical assignment produces the correct behavior.
- The same duplication occurs with `??=` and `&&=` when the assignment branch is taken. For `&&=`, initialize the first property with a truthy value.
- Wrapping the target with `as`, `satisfies` or an angle-bracket assertion also reproduces it, for example `(obj[++key] as number) ||= 1`.
- An effectful receiver is also evaluated twice: `getObject().x! ||= 1` calls `getObject()` twice when the property is initially absent.
- `@babel/plugin-transform-exponentiation-operator` has the same problem. With `var obj = { 1: 3, 2: 5 }`, `obj[++key]! **= 2` becomes `obj[++key] = Math.pow(obj[++key], 2)`: `key` is incremented twice, and `obj[1]` receives the square of `obj[2]`.
- Plain JavaScript targets and short-circuiting branches preserve one evaluation in the checked cases.
- Computed-key reuse for ordinary JavaScript member targets works; the reproduction here requires a TypeScript wrapper around the target.
