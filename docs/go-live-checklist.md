# Go-live checklist

Use this checklist when bringing a mail server with the sixseven tools into
production. Work through each section and mark an item once it is set up or
verified.

This is a reusable template. Adapt the values and paths to your own
environment before use.

## Base system

- [ ] The server is installed and reachable
- [ ] The mail server hostname (for example `mail.example.com`) is set up
- [ ] Mailcow is installed
- [ ] Mailcow runs under `/opt/mailcow-dockerized/`
- [ ] The sixseven tools are under `/opt/sixseven/`
- [ ] The production configuration is kept separately under `/etc/sixseven/`
- [ ] The sixseven code is versioned with Git
- [ ] Secrets and runtime data are not stored in Git

## Mailcow

- [ ] All regular Mailcow containers are running
- [ ] No containers are unhealthy
- [ ] The container status is monitored automatically
- [ ] Failed containers are detected by name
- [ ] The mail queue is monitored
- [ ] The Mailcow update check is integrated into health monitoring

## Website

- [ ] The public website is released

## Backup

- [ ] Mailcow backup via the official `backup_and_restore.sh` is set up
- [ ] A full Mailcow backup is created
- [ ] External archiving with Restic is set up
- [ ] The Restic repository at the external backup host is reachable
- [ ] The Restic repository is encrypted
- [ ] The Restic password is provided through a separate password file
- [ ] Existing Restic snapshots can be read
- [ ] `/var/backups/mailcow` is backed up
- [ ] `/etc` is backed up
- [ ] `/root` is backed up
- [ ] `/opt/sixseven` is backed up
- [ ] Optional additional directories via `EXTRA_BACKUP_PATHS` are backed up
- [ ] Snapshots are tagged with `sixseven-daily`
- [ ] Local Mailcow backup data is removed after a successful Restic backup
- [ ] The backup status is stored
- [ ] The latest snapshot is stored as runtime information
- [ ] Backup logs are written
- [ ] Mailcow detail logs are rotated
- [ ] A manual backup run completes successfully
- [ ] A regular automatic backup run after setup completes

## Restore

- [ ] Access to existing Restic snapshots is verified
- [ ] The restore procedure is documented
- [ ] A single harmless file is restored from Restic into a separate test
      directory
- [ ] The restored file is compared with the original
- [ ] A controlled restore test is completed

A full disaster recovery test on a separate system is not strictly required
for the initial go-live, but is recommended long term.

## Restic maintenance

- [ ] `maintenance.sh` is set up
- [ ] The retention policy is set up
- [ ] A retention for daily snapshots is defined (for example 7)
- [ ] A retention for weekly snapshots is defined (for example 4)
- [ ] A retention for monthly snapshots is defined (for example 3)
- [ ] `restic forget` works
- [ ] `prune` works
- [ ] The repository check works
- [ ] The check of a data subset works
- [ ] Restic detail logs are rotated
- [ ] Detail log retention is configured
- [ ] The maintenance status is stored
- [ ] A manual maintenance run completes successfully

## Restic locking

- [ ] A shared Restic lock is set up
- [ ] Backup uses the shared lock
- [ ] Maintenance uses the shared lock
- [ ] Parallel Restic operations are prevented
- [ ] Maintenance with a held lock is handled cleanly
- [ ] Backup with a held lock is handled cleanly
- [ ] A skipped maintenance ends cleanly
- [ ] A skipped backup ends cleanly
- [ ] The status of the last real backup run is preserved on skip
- [ ] The status of the last real maintenance run is preserved on skip

## Health monitoring

- [ ] A modular health check is set up
- [ ] System resources are checked
- [ ] Memory usage is checked
- [ ] Disk usage is checked
- [ ] Mailcow containers are checked
- [ ] Unhealthy containers are checked
- [ ] The mail queue is checked
- [ ] The backup status is checked
- [ ] The age of the last backup is checked
- [ ] The Restic repository is checked
- [ ] The age of the last Restic snapshot is checked
- [ ] The maintenance status is checked
- [ ] The age of the last maintenance is checked
- [ ] The TLS certificate is checked
- [ ] Debian package updates are checked
- [ ] Security updates are checked separately
- [ ] Mailcow updates are checked
- [ ] A reboot requirement is checked
- [ ] A health report is generated
- [ ] The health status is stored
- [ ] SUCCESS, WARNING, and ERROR are distinguished
- [ ] Exit code 0 for SUCCESS
- [ ] Exit code 1 for WARNING
- [ ] Exit code 2 for ERROR

## Health age limits

- [ ] A backup older than a defined threshold raises a WARNING
- [ ] A Restic snapshot older than a defined threshold raises a WARNING
- [ ] Maintenance older than a defined threshold raises a WARNING
- [ ] All health thresholds are documented against the current code

## WARNING notifications

- [ ] WARNING mail delivery is set up
- [ ] A new or changed WARNING is sent immediately
- [ ] An unchanged WARNING is sent at most once per calendar day
- [ ] Further unchanged WARNINGS on the same day are suppressed
- [ ] The notification state is stored

## ERROR notifications

- [ ] Critical states are detected as ERROR
- [ ] ERROR triggers an emergency notification
- [ ] The specific error state is stored as a fingerprint
- [ ] An unchanged ERROR does not produce repeated mails
- [ ] A changed ERROR produces a new emergency mail
- [ ] Container names flow into the error detection
- [ ] A container failure is detected
- [ ] An unchanged container error does not re-send hourly
- [ ] An additional container failure is detected
- [ ] A changed error fingerprint triggers a new message

