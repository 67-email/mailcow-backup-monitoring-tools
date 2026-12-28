# Health monitoring

## Overview

The health system monitors the state of the server, the Mailcow installation,
the backups, and other operationally relevant components.

The central health check is under:

`/opt/sixseven/bin/health.sh`

The individual checks are modularized under:

`/opt/sixseven/lib/health/`

The notification logic is in:

`/opt/sixseven/bin/send-health-report.sh`

The health check can be run independently of mail delivery.

## Manual health check

The full health check can be started manually at any time:

`/opt/sixseven/bin/health.sh`

Then the exit code can be checked:

`echo $?`

The exit codes are:

| Exit code | Status | Meaning |
| ---: | --- | --- |
| 0 | SUCCESS | no relevant issue |
| 1 | WARNING | attention required |
| 2 | ERROR | critical state |

The health check additionally writes a human-readable report and a
machine-readable status.

## Health report

The current report is under:

`/opt/sixseven/state/health-report.txt`

It contains the results of the individual check areas and, at the end, the
overall status.

The report can be shown, for example, with:

`cat /opt/sixseven/state/health-report.txt`

## Health status

The machine-readable status is stored under:

`/opt/sixseven/state/health.status`

It is used, among other things, by `send-health-report.sh` to decide on the
further notification flow.

## Modular structure

The individual health checks are under:

`/opt/sixseven/lib/health/`

This allows new checks to be added without building the complete health logic
into `health.sh`.

The central `health.sh` handles, in particular:

- Initialization
- Loading the health modules
- Merging the results
- Determining the overall status
- Generating the health report
- Storing the health status
- Returning the appropriate exit code

## System check

The system area monitors basic server resources.

The health report shows, among others:

- Uptime
- Load average
- Memory usage
- Disk usage

Memory and disk state are checked against the thresholds defined in the health
system.

When a warning threshold is exceeded, the overall status is raised
accordingly.

## Mailcow check

The Mailcow check monitors the Docker containers of the installation.

The report shows, among others:

- Number of running containers
- Expected versus present containers
- Unhealthy containers
- Mail queue

In the normal state, for example, it is confirmed that:

- All Mailcow containers are running
- No containers are unhealthy
- The mail queue is within the intended limits

## Failed containers

A failed Mailcow service is treated as a critical state.

Not only the number of failed containers is considered, but also their
specific names.

This matters for the notification logic.

Example:

If `rspamd-mailcow` fails first, an ERROR state is created.

If `clamd-mailcow` then additionally fails, the overall status remains ERROR,
but the specific error state has changed.

Because the container names are considered, this change can be detected and
reported again.

## Mail queue

The mail queue is also monitored.

An unusually large queue can indicate problems with mail transport or
delivery.

The evaluation is done based on the thresholds defined in the health module.

## Backup check

The health check reads the status of the last backup run from:

`/opt/sixseven/state/backup.status`

Considered, among others, are:

- Result of the last run
- Time of the last successful backup
- Duration
- Status message

A failed backup or a too-old backup is visible in the health report.

An old backup is treated as WARNING, since normally no immediate emergency
response within a few minutes is required.

The current age threshold for the warning is 30 hours.

This detects when a regular daily backup run has been missed.

## Restic repository

In addition to the status of the backup script, the Restic repository itself
is checked.

It is controlled whether the repository is reachable.

Information about the latest snapshot is also shown:

- Snapshot ID
- Snapshot timestamp

The latest Restic snapshot may be at most 30 hours old before a WARNING is
raised.

This monitors two different states:

1. Did the backup script work successfully?
2. Does a sufficiently current snapshot actually exist in the external
   repository?

## Maintenance check

The status of the last Restic maintenance is under:

`/opt/sixseven/state/maintenance.status`

The health check monitors:

- Result
- Timestamp
- Duration

The maintenance runs once a week regularly.

If the last maintenance is older than 8 days, a WARNING is raised.

This keeps a single maintenance run that was skipped because of a held Restic
lock initially non-critical, while persistently missing maintenance is still
detected.

## TLS certificate

The TLS certificate of the mail server is checked for its remaining
validity.

The health report shows:

- Expiry date
- Remaining days

An upcoming certificate expiry becomes visible as a warning in time.

## OS updates

The health check checks available package updates of the operating system.

The report shows, separately:

- Available package updates in total
- Available security updates

Available updates are treated as WARNING.

Security updates are marked separately, so that security-relevant updates are
immediately recognizable.

## Mailcow updates

In addition to the OS packages, it is checked whether a Mailcow update is
available.

An available Mailcow update is shown in the health report as WARNING.

Mailcow updates are not installed automatically.

They are intended to be done in a controlled and deliberate way.

## Reboot required

The health check also checks whether the operating system requires a reboot.

If no reboot is required, this is shown as OK.

A required reboot is considered as a hint or warning state.

## Overall status

All individual checks flow into a common overall status.

In principle:

`SUCCESS < WARNING < ERROR`

An ERROR in a critical area therefore leads to the overall status ERROR, even
if all other checks succeed.

At the end of the health report it is additionally stated how many checks
require attention.

Example:

`[WARNING] 6 check(s) require attention`

## Notification logic

The automatic evaluation and notification is done by:

`/opt/sixseven/bin/send-health-report.sh`

The script first runs a current health check and then evaluates its result.

It distinguishes between normal warnings, critical errors, changed error
states, and recovery.

## Notification state

The state of the notification logic is stored under:

`/opt/sixseven/state/health-notification.status`

The file contains, among others:

