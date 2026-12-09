The following bug was reported against kustomize (kubernetes-sigs/kustomize, the Kubernetes configuration customization tool), whose repository is checked out in `/work`. Below is the issue as it reads on the project's tracker on 2026-12-09: the report and every comment, in order. Each author is shown by role (maintainer, contributor, user) with a letter per person instead of a username, and @mentions of those authors use the same labels. The issue is still open. Fix the bug.

# Double quotes removed from strings

Labels: kind/bug, triage/accepted

**Reported by user A, the reporter, 2022-11-01**

**Describe the bug**
Running kustomize removes double and/or single quotes from strings.

If a value in a config map is a template placeholder and the actual application value is not yet known because the built resources are post-processed by another process, the quotes should not be removed. Removing them can lead to producing invalid config maps. For example if the value of the placeholder is a commit SHA which just happens to be all numeric then the value in the config map is interpreted as a number by Kubernetes and rejected with a validation error.
Values in config maps should always be quoted given that they can only be strings anyways.

**Files that can reproduce the issue**

config-map.yaml
```
apiVersion: v1
kind: ConfigMap
metadata:
  name: example-config-map
data:
  key: "${placeholder}"
```

kustomization.yaml

```
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
namespace: example
resources:
  - config-map.yaml
```

**Expected output**
```
apiVersion: v1
kind: ConfigMap
metadata:
  name: example-config-map
data:
  key: "${placeholder}"
```

**Actual output**
```
apiVersion: v1
kind: ConfigMap
metadata:
  name: example-config-map
data:
  key: ${placeholder}
```

**Kustomize version**

`{Version:kustomize/v4.5.7 GitCommit:56d82a8378dfc8dc3b3b1085e5a6e67b82966bd7 BuildDate:2022-08-02T16:35:54Z GoOs:darwin GoArch:arm64}`

**Platform**

MacOS M1 Monterey 12.6

---

**Comment by maintainer A, 2022-12-07**

This is highly related to https://github.com/kubernetes-sigs/kustomize/issues/4146, https://github.com/kubernetes-sigs/kustomize/issues/3412 and others where the root cause is a possibly-non-string value in what Kustomize theoretically could recognize as a string field. I believe the conclusion so far has been that the quotes are being stripped as superfluous by the YAML library we are using, so although we agree with the behaviour being undesirable, the universal fix isn't obvious or simple (e.g. should we try to force the style to be preserved, and how? or should we use schema knowledge to override after the fact, and where?).

/triage accepted

---

**Comment by user B, 2023-03-13**

@maintainer-A Any update on this please?

We have just hit this issue on the same version when reading config from an env file and then the value is then used to set some labels. 

Using kustomize v4.5.7

If we try wrap the value in double or single quotes to preserve the value as a string, we then get validation errors such as
```
Deployment.apps "service-name" is invalid: [metadata.labels: Invalid value: "'9079318'": a valid label must be an empty str
ing or consist of alphanumeric characters, '-', '_' or '.', and must start and end with an alphanumeric character (e.g. 'MyValue',  or 'my_value',  or '12345', regex used for validation is '(([A-Za-z0-9][-A-Za-z0-9_.]*)?[A-Za-z0-9])?'), spec.template.labels: Invalid value: "'9079318'": a valid label must be an empty string or consist of alphanumeric characters, '-', '_' or '.', and must start and end with an alphanumeric character (e.g. 'MyValue',  or 'my_value',  or '12345', regex used for validation is '(([A-Za-z0-9][-A-Za-z0-9_.]*)?[A-Za-z0-9])?')]  
 ```

Update 2023-03-14:
Tried the same config on the following versions and still experiencing the same behaviour:

1. v5.0.0
2. v4.5.5
3. v4.0.5

---

**Comment by user C, 2023-05-03**

Facing the same problem when setting `loadBalancerIP` for traefik which expects an IP address surrounded by double quotes.

---

**Comment by user C, 2023-06-09**

Any update on this?

---

**Comment by user D, 2023-07-10**

Also looks related to https://github.com/kubernetes-sigs/kustomize/issues/3485 - which was closed due to vars deprecation, but the quotes issue looks identical.

---

**Comment by user E, 2023-08-09**

This is still an issue. Tried kustomize build with kustomize version 5.0.0: 

```
configMapGenerator:
- behavior: merge
  literals:
  - ENVIRONMENT='${TEST}'
name: config
```

Turns into after kustomize build:

```
apiVersion: v1
data:
  ENVIRONMENT: ${TEST}
```
After that i do an envsubst and replace ${TEST} with 12345. The resulting YAML isnt possible to apply with kubectl due to conversion error: `cannot convert int64 to string` (because of ENVIRONMENT: 12345).
Escaping the value 12345 with multiple single quotes or backslahes makes kubectl apply work, but the multiple single quotes or backslash arent replaced (e.g. lead to ENVIRONMENT: `\'12345\'` in the new configmap)

---

**Comment by user E, 2023-08-09**

