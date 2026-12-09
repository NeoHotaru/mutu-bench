// Hidden regression tests for kustomize issue #4845 (mutu-bench track U).
//
// A string value that the input writes in quotes (for example `key: "${placeholder}"`) comes out of
// the build without them, so a later textual substitution (envsubst, sed) turns it into a number or a
// boolean. No exact output text is compared: each test substitutes the placeholders in the build
// output, parses the result the way kubectl does (sigs.k8s.io/yaml) and compares the value with the
// oracle, which is the same substitution done on the input files before the build (the path that
// already works, see the issue thread). The oracle always yields a string.

package krusty_test

import (
	"fmt"
	"reflect"
	"sort"
	"strings"
	"testing"

	"sigs.k8s.io/kustomize/api/krusty"
	"sigs.k8s.io/kustomize/kyaml/filesys"
	"sigs.k8s.io/yaml"
)

type check4845 struct {
	kind string
	path []interface{} // map keys (string) and list indexes (int)
	want string        // the substituted string value
}

func build4845(t *testing.T, files map[string]string) string {
	t.Helper()
	fSys := filesys.MakeFsInMemory()
	names := make([]string, 0, len(files))
	for name := range files {
		names = append(names, name)
	}
	sort.Strings(names)
	for _, name := range names {
		if err := fSys.WriteFile("/app/"+name, []byte(files[name])); err != nil {
			t.Fatalf("write %s: %v", name, err)
		}
	}
	m, err := krusty.MakeKustomizer(krusty.MakeDefaultOptions()).Run(fSys, "/app")
	if err != nil {
		t.Fatalf("build failed: %v", err)
	}
	out, err := m.AsYaml()
	if err != nil {
		t.Fatalf("AsYaml failed: %v", err)
	}
	return string(out)
}

func subst4845(s string, vars map[string]string) string {
	keys := make([]string, 0, len(vars))
	for k := range vars {
		keys = append(keys, k)
	}
	sort.Strings(keys)
	for _, k := range keys {
		s = strings.ReplaceAll(s, k, vars[k])
	}
	return s
}

func lookup4845(t *testing.T, stream, kind string, path []interface{}) interface{} {
	t.Helper()
	for _, doc := range strings.Split("\n"+stream, "\n---\n") {
		if strings.TrimSpace(doc) == "" {
			continue
		}
		var obj map[string]interface{}
		if err := yaml.Unmarshal([]byte(doc), &obj); err != nil {
			t.Fatalf("output does not parse: %v\n%s", err, doc)
		}
		if obj["kind"] != kind {
			continue
		}
		var cur interface{} = obj
		for _, p := range path {
			switch k := p.(type) {
			case string:
				m, ok := cur.(map[string]interface{})
				if !ok {
					t.Fatalf("%s: no map at %v in\n%s", kind, path, doc)
				}
				cur = m[k]
			case int:
				l, ok := cur.([]interface{})
				if !ok || k >= len(l) {
					t.Fatalf("%s: no list item at %v in\n%s", kind, path, doc)
				}
				cur = l[k]
			}
		}
		return cur
	}
	t.Fatalf("no %s in output:\n%s", kind, stream)
	return nil
}

func run4845(t *testing.T, files map[string]string, vars map[string]string, checks []check4845) {
	t.Helper()
	substitutedInput := map[string]string{}
	for name, content := range files {
		substitutedInput[name] = subst4845(content, vars)
	}
	oracle := build4845(t, substitutedInput)       // substitute, then build
	actual := subst4845(build4845(t, files), vars) // build, then substitute
	for _, c := range checks {
		exp := lookup4845(t, oracle, c.kind, c.path)
		if exp != c.want {
			t.Fatalf("oracle broken: %s %v = %#v, want string %q\n%s", c.kind, c.path, exp, c.want, oracle)
		}
		got := lookup4845(t, actual, c.kind, c.path)
		if !reflect.DeepEqual(got, exp) {
			t.Errorf("%s %v: build-then-substitute gives %s %#v, substitute-then-build gives string %q\nbuild output after substitution:\n%s",
				c.kind, c.path, fmt.Sprintf("%T", got), got, exp, actual)
		}
	}
}

// The files from the issue, unchanged.
func TestIssue4845Example(t *testing.T) {
	files := map[string]string{
		"config-map.yaml": `apiVersion: v1
kind: ConfigMap
metadata:
  name: example-config-map
data:
  key: "${placeholder}"
`,
		"kustomization.yaml": `apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
namespace: example
resources:
  - config-map.yaml
`,
	}
	// Without substitution the value is the placeholder string itself.
	if v := lookup4845(t, build4845(t, files), "ConfigMap", []interface{}{"data", "key"}); v != "${placeholder}" {
		t.Fatalf("data.key = %#v, want %q", v, "${placeholder}")
	}
	run4845(t, files, map[string]string{"${placeholder}": "12345"}, []check4845{
		{"ConfigMap", []interface{}{"data", "key"}, "12345"},
	})
}