- `last_status`
- `last_warning_date`
- `last_error_fingerprint`
- `last_warning_fingerprint`
- `updated`

This allows the script to recognize which messages have already been sent.

## WARNING notifications

WARNING means:

There is work to do, but normally no immediate critical failure.

Examples are:

- Backup too old
- Restic snapshot too old
- Maintenance too old
- Package updates available
- Security updates available
- Mailcow update available

A new or changed WARNING is sent immediately.

An unchanged WARNING is sent at most once per calendar day.

Further hourly health runs on the same day do not produce additional e-mails
for an unchanged WARNING state.

This avoids unnecessary repetition.

## ERROR notifications

ERROR stands for a critical state that may require a timely reaction.

An example is a failed Mailcow container.

Critical messages are sent through the external emergency mail channel.

This channel is deliberately independent of Mailcow.

## Error fingerprint

For critical states, an error fingerprint is stored.

The fingerprint describes the specific ERROR state and not only the general
status `ERROR`.

This allows the distinction between:

- The same still-existing error
- A changed critical state

An unchanged ERROR does not produce a new emergency mail on every hourly
health run.

If the error state changes, a new emergency mail is sent.

This prevents both unnecessary repetition and missing new critical errors
during an already existing failure.

## Example for a changed ERROR

Starting situation:

`rspamd-mailcow` fails.

The system detects ERROR and sends an emergency mail.

On the next health run, only `rspamd-mailcow` is still down.

The fingerprint is unchanged and no further emergency mail is sent.

If `clamd-mailcow` then additionally fails, the fingerprint changes.

Although the overall status still reads ERROR, a new emergency mail is sent.

## Recovery

If a previously critical state is resolved, the system detects the transition
from ERROR to WARNING or SUCCESS.

In this case a recovery message is sent through the emergency mail channel.

This signals not only the start of a critical failure, but also its
resolution.

## Weekly report

Independent of the event-driven notifications, a full status report is sent
once per week.

For this, the following is called:

`/opt/sixseven/bin/send-health-report.sh --weekly`

The weekly mode sends the current full health report regardless of whether
the state is SUCCESS, WARNING, or ERROR.

The subject contains the current overall status.

The weekly report uses the regular mail channel.

## Schedule

The automatic execution is handled by:

`/etc/cron.d/sixseven`

The health check with notification logic runs hourly.

The weekly report is sent on Mondays at 08:00.

## Manual test of the notification system

The normal notification logic can be run manually with:

`/opt/sixseven/bin/send-health-report.sh`

The weekly mode can be tested manually with:

`/opt/sixseven/bin/send-health-report.sh --weekly`

It should be noted that a manual normal run can affect the notification
state.

In particular, a WARNING for the current day can be marked as already sent.

## Testing the notification logic

The notification logic can be tested by simulating container failures in a
controlled way, ideally before the system is in production use.

Scenarios that are worth testing:

- A first container failure
- ERROR detection
- Emergency notification
- An unchanged ERROR without a repeated message
- An additional container failure
- Detection of the changed error fingerprint
- A repeated emergency notification
- Restoring the containers
- Recovery detection
- A recovery notification

For a test, a non-critical Mailcow container can be stopped and started
again. After the test, the container should be started again and the normal
Mailcow state should be verified.

## Emergency mail channel

The emergency channel uses an external SMTP account at an external web host.

The SMTP connection and authentication work.

The channel is therefore technically independent of the local Mailcow
installation.

Further details are in:

`docs/emergency-mail.md`

## Logs

The health and mail logs are under:

`/opt/sixseven/logs/`

For the notification delivery, especially relevant is:

`/opt/sixseven/logs/health-mail.log`

This makes it possible to trace:

- When cron ran the script
- When a health check was started
- Whether a message was sent
- Whether a WARNING was already reported on this day
- Whether an unchanged ERROR was skipped

## Check cron

The execution of the cron jobs can be checked on the system, for example,
through the journal.

Example:

`journalctl -u cron --since "today" --no-pager`

Additionally, the respective sixseven log should be checked.

For health notifications:

`tail -50 /opt/sixseven/logs/health-mail.log`

## Adding new health checks

New checks should, where possible, be implemented as their own module under:

`/opt/sixseven/lib/health/`

This keeps `health.sh` clear and the individual check areas separated.

For a new check, the following must be decided:

1. What data is checked?
2. What counts as OK?
3. What counts as WARNING?
4. What counts as ERROR?
5. Must the specific error state be part of the error fingerprint?
6. How should the state be shown in the health report?

Critical states should only be classified as ERROR if a timely reaction is
actually sensible.

Non-immediately critical operating states should be treated as WARNING.

## Operating principle

The health system is designed to avoid two opposite errors:

- Letting critical failures go unnoticed
- Flooding the administrator with constantly repeated messages

Therefore WARNINGS are limited, unchanged ERRORs are suppressed, and changed
critical states are reported again.

## Current health thresholds

The currently configured thresholds are:

| Check | Threshold | Status when exceeded |
| --- | ---: | --- |
| Age of the last backup | 30 hours | WARNING |
| Age of the last Restic snapshot | 30 hours | WARNING |
| Age of the last maintenance | 8 days | WARNING |
| Remaining TLS validity | 30 days or less | WARNING |
| Disk usage | 80% or more | WARNING |
| Memory usage | 85% or more | WARNING |
| Mail queue | more than 20 messages | WARNING |

The configurable values are under:

`/etc/sixseven/health.conf`

The mail queue threshold is currently defined directly in the module:

`/opt/sixseven/lib/health/mailcow.sh`
