# System architecture

## Overview

The mail server is based on Mailcow and is extended by the sixseven Server
Tools under `/opt/sixseven/`.

The tools take on tasks that lie outside the Mailcow installation itself:

- Backup and external archiving
- Restic maintenance
- System and Mailcow monitoring
- Update checks
- Status reports
- Error and recovery notifications
- Operations logging

Mailcow itself remains largely unmodified. The tools access Mailcow and the
operating system from the outside; they do not modify the Mailcow containers
permanently.

## Components

### Mailcow

The Mailcow installation is expected under:

`/opt/mailcow-dockerized/`

Mailcow provides the actual mail services. These include, among others,
Postfix, Dovecot, Rspamd, ClamAV, SOGo, Unbound, and the other Docker
containers managed by Mailcow.

### sixseven Server Tools

The administration tools live under:

`/opt/sixseven/`

The main areas are:

- `bin/` – executable scripts
- `lib/` – shared functions
- `lib/health/` – modular health checks
- `docs/` – documentation
- `logs/` – runtime logs
- `state/` – status and runtime information

### Configuration and secrets

Production configuration and credentials are stored separately from the
program code, under:

`/etc/sixseven/`

This area is not part of the Git repository.

Passwords are stored, where possible, in dedicated files that are readable
only by root.

The Restic password is for example in:

`/etc/sixseven/restic.password`

Restic receives the path through `RESTIC_PASSWORD_FILE`.

## Backup architecture

The backup is started by:

`/opt/sixseven/bin/backup.sh`

The process consists, in principle, of:

1. Checking the required environment and configuration
2. Exclusive access to the Restic repository
3. Creating the Mailcow backup
4. Archiving the intended data with Restic
5. Storing the run status
6. Logging the process

The Restic repository is located externally at a backup host and is
encrypted by Restic.

Backup and Restic maintenance use the same lock:

`/opt/sixseven/state/restic.lock`

This ensures the two processes cannot access the repository at the same time.

## Restic maintenance

Repository maintenance is performed by:

`/opt/sixseven/bin/maintenance.sh`

It handles:

- Applying the retention policy
- `restic forget`
- `prune`
- Verifying repository integrity
- Verifying a data subset
- Rotating the Restic detail logs

The current retention policy is:

- 7 daily snapshots
- 4 weekly snapshots
- 3 monthly snapshots

The repository check additionally reads a data subset of `1G`.

If the maintenance cannot obtain the shared Restic lock, it is skipped. Such
a conflict is not treated as a failed maintenance run and does not overwrite
the status of the last actually executed run.

## Health monitoring

The central health check is executed by:

`/opt/sixseven/bin/health.sh`

The individual checks are modularized under:

`/opt/sixseven/lib/health/`

Monitored items include:

- System resources
- Mailcow containers
- Mail queue
- Backup status
- Restic repository and latest snapshot
- Maintenance status
- TLS certificate
- Available OS updates
- Security updates
- Mailcow updates
- Required system reboot

The health system distinguishes:

- `SUCCESS`
- `WARNING`
- `ERROR`

The corresponding exit codes are:

- `0` – SUCCESS
- `1` – WARNING
- `2` – ERROR

## Notifications

The notification logic lives in:

`/opt/sixseven/bin/send-health-report.sh`

The script first runs the health check and then decides whether a message
must be sent.

### Warning

Warnings require attention but normally not an immediate emergency response.

A new or changed WARNING is reported immediately.

An unchanged WARNING is sent at most once per calendar day.

### Error

Critical errors are reported through the emergency mail channel.

The current error state is stored as a fingerprint. This allows the system to
distinguish between an unchanged and a changed error state.

An unchanged ERROR produces no further message.

If the critical state changes, for example because another Mailcow container
fails, an updated emergency message is sent.

### Recovery

If the state changes from ERROR back to WARNING or SUCCESS, a recovery
message is sent through the emergency channel.

### Weekly report

In addition, `send-health-report.sh` can be called with:

`--weekly`

This mode sends a full health report through the regular notification
channel, regardless of the current status.

## Mail channels

The system deliberately uses two different notification channels.

### Regular channel

Normal health and weekly reports are sent through the regular mail channel.

### Emergency channel

Critical errors and recovery messages are sent through an external SMTP
account at an external web host.

The emergency channel is deliberately independent of Mailcow. This ensures a
notification can be sent even if the own mail server or important Mailcow
components are down.

The SMTP connection to the external server should be tested as part of the
setup.

## Automation

The scheduled execution is handled by:

`/etc/cron.d/sixseven`

The current schedule is:

| Task | Schedule |
| --- | --- |
| Backup | daily at 02:00 |
| Restic maintenance | Sunday at 03:00 |
| Health check and notifications | hourly |
| Weekly health report | Monday at 08:00 |

Cron runs the scripts as `root`.

## Status and logs

Runtime status is stored under:

`/opt/sixseven/state/`

This includes, among others:

- Backup status
- Maintenance status
- Health status
- Health report
- Notification status
- Restic lock

Logs are located under:

`/opt/sixseven/logs/`

Status and log files are runtime data and are not versioned in the Git
repository.

## Version control

The program code and documentation under `/opt/sixseven/` are managed with
Git.

Not versioned are, in particular:

- Passwords
- Production credentials
- `/etc/sixseven/`
- Runtime status
- Logs
- Backup data

This keeps the repository free of production secrets and dynamic server
data.