To simulate a failure in a controlled way, a non-critical Mailcow container
can be stopped and started again for a test.

## Recovery

- [ ] Recovery after ERROR is detected
- [ ] The transition from ERROR to WARNING is considered
- [ ] The transition from ERROR to SUCCESS is considered
- [ ] A recovery message is sent through the emergency channel
- [ ] Recovery is verified, for example after a container returns

## Weekly report

- [ ] The weekly mode is set up in `send-health-report.sh`
- [ ] It is invoked through `--weekly`
- [ ] A full health report is sent
- [ ] Delivery is independent of SUCCESS, WARNING, and ERROR
- [ ] The subject contains the current status
- [ ] The weekly report uses the regular mail channel
- [ ] The weekly report is scheduled (for example Monday at 08:00)

## Cron

- [ ] `/etc/cron.d/sixseven` is set up
- [ ] The cron jobs run as `root`
- [ ] Health monitoring runs hourly
- [ ] Backup runs daily (for example at 02:00)
- [ ] Maintenance runs weekly (for example Sundays at 03:00)
- [ ] The weekly report runs weekly (for example Mondays at 08:00)
- [ ] An automatic health cron run completes
- [ ] Cron execution is visible in the journal
- [ ] The health mail log is written after a cron run
- [ ] The first automatic backup cron run after setup completes

## Regular mail channel

- [ ] Health mail delivery is set up
- [ ] A test mail is received
- [ ] A WARNING mail is received
- [ ] The regular channel is used for non-critical health reports
- [ ] The regular channel is used for the weekly report

## Emergency mail channel

- [ ] A separate external SMTP channel is set up
- [ ] The emergency channel is independent of Mailcow
- [ ] `msmtp` is set up
- [ ] The TLS connection to the external SMTP server works
- [ ] SMTP authentication works
- [ ] The SMTP server accepts messages
- [ ] The health ERROR logic uses the emergency channel
- [ ] A changed ERROR produces a new emergency mail
- [ ] An unchanged ERROR does not produce hourly repetitions
- [ ] The recovery logic uses the emergency channel
- [ ] SPF for the external delivery path is aligned
- [ ] The DKIM status for this delivery path is documented
- [ ] DMARC for emergency messages is satisfied (through SPF or DKIM)
- [ ] External delivery to the intended recipient is verified
- [ ] Emergency mail is re-verified after major updates
- [ ] The configuration is documented in `docs/emergency-mail.md`

A successful SMTP exit code alone is not proof of delivery. For a function
test, the message must actually arrive at the external recipient.

## TLS

- [ ] The TLS certificate is checked by the health system
- [ ] The certificate is valid
- [ ] The remaining validity is shown in the health report

## Updates

- [ ] Available OS updates are detected
- [ ] Security updates are detected separately
- [ ] Available Mailcow updates are detected
- [ ] The Mailcow update check matches the current `update.sh --check`
- [ ] A required reboot is detected
- [ ] Updates are deliberately not installed automatically
- [ ] A full system update can be performed
- [ ] A reboot (for example `systemctl reboot`) works
- [ ] A full Mailcow update can be performed
- [ ] The container status is checked after a Mailcow update
- [ ] Incoming mail flow is tested after an update
- [ ] Outgoing mail flow is tested after an update
- [ ] SMTP TLS is tested after an update
- [ ] Emergency mail is tested after an update
- [ ] The health check passes after a full update

Before a production-relevant update, a current successful backup must exist.

The update workflow is documented under:

`docs/update-guide.md`

## Logging

- [ ] A backup log exists
- [ ] A maintenance log exists
- [ ] A health mail log exists
- [ ] Mailcow backup detail logs exist
- [ ] Restic detail logs exist
- [ ] Log rotation for detail logs is set up

## Git and secrets

- [ ] The Git repository is set up
- [ ] The program code is versioned
- [ ] The documentation is versioned
- [ ] `/etc/sixseven/` is outside the repository
- [ ] The Restic password is outside the repository
- [ ] The SMTP password is outside the repository
- [ ] Status files are not versioned
- [ ] Logs are not versioned
- [ ] The current code changes are committed
- [ ] The documentation is reviewed and committed

## Documentation

- [ ] `README.md`
- [ ] `docs/architecture.md`
- [ ] `docs/configuration.md`
- [ ] `docs/backup-restore.md`
- [ ] `docs/health-monitoring.md`
- [ ] `docs/operations.md`
- [ ] `docs/emergency-mail.md`
- [ ] `docs/installation.md`
- [ ] `docs/go-live-checklist.md`
- [ ] `docs/update-guide.md`
- [ ] The documentation is checked against the current code
- [ ] The health thresholds are documented

## Before go-live

- [ ] The documentation is finally checked against the current code
- [ ] The final Git diff is checked for secrets and runtime data
- [ ] The code and documentation changes are committed

Optional ongoing checks that do not block the initial go-live:

- Test emergency delivery occasionally to further external providers
- Control the emergency mail channel regularly in live operation

## Definition of done

The mail server can be considered fully set up from the perspective of the
sixseven tools once the technical items of this checklist are completed.

Before go-live, backup and restore, Restic maintenance, health monitoring,
cron, the notification logic, the emergency mail channel, and the system and
Mailcow updates should all be verified.
