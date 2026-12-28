# Operations

## Overview

This document describes the regular administration and basic troubleshooting
for the mail server and the sixseven Server Tools.

The own administration tools are under:

`/opt/sixseven/`

Production configuration is under:

`/etc/sixseven/`

The administration of the sixseven tools is done as `root`.

## Quick reference

The most important scripts are:

| Task | Command |
| --- | --- |
| Backup | `/opt/sixseven/bin/backup.sh` |
| Restic maintenance | `/opt/sixseven/bin/maintenance.sh` |
| Health check | `/opt/sixseven/bin/health.sh` |
| Health + notification | `/opt/sixseven/bin/send-health-report.sh` |
| Weekly report | `/opt/sixseven/bin/send-health-report.sh --weekly` |

## Regular schedule

The automatic execution is controlled by:

`/etc/cron.d/sixseven`

The current schedule is:

| Task | Schedule |
| --- | --- |
| Backup | daily at 02:00 |
| Restic maintenance | Sunday at 03:00 |
| Health monitoring | hourly |
| Weekly health report | Monday at 08:00 |

The cron jobs run as `root`.

## Check system state

For a quick overall check:

`/opt/sixseven/bin/health.sh`

Then:

`echo $?`

The exit codes mean:

- `0` – SUCCESS
- `1` – WARNING
- `2` – ERROR

The full report is under:

`/opt/sixseven/state/health-report.txt`

Show with:

`cat /opt/sixseven/state/health-report.txt`

## Check Mailcow containers

The state of the Mailcow containers can be checked directly through Docker.

First change into the Mailcow directory:

`cd /opt/mailcow-dockerized`

Then:

`docker compose ps`

All regularly required Mailcow services should be running.

Containers in the state `unhealthy`, `exited`, or otherwise not running must
be investigated.

The sixseven health check performs this check automatically as well.

## Check the mail queue

The mail queue is monitored by the health check.

On issues, additionally check directly in Mailcow or Postfix why messages
cannot be delivered.

A growing queue can indicate, among other things:

- DNS problems
- Unreachable target servers
- Network problems
- Postfix problems
- Delivery errors
- Temporary rejections by recipient servers

## Start a backup manually

A backup can be started manually at any time:

`/opt/sixseven/bin/backup.sh`

Then:

`echo $?`

On a successful run, exit code 0 should be returned.

The status is under:

`/opt/sixseven/state/backup.status`

Show with:

`cat /opt/sixseven/state/backup.status`

The general log is under:

`/opt/sixseven/logs/backup.log`

The Mailcow detail logs are under:

`/opt/sixseven/logs/mailcow/`

## Backup and Restic lock

Backup and maintenance use the shared lock:

`/opt/sixseven/state/restic.lock`

This prevents both from accessing the Restic repository at the same time.

If the lock is already held, a further backup run is skipped.

The status of the last actually executed backup is not overwritten in this
case.

The existence of a lock file does not automatically mean the lock is
currently held.

What matters is the file lock managed by `flock`.

The lock file should therefore not be deleted based on its existence alone.

## Start maintenance manually

The Restic maintenance can be run manually:

`/opt/sixseven/bin/maintenance.sh`

Then:

`echo $?`

The status is under:

`/opt/sixseven/state/maintenance.status`

Show with:

`cat /opt/sixseven/state/maintenance.status`

The maintenance runs, in particular:

- Restic retention
- `forget`
- `prune`
- Repository check
- Reading a data subset
- Rotation of the Restic detail logs

If the maintenance cannot obtain the Restic lock, it is skipped without
error.

## Check Restic manually

First, prevent a password variable that may still be in the shell from being
used:

`unset RESTIC_PASSWORD`

Then:

`source /etc/sixseven/backup.conf`

Show snapshots:

`restic snapshots`

Check the repository structure:

`restic check`

A manual full or extensive check should not be run at the same time as a
backup or maintenance.

## Restic snapshots

The regular sixseven snapshots carry the tag:

`sixseven-daily`

The latest snapshot determined by the backup script is additionally stored
under:

`/opt/sixseven/state/latest-snapshot.json`

This file serves as runtime information and is not a replacement for a direct
query of the Restic repository.

## Run the health notification manually

The normal notification logic can be started manually:

`/opt/sixseven/bin/send-health-report.sh`

The script itself runs a current health check.

Note that a manual run can update the notification state.

A WARNING can thereby already be considered reported for the current day.

## Send the weekly report manually

The full weekly report can be sent with:

`/opt/sixseven/bin/send-health-report.sh --weekly`

The weekly mode sends the current report regardless of the status.

## Notification state

The state of the notification logic is under:

`/opt/sixseven/state/health-notification.status`

Show with:

`cat /opt/sixseven/state/health-notification.status`

The file contains, among others:

- Last health status
- Date of the last WARNING message
- Last warning fingerprint
- Last error fingerprint
- Time of the last update

The file should not be changed manually in normal operation.

When testing the notification logic deliberately, it must be considered that
changes to this file affect the behavior of the next run.

## Logs

The sixseven logs are under:

`/opt/sixseven/logs/`

Important logs are, in particular:

