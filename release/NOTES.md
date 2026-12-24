Unofficial build of [OpenDoas](https://github.com/Duncaen/OpenDoas) from this fork.

## Changes from upstream master

- Ask for the password up to 3 times before giving up
  ([upstream PR #123](https://github.com/Duncaen/OpenDoas/pull/123)). With PAM,
  only rejected passwords are retried, not failures such as a missing tty.
- Include the empty-`argv` fix from upstream v6.8.2, which is not in upstream's
  master branch.
- Build with `persist` support (`--with-timestamp`), which upstream leaves off by
  default. It does nothing unless a rule in `doas.conf` says `persist`.

## Install

Prebuilt for x86_64 and aarch64 Linux with glibc 2.34+ and PAM. **You must set up
PAM and `doas.conf` yourself**: follow `INSTALL.md` in the tarball.

Check your download with `sha256sum -c --ignore-missing SHA256SUMS`.
