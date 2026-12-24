# Installing this build

This is an unofficial fork of [OpenDoas](https://github.com/Duncaen/OpenDoas).
If your distribution packages `doas`, that package is the safer choice.

**Requirements:** Linux with glibc 2.34 or newer and Linux-PAM (`libpam.so.0`).
It does not run on musl systems such as Alpine.

`doas` runs as root (setuid), so a wrong PAM or `doas.conf` setup can let
others become root. **Keep a root shell open until you have tested it.**

1. From the extracted directory, as root:

   ```sh
   install -o root -g root -m 4755 doas /usr/local/bin/doas
   install -D -m 644 doas.1 /usr/local/share/man/man1/doas.1
   install -D -m 644 doas.conf.5 /usr/local/share/man/man5/doas.conf.5
   ```

2. Create `/etc/pam.d/doas`. No file is shipped because the right contents
   depend on your distribution; its own `/etc/pam.d/sudo` is a good starting
   point. Without this file PAM uses `/etc/pam.d/other`.

3. Create `/etc/doas.conf` (see `man doas.conf`), for example:

   ```
   permit :wheel
   ```

   Then: `chown root:root /etc/doas.conf && chmod 0400 /etc/doas.conf`

4. As a normal user, check that `doas id` accepts your password **and rejects
   a wrong one**.

To be asked for your password only once every 5 minutes per terminal, like
`sudo`, use `permit persist :wheel` instead. `doas -L` forgets the login early.
Support for this is off by default upstream, which considers it "new and
potentially dangerous"; it does nothing unless a rule says `persist`.
