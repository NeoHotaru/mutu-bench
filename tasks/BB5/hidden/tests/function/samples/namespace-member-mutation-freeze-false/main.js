import * as ns from './dep.js';
import { mutable } from './dep.js';

assert.strictEqual(delete ns.mutable, true);
assert.strictEqual(mutable, 1);
