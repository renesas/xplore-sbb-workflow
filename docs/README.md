# SBB Repository Validation and GitHub Pages

This guide explains how contributors use the shared workflows in [`renesas/xplore-sbb-workflow`](https://github.com/renesas/xplore-sbb-workflow) from an individual SBB repository, such as `renesas/i2c-poll-mode-test`.

The SBB repository owns its content and documentation review. The central repository owns the reusable validation and documentation-build implementation. **Validation does not submit or merge an SBB into Xplore.**

## 1. What the workflows do

| SBB workflow | Central reusable workflow | Purpose |
| --- | --- | --- |
| `.github/workflows/repo-validate.yml` | `.github/workflows/validate-sbb.yml` | Validate an SBB directory before submission, or on PR/push. |
| `.github/workflows/convert-doc-publish-github-io.yml` | `.github/workflows/build-deploy-github-page.yml` | Build a single documentation homepage and deploy it to the **SBB repository's** GitHub Pages site. |

Both SBB workflows call `renesas/xplore-sbb-workflow` using `jobs.<job_id>.uses`; they do not copy the central validation script or documentation builder.

## 2. One-time setup in the SBB repository

1. Create `.github/workflows/` on the default branch (normally `main`).
2. Add the two **caller** files in the `example` directory in this repo, using these exact names:
   - `repo-validate.yml` (the updated SBB validation caller)
   - `convert-doc-publish-github-io.yml` (the SBB Pages caller with `source_ref`)
3. Confirm each caller references the corresponding central reusable workflow at `renesas/xplore-sbb-workflow/.github/workflows/<name>.yml@main`.
4. Under **Settings → Actions → General**, allow the repository to use the required reusable workflows/actions. If the central repository is private, its **Settings → Actions → General → Access** must allow access from the SBB repository, and the central checkout steps need suitable read credentials.
5. Keep the caller workflows on the default branch to expose **Actions → Run workflow**.

The validation caller should grant `contents: read`. The Pages caller must grant `contents: read`, `pages: write`, and `id-token: write` because the called workflow cannot elevate permissions beyond the caller.

> **Central repository prerequisite:** The validation script must exist at `.github/scripts/validate-sbb-directory.sh` in `renesas/xplore-sbb-workflow`. The Pages stylesheet must exist at `docs/xplore-doc-style.css` there. These are paths expected by the current central workflows.

## 3. Validate an SBB repository

### Automatic validation

The SBB `repo-validate.yml` runs on:
- Pull requests.
- Pushes to `main`.

The workflow checks out the triggering SBB commit, checks out the central validation tools, and runs the shared `validate-sbb-directory.sh` against `.` (the SBB repository root). Inspect the job logs for PASS/FAIL and any missing files or invalid metadata. A failed script exits nonzero and fails the job.

### Manual validation of a branch or commit

1. Open the **SBB repository → Actions → 🛡️ Validate Repository**.
2. Click **Run workflow**. Select the workflow branch in GitHub's built-in branch selector.
3. Optionally enter:
   - **`branch`**: SBB branch name, e.g. `feature/update-metadata`.
   - **`commit_sha`**: Full commit SHA to validate, e.g. a 40-character Git SHA-1.
4. Click **Run workflow**, open the new run, and inspect **Validate SBB directory**.

Selection precedence:

| `commit_sha` | `branch` | SBB content validated |
| --- | --- | --- |
| Set | Any | Exact commit SHA (highest priority). |
| Blank | Set | Tip of that branch when checked out. |
| Blank | Blank | Triggering commit (`github.sha`). |

**Note:** The manual Run workflow branch selector controls which version of the *caller workflow* starts. The `branch`/`commit_sha` inputs control which SBB content is checked out for validation. On pull requests, the default `github.sha` may represent GitHub's PR merge commit rather than the PR head.

Validation uses the central workflow version referenced by `@main`, independently of the selected SBB commit.

## 4. Prepare documentation for GitHub Pages

Add a Markdown homepage under `docs/` or `doc/`. Nested paths are supported:

```text
my-sbb/
├── .github/workflows/
│   ├── repo-validate.yml
│   └── convert-doc-publish-github-io.yml
└── docs/
    ├── README.md
    └── images/
        └── wiring.png
```

The builder:
- Finds the only `.md`/`.markdown` file under `docs/` and `doc/`, **or** uses the specified `homepage_md` input if there are several.
- Converts the selected Markdown into the site's `index.html` using Jekyll.
- Copies non-Markdown assets from the selected `docs/` or `doc/` root, preserving subdirectories.
- Uses the **shared stylesheet** from `renesas/xplore-sbb-workflow/docs/xplore-doc-style.css`; no local copy is required.
- Verifies the generated homepage, stylesheet, copied assets, and local image references before deployment.

Only the selected Markdown becomes a published HTML page. Links to other local Markdown documents are not automatically converted to HTML. Prefer anchors, published URLs, or consolidate the content into the homepage.

### Example Markdown image

If `docs/README.md` contains:

```markdown
![Wiring diagram](images/wiring.png)
```

Keep the image at `docs/images/wiring.png`. The builder copies it to the deployed site.

## 5. Enable GitHub Pages in the SBB repository

1. Open the **SBB repository → Settings → Pages**.
2. Under **Build and deployment**, set **Source** to **GitHub Actions** (not "Deploy from a branch").
3. Save the setting if prompted.
4. Under **Settings → Actions → General**, ensure Actions and reusable workflows are permitted.
5. If your organization uses an environment protection policy for `github-pages`, ensure the deployment satisfies it. The central deployment job uses the `github-pages` environment.
6. Run the Pages workflow once; then check **Settings → Pages** for the published site URL.

The typical project Pages URL is `https://renesas.github.io/<sbb-repo>/`, subject to the repository and organization's Pages configuration.

## 6. Build and deploy documentation

### Automatic deployment

A push to `main` starts the Pages caller when files under `docs/**`, `doc/**`, or `.github/workflows/convert-doc-publish-github-io.yml` change. The triggering commit is used as the source. If multiple Markdown files exist, the current caller needs a configured homepage selection for unattended runs; otherwise the build fails with an explicit error.

### Manual deployment of a branch or SHA

1. Open **SBB repository → Actions → 🌐 Build and Deploy GitHub Page**.
2. Click **Run workflow**.
3. Optionally enter:
   - **`source_ref`**: Branch name such as `feature/docs-review`, or a full commit SHA. Leave blank for the triggering commit.
   - **`homepage_md`**: Path such as `docs/README.md` (required when there is more than one Markdown file).
4. Run the workflow.
5. Check the **build** job for homepage, CSS, and asset validation; check **deploy** for the published Pages URL.

| `source_ref` | Published documentation source |
| --- | --- |
| Blank | Workflow's triggering commit (`github.sha`). |
| `main` | Current `main` branch tip at checkout time. |
| `feature/docs-review` | Current tip of that feature branch. |
| Full commit SHA | Exact commit. |

**Publishing caution:** A manual run can deploy content from a feature branch or an older commit to the **live** Pages site, replacing its current contents. It is not a separate preview environment. Contributors should review the selected documentation before deploying. If only approved content may go live, restrict the `github-pages` environment or caller workflow to approved branches.

## 7. Troubleshooting

| Symptom | Check |
| --- | --- |
| **Run workflow** button missing | Caller workflow is present on the default branch and has `workflow_dispatch`. |
| Reusable workflow not found / access denied | Correct `uses:` path and ref; central repo Actions access settings. |
| `.validation-tools/.../validate-sbb-directory.sh: No such file` | Central checkout succeeded and the script exists at `.github/scripts/validate-sbb-directory.sh` on the central ref. |
| CSS missing | `renesas/xplore-sbb-workflow/docs/xplore-doc-style.css` exists, is nonempty, and central checkout has read access. |
| More than one Markdown file | Set `homepage_md` to an explicit file path. |
| Broken image / missing asset | Check case-sensitive paths and image locations under the chosen `docs/` or `doc/` root. |
| Pages deployment permission failure | Pages Source = GitHub Actions; caller permissions include `pages: write` and `id-token: write`; inspect environment policies. |
| Wrong content deployed | Inspect `source_ref`, the triggering SHA, and the checked-out revision in the build logs. |

## 8. Contributor checklist

- [ ] SBB validation passes on the exact intended branch or commit.
- [ ] Required SBB files and metadata are committed.
- [ ] Documentation homepage and images are committed under `docs/` or `doc/`.
- [ ] Contributors have reviewed the content to be published.
- [ ] GitHub Pages Source is set to **GitHub Actions**.
- [ ] Pages build and deploy jobs succeed; published page and images load.
- [ ] Submit the intended SBB commit SHA to Xplore using the separate submission/update process when ready.

## 9. Maintenance notes

- Update shared logic only in `renesas/xplore-sbb-workflow`; SBB callers remain small.
- `@main` on the reusable workflow and central stylesheet checkout tracks the latest central implementation. For reproducibility, pin the shared workflow and stylesheet checkout to a coordinated release tag or commit SHA.
- Keep the SBB content reference (`branch`, `commit_sha`, or `source_ref`) separate from the central workflow version.
- The two workflows are independent: successful Pages deployment does **not** imply successful SBB validation or approval for Xplore inclusion.

