# Are We SHA-256 Yet?

This repository collects the support status of SHA-256 object hashes in the Git ecosystem, which is set to become the default for repositories created in Git 3.0.

https://github.com/qnighy/are-we-sha256-yet
https://gitlab.com/qnighy/are-we-sha256-yet

# What is Git's SHA-256 Support?

Git uses a model that links information in a DAG (Directed Acyclic Graph) structure using **hash functions** to efficiently and distributedly manage large data structures. In particular, hashes related to commit objects are called **commit hashes** and form the core of Git operations.

Since Git's inception, SHA-1 has been used as this hash function. However, due to the declining collision resistance of SHA-1, efforts have been underway to enable changing the repository's hash function to SHA-256. In the upcoming **Git 3.0**, newly created repositories are [**expected to use SHA-256**](https://git-scm.com/docs/BreakingChanges) as the hash function. (Information as of November 2025)

However, in reality, many existing ecosystems are likely dependent on the hash function being SHA-1. Therefore, this repository attempts to summarize the ecosystem's support status.

# Support Status Summary

There are currently two important blockers to widespread adoption of SHA-256 repositories:

- libgit2. Many Git-related software use the C library, rather than `libgit.a` provided by the official Git implementation. libgit2's SHA-256 support is still feature-flagged behind `EXPERIMENTAL_SHA256` in the stable 1.9.x releases; it is enabled by default in the v2.0.0-rc.1 pre-release (October 2026), but most libgit2-based bindings would need to wait for a stable v2.0 release.
- GitHub. SHA-256 repositories have been in public preview since December 2026: new repositories can be created as SHA-256, but the feature is still a preview, and existing repositories cannot be converted. We don't need to explain how important it is.

# Softwares by Category

## Category: Core Git Implementations

|Software|Status|
|---|---|
|[Dulwich](./categories/core/dulwich.md)|A: ✅ Support has been officially declared|
|[git9](./categories/core/git9.md)|D: ❌ Appears to be unsupported|
|[gitoxide](./categories/core/gitoxide.md)|C: 🟡 Appears to be partially supported or feature-flagged|
|[go-git](./categories/core/go-git.md)|C: 🟡 Appears to be partially supported or feature-flagged|
|[isomorphic-git](./categories/core/isomorphic-git.md)|D: ❌ Appears to be unsupported|
|[JGit](./categories/core/jgit.md)|D: ❌ Appears to be unsupported|
|[libgit](./categories/core/libgit.md)|A: ✅ Support has been officially declared|
|[libgit2](./categories/core/libgit2.md)|C: 🟡 Appears to be partially supported or feature-flagged|

## Category: Git Bindings

|Software|Status|
|---|---|
|[git2-rs](./categories/bindings/git2-rs.md)|C: 🟡 Appears to be partially supported or feature-flagged|
|[git2go](./categories/bindings/git2go.md)|C: 🟡 Appears to be partially supported or feature-flagged|
|[GitPython](./categories/bindings/gitpython.md)|C: 🟡 Appears to be partially supported or feature-flagged|
|[LibGit2Sharp](./categories/bindings/libgit2sharp.md)|D: ❌ Appears to be unsupported|
|[NodeGit](./categories/bindings/nodegit.md)|D: ❌ Appears to be unsupported|
|[ObjectiveGit](./categories/bindings/objectivegit.md)|C: 🟡 Appears to be partially supported or feature-flagged|
|[pygit2](./categories/bindings/pygit2.md)|C: 🟡 Appears to be partially supported or feature-flagged|
|[Rugged](./categories/bindings/rugged.md)|C: 🟡 Appears to be partially supported or feature-flagged|

## Category: Standalone Git Frontends

|Software|Status|
|---|---|
|[Fork](./categories/frontends/fork.md)|D: ❌ Appears to be unsupported|
|[Git (CLI)](./categories/frontends/git.md)|A: ✅ Support has been officially declared|
|[Git Cola](./categories/frontends/git-cola.md)|U: 🔍 Unknown status|
|[Git Extensions](./categories/frontends/git-extensions.md)|D: ❌ Appears to be unsupported|
|[GitAhead](./categories/frontends/gitahead.md)|C: 🟡 Appears to be partially supported or feature-flagged|
|[GitKraken](./categories/frontends/gitkraken.md)|U: 🔍 Unknown status|
|[LazyGit](./categories/frontends/lazygit.md)|C: 🟡 Appears to be partially supported or feature-flagged|
|[SmartGit](./categories/frontends/smartgit.md)|A: ✅ Support has been officially declared|
|[SourceTree](./categories/frontends/sourcetree.md)|B: 🟢 Appears to be supported|
|[Sublime Merge](./categories/frontends/sublime-merge.md)|A: ✅ Support has been officially declared|
|[TortoiseGit](./categories/frontends/tortoisegit.md)|D: ❌ Appears to be unsupported|
|[Tower](./categories/frontends/tower.md)|U: 🔍 Unknown status|
|[Ungit](./categories/frontends/ungit.md)|U: 🔍 Unknown status|

## Category: Editor Git Interfaces

|Software|Status|
|---|---|
|[Android Studio Git](./categories/editors/android-studio.md)|U: 🔍 Unknown status|
|[Atom GitHub package](./categories/editors/atom.md)|U: 🔍 Unknown status|
|[Eclipse EGit](./categories/editors/egit.md)|D: ❌ Appears to be unsupported|
|[GitLens](./categories/editors/gitlens.md)|U: 🔍 Unknown status|
|[IntelliJ IDEA Git](./categories/editors/intellij.md)|C: 🟡 Appears to be partially supported or feature-flagged|
|[Magit](./categories/editors/magit.md)|B: 🟢 Appears to be supported|
|[vim-fugitive](./categories/editors/vim-fugitive.md)|U: 🔍 Unknown status|
|[VS Code Git integration](./categories/editors/vscode.md)|D: ❌ Appears to be unsupported|
|[Xcode Source Control](./categories/editors/xcode.md)|U: 🔍 Unknown status|

## Category: Packaging/Dependency Management Softwares

|Software|Status|
|---|---|
|[Bundler](./categories/packaging/bundler.md)|B: 🟢 Appears to be supported|
|[Cargo](./categories/packaging/cargo.md)|D: ❌ Appears to be unsupported|
|[Composer](./categories/packaging/composer.md)|U: 🔍 Unknown status|
|[npm CLI](./categories/packaging/npm.md)|B: 🟢 Appears to be supported|
|[pip](./categories/packaging/pip.md)|U: 🔍 Unknown status|
|[pnpm](./categories/packaging/pnpm.md)|D: ❌ Appears to be unsupported|
|[Poetry](./categories/packaging/poetry.md)|U: 🔍 Unknown status|
|[Swift Package Manager](./categories/packaging/swift-package-manager.md)|U: 🔍 Unknown status|
|[uv](./categories/packaging/uv.md)|D: ❌ Appears to be unsupported|
|[Yarn](./categories/packaging/yarn.md)|D: ❌ Appears to be unsupported|

## Category: Git-Aware Local Tools

|Software|Status|
|---|---|
|[Changesets](./categories/local-tools/changesets.md)|U: 🔍 Unknown status|
|[gitlint](./categories/local-tools/gitlint.md)|U: 🔍 Unknown status|
|[Husky](./categories/local-tools/husky.md)|U: 🔍 Unknown status|
|[lefthook](./categories/local-tools/lefthook.md)|B: 🟢 Appears to be supported|
|[lint-staged](./categories/local-tools/lint-staged.md)|U: 🔍 Unknown status|
|[pre-commit](./categories/local-tools/pre-commit.md)|C: 🟡 Appears to be partially supported or feature-flagged|
|[release-it](./categories/local-tools/release-it.md)|U: 🔍 Unknown status|
|[semantic-release](./categories/local-tools/semantic-release.md)|U: 🔍 Unknown status|

## Category: Git Hosting Softwares

|Software|Status|
|---|---|
|[Gitea](./categories/hosting-softwares/gitea.md)|C: 🟡 Appears to be partially supported or feature-flagged|
|[GitBucket](./categories/hosting-softwares/gitbucket.md)|U: 🔍 Unknown status|
|[GitLab Community Edition](./categories/hosting-softwares/gitlab-ce.md)|C: 🟡 Appears to be partially supported or feature-flagged|
|[Gogs](./categories/hosting-softwares/gogs.md)|D: ❌ Appears to be unsupported|
|[Kallithea](./categories/hosting-softwares/kallithea.md)|U: 🔍 Unknown status|
|[Pagure](./categories/hosting-softwares/pagure.md)|U: 🔍 Unknown status|
|[Phorge](./categories/hosting-softwares/phorge.md)|U: 🔍 Unknown status|
|[RhodeCode](./categories/hosting-softwares/rhodecode.md)|U: 🔍 Unknown status|

## Category: Git Hosting Services

|Software|Status|
|---|---|
|[AWS CodeCommit](./categories/hosting-services/aws-codecommit.md)|U: 🔍 Unknown status|
|[Azure DevOps Repos](./categories/hosting-services/azure-devops-repos.md)|U: 🔍 Unknown status|
|[Bitbucket Cloud](./categories/hosting-services/bitbucket-cloud.md)|D: ❌ Appears to be unsupported|
|[Codeberg](./categories/hosting-services/codeberg.md)|C: 🟡 Appears to be partially supported or feature-flagged|
|[GitHub](./categories/hosting-services/github.md)|C: 🟡 Appears to be partially supported or feature-flagged|
|[GitLab.com](./categories/hosting-services/gitlab-com.md)|C: 🟡 Appears to be partially supported or feature-flagged|
|[Google Source Repositories](./categories/hosting-services/google-source-repositories.md)|U: 🔍 Unknown status|
|[SourceHut](./categories/hosting-services/sourcehut.md)|U: 🔍 Unknown status|

## Category: CI/CD Services

|Software|Status|
|---|---|
|[Argo CD](./categories/ci/argo-cd.md)|D: ❌ Appears to be unsupported|

# FAQ

## How can we switch to SHA-256 repositories?

As of Git 2.52.0, you can create a SHA-256 repository using `git init --object-format=sha256`. You can configure the default using [`init.defaultObjectFormat`](https://git-scm.com/docs/git-init?utm_source=chatgpt.com#Documentation/git-init.txt-initdefaultObjectFormat).

For existing repositories, see [Migrating Git repos to SHA-256](Migrating Git repos to SHA-256 — Exa's Corner). It creates an entirely new repository, which is not compatible at the moment with the original SHA-1 repository at all.

## Should I switch to SHA-256 repositories?

I won't give a definitive recommendation here. However:

- There is currently no working compatibility layer between SHA-1 and SHA-256 repositories, although [extensions.compatObjectFormat](https://git-scm.com/docs/git-config#Documentation/git-config.txt-compatObjectFormat) suggests that such a layer is under development.
- Many Git-related tools and services may not yet support SHA-256 repositories, which could lead to workflow disruptions.
- Git also [implements SHA-1 collision detection mechanisms](https://github.com/git/git/commit/e6b07da2780f349c29809bd75d3eca6ad3c35d19).
- Nevertheless, Git 3.0 is expected to default to SHA-256 for new repositories.

## Why does SHA-256 affect so many Git-related softwares?

Mostly because SHA-256 hashes are longer than SHA-1 hashes, I suppose. Of course it's not the only reason: the core software must implement all the necessary changes to the format and the protocols, and additionally provide configuration points for repository initialization.