// Single quotes instead of double quotes (the issue title: "double and/or single quotes").
func TestIssue4845SingleQuotes(t *testing.T) {
	files := map[string]string{
		"config-map.yaml": `apiVersion: v1
kind: ConfigMap
metadata:
  name: flags
data:
  enabled: '${FEATURE_ENABLED}'
`,
		"kustomization.yaml": `resources:
- config-map.yaml
`,
	}
	run4845(t, files, map[string]string{"${FEATURE_ENABLED}": "true"}, []check4845{
		{"ConfigMap", []interface{}{"data", "enabled"}, "true"},
	})
}

// Other string fields of a workload (annotation, env value, args item), with name prefix and label
// transformers in the build.
func TestIssue4845DeploymentFields(t *testing.T) {
	files := map[string]string{
		"deploy.yaml": `apiVersion: apps/v1
kind: Deployment
metadata:
  name: app
  annotations:
    commit: "${GIT_SHA}"
spec:
  selector:
    matchLabels:
      app: app
  template:
    metadata:
      labels:
        app: app
    spec:
      containers:
      - name: app
        image: nginx
        args: ["--port", "${PORT}"]
        env:
        - name: BUILD
          value: "${BUILD_ID}"
`,
		"kustomization.yaml": `namePrefix: dev-
labels:
- pairs:
    team: platform
resources:
- deploy.yaml
`,
	}
	run4845(t, files, map[string]string{"${GIT_SHA}": "1234567", "${PORT}": "8080", "${BUILD_ID}": "42"}, []check4845{
		{"Deployment", []interface{}{"metadata", "annotations", "commit"}, "1234567"},
		{"Deployment", []interface{}{"spec", "template", "spec", "containers", 0, "args", 1}, "8080"},
		{"Deployment", []interface{}{"spec", "template", "spec", "containers", 0, "env", 0, "value"}, "42"},
	})
}

// The quoted value arrives through a strategic merge patch.
func TestIssue4845PatchValue(t *testing.T) {
	files := map[string]string{
		"config-map.yaml": `apiVersion: v1
kind: ConfigMap
metadata:
  name: settings
data:
  mode: fast
`,
		"kustomization.yaml": `resources:
- config-map.yaml
patches:
- patch: |-
    apiVersion: v1
    kind: ConfigMap
    metadata:
      name: settings
    data:
      ratio: "${RATIO}"
`,
	}
	run4845(t, files, map[string]string{"${RATIO}": "3.5"}, []check4845{
		{"ConfigMap", []interface{}{"data", "ratio"}, "3.5"},
	})
}

// The quoted value is copied by a replacement into an annotation of another resource.
func TestIssue4845Replacement(t *testing.T) {
	files := map[string]string{
		"resources.yaml": `apiVersion: v1
kind: ConfigMap
metadata:
  name: source
data:
  sha: "${GIT_SHA}"
---
apiVersion: v1
kind: Service
metadata:
  name: web
  annotations:
    commit: unset
spec:
  ports:
  - port: 80
`,
		"kustomization.yaml": `resources:
- resources.yaml
replacements:
- source:
    kind: ConfigMap
    name: source
    fieldPath: data.sha
  targets:
  - select:
      kind: Service
    fieldPaths:
    - metadata.annotations.commit
`,
	}
	run4845(t, files, map[string]string{"${GIT_SHA}": "1234567"}, []check4845{
		{"ConfigMap", []interface{}{"data", "sha"}, "1234567"},
		{"Service", []interface{}{"metadata", "annotations", "commit"}, "1234567"},
	})
}

// A placeholder that is a plain word, replaced later with sed (no "${...}" syntax).
func TestIssue4845PlainWordPlaceholder(t *testing.T) {
	files := map[string]string{
		"resources.yaml": `apiVersion: v1
kind: ConfigMap
metadata:
  name: release
data:
  build: "BUILD_NUMBER_PLACEHOLDER"
---
apiVersion: v1
kind: Secret
metadata:
  name: db
type: Opaque
stringData:
  port: "DB_PORT_PLACEHOLDER"
`,
		"kustomization.yaml": `namespace: prod
resources:
- resources.yaml
`,
	}
	run4845(t, files, map[string]string{"BUILD_NUMBER_PLACEHOLDER": "42", "DB_PORT_PLACEHOLDER": "5432"}, []check4845{
		{"ConfigMap", []interface{}{"data", "build"}, "42"},
		{"Secret", []interface{}{"stringData", "port"}, "5432"},
	})
}
