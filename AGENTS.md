# k8s-workshop

Curriculum and working source for a four-session, self-paced Docker + Kubernetes course,
taking a custom 3-tier app ("Clusterboard") from docker-compose on the learner's own
Ubuntu or WSL2 VM to a single-node k3s cluster on the same VM.

## Agent skills

### Issue tracker

Issues live in GitHub Issues for `Dbaker1298/k8s-workshop-v2`, via the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

The five canonical triage roles, each label string equal to its name, plus repo-specific labels for scope and area. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` and `docs/adr/` at the repo root. See `docs/agents/domain.md`.

## Quality gate

Every change passes `task lint` and `task test` before it is committed; CI runs both,
with each lint stage (`lint:go`, `lint:web`, `lint:infra`) as its own job. The Go rules
live in `.golangci.yml` and `scripts/go-*.sh`, Web's in `app/web/eslint.config.js` and
`tsconfig.json`, the rest in `scripts/lint-infra.sh`. Fix findings in the code rather
than suppressing them. Go tool versions are pinned by one module per tool under
`tools/`, and the container images (the non-Go linters, Seam 1's browser, and the k3s
API server `task validate` dry-runs the manifests against) by digest in
`tools/images/compose.yaml`; bump them there. `task hooks` installs the gitleaks pre-commit hook.

## Attribution

No AI attribution anywhere: no `Co-Authored-By` trailers or "Generated with" lines in
commit messages or pull requests, and no AI tool named as an author in docs or code
comments.
