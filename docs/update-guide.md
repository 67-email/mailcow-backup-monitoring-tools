# Quick guide: server and Mailcow updates

This guide describes the regular update workflow for the mail server.

The work is done as `root`.

## 1. Check the starting state

Start the health check:

`/opt/sixseven/bin/health.sh`

Check the exit code:

`echo $?`

Meaning:

- `0` – SUCCESS
- `1` – WARNING
- `2` – ERROR

Show the report:

`cat /opt/sixseven/state/health-report.txt`

An unexplained ERROR must be investigated before the update.

## 2. Create a fresh backup

Create a current backup before every update:

`/opt/sixseven/bin/backup.sh`

Then:

`echo $?`

and:

`cat /opt/sixseven/state/backup.status`

Expected:

`result=success`

The backup first creates a full Mailcow backup and then archives it together
with the intended server data in the external Restic repository.

Do not start the update if the backup fails.

## 3. Check Debian updates

Update the package information:

`apt update`

Show available updates:

`apt list --upgradable`

Briefly review the package list before installing.

## 4. Update Debian

Install the regular updates:

`apt upgrade`

Before confirming, pay particular attention to the following summary:

- Number of packages to be upgraded
- Packages to be newly installed
- Packages to be removed
- Held back packages

If packages are unexpectedly removed or a `full-upgrade` is required, do not
proceed without review.

## 5. Check for a reboot

Check whether a reboot is required:

`test -f /var/run/reboot-required && cat /var/run/reboot-required`

If required:

`systemctl reboot`

The SSH connection is terminated in this case.

After the reboot, log in again as `root`.

Check the active kernel:

`uname -r`

Check Mailcow:

`cd /opt/mailcow-dockerized`

`docker compose ps`

Then run again:

`/opt/sixseven/bin/health.sh`

## 6. Check for a Mailcow update

Change into the Mailcow directory:

`cd /opt/mailcow-dockerized`

First check the local Git status:

`git status --short`

Do not overwrite local changes to versioned Mailcow files without review.

Check for update availability:

`./update.sh --check`

Meaning of the currently used exit codes:

- `0` – Update available
- `3` – Mailcow is up to date

Show the exit code:

`echo $?`

## 7. Update Mailcow

Before the update, make sure:

- A fresh backup succeeded
- No backup or Restic maintenance is running
- Mailcow containers are running
- No unexplained local changes exist

Start the update:

`cd /opt/mailcow-dockerized`

`./update.sh`

Confirm the safety prompt for stopping and updating the containers with `y`.

Do not ignore unknown errors during the update.

At the end, Mailcow can offer to delete old images that are no longer used.
These can be removed after a successful update.

An additional `docker system prune` is not required for the normal update
workflow.

## 8. Check Mailcow after the update

Container status:

`docker compose ps`

All regularly required containers must be running.

Then:

`git status --short`

The updater can clean up generated changes to Mailcow files itself.
Untracked local backup files must be evaluated separately.

## 9. Health check

After all updates are complete:

`/opt/sixseven/bin/health.sh`

Then:

`echo $?`

and:

`cat /opt/sixseven/state/health-report.txt`

In the normal case, the overall status should be SUCCESS again after fully
installed updates.

## 10. Function test

After every system or Mailcow update, at least check:

- Mailcow web interface is reachable
- Login works
- All Mailcow containers are running
- No containers are unhealthy
- A test mail is received from external
- A test mail is sent to external
- Mail queue is unremarkable
- SMTP TLS works
- The emergency mail channel works
- The sixseven health check returns no unexpected errors

## Check TLS

SMTPS on port 465:

`openssl s_client -connect mail.example.com:465 -servername mail.example.com </dev/null 2>/dev/null | openssl x509 -noout -subject -issuer -dates`

SMTP STARTTLS on port 25:

`openssl s_client -starttls smtp -connect mail.example.com:25 -servername mail.example.com </dev/null 2>/dev/null | openssl x509 -noout -subject -issuer -dates`

The presented certificate must belong to `mail.example.com` and be valid.

## Test the emergency mail

The external emergency channel can be tested independently of Mailcow.

After the test, the message must actually arrive at the external recipient.
A successful SMTP exit code alone is not enough as proof of delivery.

## On problems

First check the health report:

`cat /opt/sixseven/state/health-report.txt`

sixseven logs:

`/opt/sixseven/logs/`

Mailcow:

`/opt/mailcow-dockerized/`

Detailed operations documentation:

`/opt/sixseven/docs/operations.md`

Backup and restore:

`/opt/sixseven/docs/backup-restore.md`
