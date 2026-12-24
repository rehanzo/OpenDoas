#!/bin/sh
# Exercise a doas binary against real PAM password logins.
# Creates users and overwrites /etc/doas.conf: disposable containers only.
# usage: release/test-login.sh PATH_TO_DOAS
set -eu

[ -f /.dockerenv ] || [ -f /run/.containerenv ] ||
	{ echo "refusing to run outside a container" >&2; exit 1; }

install -o root -g root -m 4755 "$1" /usr/local/bin/doas
useradd -m permitted
useradd -m persistent
useradd -m unlisted
printf '%s\n' permitted:right persistent:right | chpasswd
printf '%s\n' 'permit permitted' 'permit persist persistent' >/etc/doas.conf
chmod 0400 /etc/doas.conf
cat >/etc/pam.d/doas <<'PAM'
@include common-auth
@include common-account
@include common-session-noninteractive
PAM

fail() { echo "FAIL: $1" >&2; exit 1; }

# login EXPECTED_STATUS EXPECTED_PROMPTS PASSWORD...
cat >/tmp/login.exp <<'EXP'
set timeout 20
lassign $argv expected_status expected_prompts
set passwords [lrange $argv 2 end]
set prompts 0
set got_root 0
spawn /usr/local/bin/doas id -u
expect {
	"password: " {
		if {$prompts >= [llength $passwords]} { puts "too many prompts"; exit 1 }
		send -- "[lindex $passwords $prompts]\r"
		incr prompts
		exp_continue
	}
	-re {\n0\r\n} { set got_root 1; exp_continue }
	timeout { puts "timed out"; exit 1 }
	eof {}
}
set status [lindex [wait] 3]
if {$status != $expected_status || $prompts != $expected_prompts
    || $got_root != ($expected_status == 0)} {
	puts "status=$status prompts=$prompts got_root=$got_root"
	exit 1
}
EXP
chmod 0644 /tmp/login.exp
login() { runuser -u permitted -- expect /tmp/login.exp "$@"; }

# PAM delays every rejected password, so run the independent logins together.
login 0 1 right >/tmp/login-1 2>&1 & first=$!
login 0 2 wrong right >/tmp/login-2 2>&1 & second=$!
login 0 3 wrong wrong right >/tmp/login-3 2>&1 & third=$!
login 1 3 wrong wrong wrong >/tmp/login-4 2>&1 & rejected=$!
wait "$first" || { cat /tmp/login-1; fail "correct password"; }
wait "$second" || { cat /tmp/login-2; fail "correct password on 2nd attempt"; }
wait "$third" || { cat /tmp/login-3; fail "correct password on 3rd attempt"; }
wait "$rejected" || { cat /tmp/login-4; fail "three wrong passwords"; }

# One password must cover later commands on the same tty until doas -L, and
# only for rules that say persist.
cat >/tmp/persist.exp <<'EXP'
set timeout 20
lassign $argv expected_result
set prompts 0
set result none
spawn sh -c {
	doas id -u || exit 1
	doas -n id -u && echo remembered || echo forgotten
	doas -L
	doas -n id -u && echo not-cleared
}
expect {
	"password: " { send -- "right\r"; incr prompts; exp_continue }
	-re {(remembered|forgotten)\r\n} { set result $expect_out(1,string); exp_continue }
	"not-cleared" { puts "doas -L did not clear the login"; exit 1 }
	timeout { puts "timed out"; exit 1 }
	eof {}
}
if {$prompts != 1 || $result ne $expected_result} {
	puts "prompts=$prompts result=$result"
	exit 1
}
EXP
chmod 0644 /tmp/persist.exp
runuser -u persistent -- expect /tmp/persist.exp remembered || fail "persist rule"
runuser -u permitted -- expect /tmp/persist.exp forgotten || fail "rule without persist"

# Without a tty there is nobody to ask, so there must be a single failure.
if setsid -w runuser -u permitted -- doas id -u >/tmp/out 2>&1 </dev/null; then
	fail "ran without a tty"
fi
[ "$(grep -c 'Authentication failed' /tmp/out)" -eq 1 ] ||
	{ cat /tmp/out; fail "no tty should fail exactly once"; }

if runuser -u permitted -- doas -n id -u >/tmp/out 2>&1; then
	fail "-n ran a command needing a password"
fi
if runuser -u unlisted -- doas id -u >/tmp/out 2>&1; then
	fail "unlisted user ran a command"
fi
grep -q 'not permitted' /tmp/out || { cat /tmp/out; fail "unlisted user error"; }

# Linux 5.18+ turns an empty argv into { "" }, so only the refusal is checked.
cat >/tmp/empty-argv.c <<'C'
#include <unistd.h>
int main(void) {
	char *empty[] = { NULL };
	char *env[] = { "id", NULL };
	execve("/usr/local/bin/doas", empty, env);
	return 0;
}
C
gcc -Wno-nonnull -o /tmp/empty-argv /tmp/empty-argv.c
if runuser -u permitted -- /tmp/empty-argv >/tmp/out 2>&1; then
	fail "empty argv accepted"
fi
grep -Eq 'without argv|usage' /tmp/out || { cat /tmp/out; fail "empty argv error"; }

echo "all login tests passed"
