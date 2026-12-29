# RustyRig Packaging Kit (rrpk)

Build and install RustyRig without memorizing packaging commands.

## Quick start

Clone the toolkit (requires **Git**, **Bash**, and an interactive terminal):

```sh
git clone https://github.com/PripyatAutomations/rrpk.git
cd rrpk
./toolkit install
```

Keep the **rrpk toolkit itself on master**. To build the prerelease, select
`v1.2.1-pre` as the **source collection** in menuconfig; do not switch
the rrpk checkout to that branch. If you already did, run
`git switch master` before restarting setup.

The installer guides you through **component selection → source checkout → dependency review → build and installation**. You choose the source collection, client/server features, and optional plug-ins. Dependencies and the final build/install require your approval. The package manager requests elevated privileges only when necessary.

A new server is configured through its debconf identity and service prompts before activation. If you stop partway through, run `./toolkit install` again.

**Do not use `sudo ./toolkit install`.** Run as your normal user; the toolkit handles privileged package operations separately.

## Useful commands

| Command | Purpose |
| --- | --- |
| `./toolkit install` | Guided setup or resume |
| `./toolkit menuconfig` | Change selected components or sources |
| `./toolkit config-show` | Show saved choices |
| `./toolkit plan` | Preview the selected build |
| `./toolkit deps-list` | Preview build dependencies |
| `./toolkit build` | Build/install the saved selection |
| `./toolkit build -j4` | Override compiler jobs |
| `./toolkit update` | Update selected checkouts |
| `./toolkit collection status` | Show source revisions |
| `./toolkit --help` | All advanced commands |

**Testers:** Choose the `v1.2.1-pre` source collection in menuconfig. You can also build that collection after setup with `./toolkit -c v1.2.1-pre -j4`.

Package installers: Debian/Devuan (**DEB**), Fedora (**RPM**) and macOS (**Homebrew**). Other platforms and optional features may be experimental.

[User installation handbook](https://github.com/PripyatAutomations/rustyrig-doc/blob/main/handbook/01-getting-started.md) · [Packaging internals](packaging/README.md) · [Maintainer notes](doc/)
