# pfSense-pkg-speedtest

Run Ookla speed tests on each WAN of your pfSense firewall, and see the results on the dashboard.

[![build](https://github.com/jeffwnelson/pfsense-pkg-speedtest/actions/workflows/build.yml/badge.svg)](https://github.com/jeffwnelson/pfsense-pkg-speedtest/actions/workflows/build.yml)
[![release](https://img.shields.io/github/v/release/jeffwnelson/pfsense-pkg-speedtest)](https://github.com/jeffwnelson/pfsense-pkg-speedtest/releases/latest)
[![license](https://img.shields.io/github/license/jeffwnelson/pfsense-pkg-speedtest)](LICENSE)

## Features

- **One test per WAN.** The CLI binds to the selected gateway's interface address.
- **Dashboard widget.** Start a test with one click and see download, upload, ping and when it last ran.
- **Pass or fail.** Enter the speed your ISP sells you, and each result is marked pass, warn or fail against it.
- **Wrong-WAN check.** The widget flags a possible routing mismatch when the public IP matches another configured WAN.
- **Scheduled tests.** Run each gateway every 1, 3, 6 or 12 hours, or daily. Only one test runs at a time.
- **Built-in updater.** See new releases and their notes, then install, update or roll back from the GUI or the shell.

## Requirements

- pfSense CE 2.9 on amd64 (the package targets the FreeBSD 16 ABI)
- Internet access to `github.com` and `api.github.com` (package and updates) and `install.speedtest.net` (Ookla CLI)

## Install

1. Open the [latest release](https://github.com/jeffwnelson/pfsense-pkg-speedtest/releases/latest) and note its version number.
2. On the firewall, open **Diagnostics > Command Prompt** (or SSH in as root) and run the commands below, with `VERSION` set to that number:

```sh
VERSION='X.Y.Z'  # Replace X.Y.Z with the release number without the leading v
cd "$(mktemp -d)" &&
fetch https://github.com/jeffwnelson/pfsense-pkg-speedtest/releases/download/v$VERSION/pfSense-pkg-speedtest-$VERSION.pkg &&
fetch https://github.com/jeffwnelson/pfsense-pkg-speedtest/releases/download/v$VERSION/pfSense-pkg-speedtest-$VERSION.pkg.sha256 &&
sha256 -c "$(cut -d' ' -f1 pfSense-pkg-speedtest-$VERSION.pkg.sha256)" pfSense-pkg-speedtest-$VERSION.pkg && pkg-static add pfSense-pkg-speedtest-$VERSION.pkg
```

The install also downloads the Ookla Speedtest CLI and checks it against a pinned checksum. Using this package means you accept Ookla's [EULA](https://www.speedtest.net/about/eula) and [privacy policy](https://www.speedtest.net/about/privacy).

After the first install, use the **Updates** tab for new versions.

## Setup

Your account needs the **WebCfg - Services: Speedtest** privilege for the settings and widget.

1. Go to **Services > Speedtest > Gateways** and add a row for each WAN you want to test.
   - **Advertised download / upload:** the speeds your ISP sells you, in Mbps. Leave blank to skip the pass/fail check.
   - **Pass threshold:** how close to the advertised speed counts as a pass (default 80%).
   - **Server ID:** an Ookla server to always use. Leave blank to let Ookla pick.
   - **Interval:** how often to test automatically, or Off.
2. Add the **Speedtest** widget to the dashboard and click the play button next to a gateway.

### How results are rated

Both speeds use the lower of the download and upload ratings. Directions with no advertised speed are ignored. The calculation uses the measured speed before rounding the displayed percentage.

| Color | Meaning |
|---|---|
| Green (pass) | At or above the pass threshold |
| Yellow (warn) | Below the threshold, but at least 50% of the advertised speed |
| Red (fail) | Below 50% of the advertised speed |
| Gray | No advertised speed was entered, so there is nothing to compare |

The widget displays **egress?** if the public IP matches another configured gateway's interface address or last accepted public IP. Shared or reassigned addresses can cause false alarms. A wrong route can also go undetected if the other address is unknown.

### General settings

Found at **Services > Speedtest > General**:

- **Enable:** turn all tests on or off.
- **Result retention:** how many results to keep per gateway (default 500).
- **Show all gateways:** also list VPN and tunnel gateways.
- **Remove data on uninstall:** delete stored results when the package is removed.
- **Disable update check:** stop the daily check for new releases.
- **Ookla CLI version / Reinstall CLI:** reinstall the Ookla CLI if it is missing or broken.

## Scheduled tests

Each gateway with an interval gets its own cron job. The package adds, changes and removes these jobs for you when you save a settings page or delete a gateway row. The first job starts on the hour. Each additional job advances the minute by seven, wrapping at 60. Daily jobs run during the 03:00 hour. A scheduled run is skipped (and logged) if another test is already running or the package is disabled. Scheduled results show a clock icon in the widget.

If you rename or remove a gateway under **System > Routing**, delete its row on the Gateways tab too.

## Result history

The widget shows the latest result for each gateway. The package stores up to 500 results per gateway by default. To see the last ten records in chronological order, replace `WAN_DHCP` with the name shown in the widget and run this on the firewall.

```sh
tail -n 10 /var/db/speedtest/WAN_DHCP/history.jsonl
```

With RAM disks enabled, use `/usr/local/share/pfSense-pkg-speedtest/db` in place of `/var/db/speedtest`. Each line is a JSON record. Remove public IP addresses and result links before sharing records.

## Troubleshooting

- **Widget missing or empty** — Check the Speedtest privilege, add at least one IPv4 gateway on the Gateways tab, and check the widget’s gateway filters.
- **CLI missing** — Check DNS and HTTPS access to `install.speedtest.net`, then use **General > Reinstall CLI**. A failed candidate check leaves the existing binary in place.
- **Session expired** — Use the widget’s reload button to reload the dashboard and sign in again.
- **Test error** — Hover over the error for details. For an interface with no address, check its IPv4 configuration and link status.
- **Missing scheduled run** — Look for `speedtest:` in the system log. A busy or disabled test is skipped until its next scheduled time. The widget refreshes every minute while idle.

## Updates

The **Updates** tab shows your version, the latest release and what changed. Pick any version and click **Install** to update, or pick an older one to roll back. Each download is checked against its SHA-256 before it is installed. Your settings, gateways and results are kept.

The Updates page caches successful checks for an hour. If GitHub is unreachable, it shows any cached results and waits one minute before retrying. **Check now** bypasses the cache.

Once a day the package checks for a new release and shows a pfSense notice when one is out. It never installs anything on its own.

The same tools are available from the shell:

```sh
pfsense-speedtest version          # installed version
pfsense-speedtest check            # is there a newer release?
pfsense-speedtest list             # package versions among the 50 most recent releases
pfsense-speedtest update [version] # install the latest, or a given version
```

Installing updates from the GUI needs the **WebCfg - Services: Speedtest: Updates** privilege, which is separate from the one for the other Speedtest pages.

## Uninstall

```sh
pkg-static delete pfSense-pkg-speedtest
```

Stored results are kept unless **Remove data on uninstall** is checked. Results live under `/var/db/speedtest`, or `/usr/local/share/pfSense-pkg-speedtest/db` when RAM disks are enabled. Changing the RAM disk setting does not migrate old results.

## Building from source

The package is built and tested in a FreeBSD VM by GitHub Actions on every pull request. To build it yourself on FreeBSD:

```sh
pkg install -y hs-ShellCheck node php85 libxml2
sh tests/run.sh
sh build.sh 0.0.0
```

The package is written to `dist/`. The tests include a dry build that clears `dist/`. Use `SPEEDTEST_OFFLINE=1 sh tests/run.sh` to skip the real Ookla downloads. The installer replacement test still runs locally.

### CI checks

Pull requests run actionlint, PHPStan on the package libraries and Psalm taint analysis on the libraries and web pages. Psalm tracks existing findings for three JSON-encoded widget expressions in `.github/ci/psalm-baseline.xml`. Review changes to those expressions manually. The FreeBSD 15.1 VM installs and removes the package in a temporary root with the target ABI configured and hooks disabled. Test pfSense integration separately on FreeBSD 16.

For releases after v0.4.0, verify the downloaded package with the GitHub CLI.

```sh
gh attestation verify "pfSense-pkg-speedtest-$VERSION.pkg" --repo jeffwnelson/pfsense-pkg-speedtest
```

## Contributing

Issues and pull requests are welcome.

- Pull request titles must follow [Conventional Commits](https://www.conventionalcommits.org/) (for example `fix(widget): ...` or `feat: ...`). CI checks this.
- Each squash merge to `main` queues a release. Cocogitto derives the version from the commits since the previous tag. The release job tags the tested commit only after analysis, the FreeBSD build, installation checks and provenance attestation succeed. Release notes are published on GitHub without a separate commit to `main`.
- Please add or update tests in `tests/` with your change.

## Security

Please report security issues privately. See [SECURITY.md](SECURITY.md).

## License

[Apache-2.0](LICENSE)
