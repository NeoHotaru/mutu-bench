The following feature was requested for k6, whose repository is checked out in `/work`. Implement it.

---

# Add `--scenario` to select scenarios in the script by name

Add a `--scenario` option that selects which named scenarios of the script run. It lets you run some of a script's
scenarios without changing the script or adding environment-variable plumbing. It takes a comma-separated list of
scenario names (`--scenario=ui,api`) and works with `k6 run`, `k6 cloud run`
(including `--local-execution`) and `k6 archive`.

## Expected behaviour

Given this script:

```javascript
import { check } from 'k6';
import { Counter } from 'k6/metrics';

const hits = new Counter('hits');

export const options = {
  scenarios: {
    ui: { executor: 'shared-iterations', vus: 1, iterations: 2, exec: 'ui' },
    api: { executor: 'per-vu-iterations', vus: 2, iterations: 1, exec: 'api' },
  },
  thresholds: {
    checks: ['rate==1'],
    'hits{scenario:api}': ['count>0'],
    'iterations{scenario:api}': ['count>0'],
  },
};

// These modes demonstrate different configurations using the same script.
if (__ENV.MODE === 'default') {
  options.scenarios.default = { executor: 'shared-iterations', vus: 1, iterations: 1 };
}
if (__ENV.MODE === 'no-scenarios') {
  delete options.scenarios;
  options.thresholds = { checks: ['rate==1'] };
}

export function ui() {
  check(true, { 'ui ran': Boolean });
  hits.add(1, { scenario: 'api' }); // A sample tag can differ from the scenario that ran.
  console.log('ran ui');
}

export function api() {
  check(true, { 'api ran': Boolean });
  hits.add(1);
  console.log('ran api');
}

export default function () {
  check(true, { 'default ran': Boolean });
  console.log('ran default');
}
```

The optional `MODE` branches let the commands below add a named `default` or remove all named scenarios.

### Select one scenario

The scenario keeps its configured executor and load:

```console
$ k6 run --scenario=ui script.js

     * ui: 2 iterations shared among 1 VUs
```

### Select multiple scenarios

```console
$ k6 run --scenario=ui,api script.js

     * api: 1 iterations for each of 2 VUs
     * ui: 2 iterations shared among 1 VUs
```

### Handle load shortcuts

CLI `--vus`, `--duration`, `--iterations`, and `--stage` conflict with selection because they can replace configured scenarios:

```console
$ k6 run --scenario=ui --vus=2 script.js
ERRO[0000] --scenario cannot be combined with --vus
```

Selection warns and ignores their top-level equivalents from the script, config files, or environment variables:

```console
$ K6_VUS=2 k6 run --scenario=ui script.js
WARN[0000] --scenario overrode vus in "environment" configuration

     * ui: 2 iterations shared among 1 VUs
```

Settings inside each selected scenario and other global options keep their usual behavior.

### Keep thresholds for the selected workload

Selection skips thresholds tagged for configured scenarios you didn't select and prints a warning. Global thresholds and filters without a `scenario` tag stay active, as do thresholds tagged for selected or unconfigured scenarios.

Selecting `ui` keeps the global checks threshold and skips the api-tagged ones:

```console
$ k6 run --scenario=ui script.js
WARN[0000] --scenario skipped thresholds for excluded scenarios: hits{scenario:api}; iterations{scenario:api}; these thresholds remain skipped even if another scenario emits matching tags

    checks
    ✓ 'rate==1' rate=100.00%
```

Selecting both scenarios keeps all three thresholds:

```console
$ k6 run --scenario=ui,api script.js

    checks
    ✓ 'rate==1' rate=100.00%

    hits{scenario:api}
    ✓ 'count>0' count=4

    iterations{scenario:api}
    ✓ 'count>0' count=2
```

`ui` emits `hits` tagged `scenario:api`, so skipping that threshold also skips an assertion on samples `ui` produced. Combining selection with `--once` uses the same threshold rule.

### Use selection across commands

```console
$ k6 run --scenario=ui script.js
$ k6 cloud run --scenario=ui script.js
$ k6 cloud run --local-execution --scenario=ui script.js
$ k6 archive --scenario=ui -O test.tar script.js
```

The archive keeps the selected scenarios with their effective settings and remaining thresholds:

```console
$ tar -xOf test.tar metadata.json | jq '.options | {scenarios: (.scenarios | keys), thresholds: (.thresholds | keys)}'
{
  "scenarios": [
    "ui"
  ],
  "thresholds": [
    "checks"
  ]
}
```

Replay uses that saved configuration without needing `--scenario` again or repeating the threshold-removal warning:

```console
$ k6 run test.tar

     * ui: 2 iterations shared among 1 VUs
```

### Select a default scenario

A default export alone does not define a named scenario:

```console
$ k6 run --scenario=default script.js
ERRO[0000] scenario "default" not found; available scenarios: api, ui
```

`MODE=default` adds an explicitly configured `scenarios.default`, which selection can pick:

```console
$ k6 run -e MODE=default --scenario=default script.js

     * default: 1 iterations shared among 1 VUs
```

`MODE=no-scenarios` removes the named scenarios and their tagged thresholds, leaving the global checks threshold. An ordinary run uses the default export:

```console
$ k6 run -e MODE=no-scenarios script.js

     * default: 1 iterations for each of 1 VUs
```

Selection still requires a configured name:

```console
$ k6 run -e MODE=no-scenarios --scenario=default script.js
ERRO[0000] scenario "default" not found; the script does not have any named scenario
```

### Invalid selections

A missing scenario reports the available names:

```console
$ k6 run --scenario=missing script.js
ERRO[0000] scenario "missing" not found; available scenarios: api, ui
```

An empty selection fails before execution:

```console
$ k6 run --scenario= script.js
ERRO[0000] --scenario requires at least one scenario name
```

## Composition with `--once`

`--scenario` picks the scenarios, then `--once` runs each selected scenario once.

### Bare `--once`

Its existing multi-scenario error remains unchanged:

```console
$ k6 run --once script.js
ERRO[0000] --once can run only with a single scenario, but got: api, ui
```

### Select one scenario and run it once

```console
$ k6 run --scenario=ui --once script.js

     * ui: 1 iterations shared among 1 VUs
```

### Select multiple scenarios and run each once

```console
$ k6 run --scenario=ui,api --once script.js

     * api: 1 iterations shared among 1 VUs
     * ui: 1 iterations shared among 1 VUs
```

### Select without changing the load

Without `--once`, the selected scenario keeps its original configuration:

```console
$ k6 run --scenario=ui script.js

     * ui: 2 iterations shared among 1 VUs
```

## Details the checks rely on

- `--scenario` drops the top-level load shortcuts (`vus`, `duration`, `iterations`, `stages`) from the lower
  configuration layers the same way `--once` already does: one warning per layer that sets any of them, in the
  layer order `config`, `script`, `environment`, listing the dropped options in the order `vus, duration,
  iterations, stages`, for example `--scenario overrode vus, duration, iterations, stages in "script" configuration`.
  A layer that sets `stages` at all (even `stages: []`) counts.
- The thresholds of excluded scenarios are still parsed and validated like every other threshold before they are
  skipped: an invalid one makes the run fail with the invalid-configuration exit code unless `--no-thresholds` is
  set. The skipped-thresholds warning is printed once, with the skipped names sorted and joined by `; `.
- Every error above is a configuration error: k6 exits with the invalid-configuration exit code
  (`exitcodes.InvalidConfig`, 104).

Your work is checked with hidden end-to-end tests of the k6 commands, and the existing tests must keep passing.