- `backup.log`
- `maintenance.log`
- `health-mail.log`
- Mailcow backup detail logs
- Restic detail logs

The last lines of a log can be shown, for example, with:

`tail -50 /opt/sixseven/logs/health-mail.log`

For continuous observation, use:

`tail -f /opt/sixseven/logs/health-mail.log`

Stop with `Ctrl+C`.

## Check cron

The execution of the cron jobs can be controlled through the system journal.

Example:

`journalctl -u cron --since "today" --no-pager`

For a specific period, for example:

`journalctl -u cron --since "17:55" --no-pager`

A cron entry only confirms that the job was started.

For a successful execution, the sixseven logs and status files must
additionally be checked.

## Narrow down the first error

On a WARNING or ERROR, first read the current health report:

`cat /opt/sixseven/state/health-report.txt`

Then check the affected subsystem specifically.

Examples:

| Message | First check |
| --- | --- |
| Container failed | `docker compose ps` |
| Backup too old | `backup.status` and `backup.log` |
| Restic snapshot too old | `restic snapshots` |
| Maintenance too old | `maintenance.status` and `maintenance.log` |
| TLS warning | Check certificate and Mailcow configuration |
| Package updates | Check APT updates |
| Security updates | Check security-relevant packages |
| Mailcow update | Check Mailcow update |
| Reboot required | Check cause and maintenance window |

## OS updates

The health check reports available Debian package updates and security
updates.

Updates are not installed automatically.

Before a system update, at least the following points should be considered:

- A current successful backup exists
- The Restic repository is reachable
- No backup or maintenance operation is running
- Enough time for function checks
- A possible reboot requirement is considered

After updates, the health check should be run again:

`/opt/sixseven/bin/health.sh`

The verified full update workflow is under:

`/opt/sixseven/docs/update-guide.md`

## Mailcow updates

The health check reports when a Mailcow update is available.

Mailcow updates are deliberately not installed automatically.

Before a Mailcow update, a current successful backup should exist.

The actual update procedure should be done based on the Mailcow documentation
valid at the time of the update and the installed version.

After a Mailcow update, at least the following should be checked:

- All containers are running
- No containers are unhealthy
- Incoming mail flow
- Outgoing mail flow
- Web interface
- TLS
- Mail queue
- Health check

The verified full update workflow is under:

`/opt/sixseven/docs/update-guide.md`

## Reboot

A required system reboot is detected by the health check.

Before a planned reboot, check:

- A current backup exists
- No backup or maintenance operation is running
- Mail queue is unremarkable
- The maintenance window is suitable

After the reboot:

`/opt/sixseven/bin/health.sh`

Additionally:

`cd /opt/mailcow-dockerized`

and:

`docker compose ps`

## Git

The sixseven repository is under:

`/opt/sixseven`

Show the current state:

`cd /opt/sixseven`

`git status`

View changes:

`git diff`

For longer Git output, the pager `less` is often used.

Leave it with:

`q`

`Ctrl+C` is normally not required for this.

## Before a commit

Before a commit, check that no secrets or runtime data are captured.

In particular, the following must not go into Git:

- `/etc/sixseven/`
- Password files
- Credentials
- Logs
- Status files
- Restic repository data
- Local Mailcow backup data

Then the wanted files can be added selectively with `git add` and committed.

## Check shell scripts

After changing a Bash script, at least the syntax should be checked.

Example:

`bash -n /opt/sixseven/bin/health.sh`

Use the corresponding path for changes to other scripts.

Then the changed function should be tested in a controlled way.

## Respect the exit codes

The health scripts deliberately use exit codes for status communication.

In particular, exit code 1 for the health check means WARNING and not that
the script technically crashed.

Therefore the associated health report should always be read.

For backup and maintenance, instead, a distinction must be made between a
successful run, a deliberately skipped run, and an actual error.

## Emergency mail

Critical errors are sent through an external SMTP channel.

The emergency channel is technically separated from Mailcow.

A working channel should be verified for the external SMTP connection, TLS,
SMTP authentication, SPF, DMARC, and the actual delivery to an external
recipient.

Further details are under:

`/opt/sixseven/docs/emergency-mail.md`

## After a critical error

After fixing a critical problem, always run a new health check:

`/opt/sixseven/bin/health.sh`

If the problem was previously detected as ERROR by the automatic notification
logic, the next regular run handles the recovery detection.

For an immediate test of the full logic, `send-health-report.sh` can then be
run manually.

It must be considered that this changes the notification state.

## Regular administrative control

Even with working monitoring, manual control should be done regularly:

- Weekly health report is plausible
- Backups are current
- Restic snapshots exist
- Maintenance succeeded
- Security updates
- Mailcow updates
- TLS validity
- Unusual mail queue
- Free disk space
- Emergency mail channel

Automated monitoring does not replace occasional manual plausibility checks.

## Update the documentation

If scripts, schedules, thresholds, backup targets, or notification paths
change, the documentation must be updated together with the code.

In particular, changes in the following areas should be documented:

- `/etc/cron.d/sixseven`
- Backup scope
- Retention
- Health thresholds
- WARNING/ERROR classification
- Mail channels
- Restore procedure
- External infrastructure