Solution: Using block scalar style as mentioned here with Kustomize v5.0.0 works:
https://github.com/kubernetes-sigs/kustomize/issues/4233#issuecomment-1009278304
https://stackoverflow.com/a/21699210/7746963

```
configMapGenerator:
- behavior: merge
  literals:
  - |
    ENVIRONMENT=${TEST}
name: config
```
Now building the Kustomization, subsitute ${TEST} with 12345 and applying it with kubectl results in the following ConfigMap:

```
apiVersion: v1
data:
ENVIRONMENT: |
    12345
```

You will have a linebreak at the end of the value (`>-` or `|-` doesnt help), but when deploying the application and checking the environment variables within the container of the pod with `env` the value is without linebreak and the application works as designed:

```
$ env | grep ENV
ENVIRONMENT=12345
ENVPATH=/dev
```

---

**Comment by user F, 2023-09-15**

The same problem exists in `replacements`. I need to take a string value and put it in an `annotation`, which fails because the value gets converted to an int.

---

**Comment by user G, 2023-09-26**

Do we have any solution to above issue as I still observe this behaviour of stripping away the double quotes ?

---

**Comment by user H, 2024-01-04**

Replacements seems conventionally useless if it breaks quoted numbers 😕

---

**Comment by user I, 2024-03-13**

Any news?

---

**Comment by user J, 2024-06-08**

It's quite annoying that the maintainers don't seem interested in addressing this issue. Dynamically replacing vars in the kustomize output, **outside of the "kustomize process"**, is a totally valid workflow.

A workaround is to use [yq](https://github.com/mikefarah/yq/#install) (the YAML equivalent to jq) to add back double quotes to values that are environment variables:

```sh
kubectl kustomize foobar > manifest.yaml
yq -i --unwrapScalar=false '(.. |= select(. == "$*") style="double")' manifest.yaml
```

You can then replace vars further down the pipeline, e.g. with envsubst:
```sh
kubectl kustomize foobar > manifest.yaml
yq -i --unwrapScalar=false '(.. |= select(. == "$*") style="double")' manifest.yaml
envsubst < manifest.yaml | kubectl apply -f -
```

or as a single pipeline:
```sh
kubectl kustomize foobar | yq --unwrapScalar=false '(.. |= select(. == "$*") style="double")' | envsubst | kubectl apply -f -
```

---

**Comment by user K, 2025-04-14**

This 2.5-year-old bug is preventing our integration of `kustomize` in pipelines that run thousands of times per day.  It also transitively affects our attempt to use Terraform with the `kbst/kustomization` provider.  

Our workaround, based on @user-J's solution is to munge the rendered kustomize yaml like:
```sh
yq -i 'with(.spec.template.spec.containers[].env[] | select(.value); .value style="double")' path/to/file.yaml
```
Notably, the `replacements` behavior is different for different resources when `create: true`, based on whether the target is being re-assigned (stays a string), or created (coerced to int).

It very much should not be the case that the TYPE of value is interpreted differently for different entries w/in the same file!  (Especially for a tool written in a strongly-typed language.)  It should be known purely by the `source`, w/o regard for the targets.

---

**Comment by user L, 2025-08-27**

If you can apply the substitution on the manifest text _before_ you input it to Kustomize then you're good. 

It is not that easy as Kustomize probably doesn't lend itself that well to such use-case. However, it may look something like this:

1. Make a temporary copy of your YAML manifest directory tree.
2. Apply substitutions on your temporary copy (using `sed`, `envsubst` or whatever)
3. Run `kustctl kustomize` on your temporary copy.
4. Delete temporary copy.

---

**Comment by user I, 2025-08-27**

Thanks, but no!
Kustomize was made to avoid hacks with sed and envsubst when working with YAML configurations.

---

**Comment by user M, 2026-01-20**

> Dynamically replacing vars in the kustomize output, outside of the "kustomize process", is a totally valid workflow.

Particularly since the `kustomize` project itself is vehemently opposed to any sort of value templating feature, thus making post-processing passes etc practically a necessity.

Use of preformatted blocks is a clever workaround but won't work for e.g. CLI argument parsing that doesn't expect newlines in the argument.

I wonder if the solution might be something like a `kustomize.io/types` annotation that defines path-expressions and forced types to associate with them.

The real problem here is arguably not `kustomize` but (a) the ambiguity of YAML and (b) the application of a _simple text processing_ substitution that's not YAML-aware on the results. When using something like `ytt` these problems will not arise. The trouble is that kustomize's inability to perform transforms or templating ops within string payloads (like text/yaml/json/ini/whatever configmap blobs) without insanely complex (IMO) facilities like kustomize functions means people usually land up falling back on a textual post-processing layer.

I found a workaround for this issue with `flux`'s postBuild substitutions (or `flux-envsubst`) here: https://github.com/fluxcd/flux2/discussions/1795#discussioncomment-15544905 . The same approach of protecting a yaml `!!str ` tag until post-processing may work for other systems too.

---

Fix the bug in `/work`. Your work is checked with hidden regression tests, together with the project's existing tests.
