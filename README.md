# sixseven Server Tools

Backup and monitoring tools for a Mailcow mail server.

Mailcow already creates its own backups, but they stay on the same server
and the same host. These tools add an encrypted, off-site backup copy over
SFTP. If you do not want to rely on a single provider, you keep a second,
independent copy of your mail data at another host or on your own NAS.

The tools also monitor the server and Mailcow and send notifications when
something needs attention. Everything runs alongside Mailcow and only
interacts with it from the outside, without modifying the containers.

## Features

- Daily Mailcow backups with Restic
- Encrypted off-site Restic repository over SFTP
- Automated Restic retention and repository integrity checks
- Modular health checks for the server and Mailcow
- Hourly system-state monitoring
- Immediate notification for new or changed warnings
- Unchanged warnings reported at most once per day
- Immediate notification for critical errors
- Re-notification when a critical error state changes
- Recovery notification after a critical error is resolved
- Weekly status report
- Checks for OS, security, and Mailcow updates
- Monitoring of the TLS certificate, mail queue, and Mailcow containers
- Protection against concurrent Restic operations

## Directory layout

- `bin/` – executable administration tools
- `lib/` – shared functions
- `lib/health/` – individual health-check modules
- `docs/` – operations and system documentation
- `templates/` – configuration and report templates
- `state/` – runtime status, not versioned
- `logs/` – local logs, not versioned

Production configuration, credentials, and passwords live exclusively under:

`/etc/sixseven/`

They are not stored in the Git repository.

## Automation

The recurring tasks are scheduled through `/etc/cron.d/sixseven`.

| Task | Schedule |
| --- | --- |
| Health check and notifications | hourly |
| Backup | daily at 02:00 |
| Restic maintenance | Sunday at 03:00 |
| Weekly health report | Monday at 08:00 |

## Health status

The health check uses three states:

- `SUCCESS` – all checks passed
- `WARNING` – attention required, but no immediate critical failure
- `ERROR` – critical fault or immediate action required

The corresponding exit codes are:

- `0` – SUCCESS
- `1` – WARNING
- `2` – ERROR

New or changed warning states are reported immediately.

An unchanged warning state is sent at most once per day as a status message.

Critical errors are sent through an emergency mail channel that is
independent of the Mailcow installation. If an existing critical state
changes, a new notification is sent. After a critical error is resolved, a
recovery message is sent.

In addition, a full health report is sent once per week, regardless of the
current state.

## Documentation

Further information:

- [Architecture](docs/architecture.md)
- [Installation](docs/installation.md)
- [Configuration](docs/configuration.md)
- [Backup and restore](docs/backup-restore.md)
- [Health monitoring](docs/health-monitoring.md)
- [Operations](docs/operations.md)
- [Emergency mail](docs/emergency-mail.md)
- [Go-live checklist](docs/go-live-checklist.md)
- [Update guide](docs/update-guide.md)

## Before you go live

The go-live checklist lists what to configure and verify for your own
installation, including the backup, the emergency mail channel, and the
notification setup.
