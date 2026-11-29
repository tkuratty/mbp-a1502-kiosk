# Security Policy

## Reporting a vulnerability / 脆弱性の報告

Please **do not open a public issue** for security problems.
Use GitHub's private vulnerability reporting instead:
**Security → Report a vulnerability** on this repository.

セキュリティ上の問題は、公開の Issue ではなく、このリポジトリの
**Security → Report a vulnerability** から非公開で報告してください。

## Scope

This repository contains a setup script and configuration files for a personal
Debian kiosk machine. It runs as root during setup, so reports about anything
that could make `install.sh` do something unexpected (e.g. unsafe file handling,
untrusted sources) are especially welcome.

This is a personal, best-effort project. There is no guaranteed response time.

## Updates on installed machines

Machines set up with this repository receive Debian security updates
automatically through `unattended-upgrades`. Only official Debian repositories
are used (the browser is Debian's `firefox-esr`).
