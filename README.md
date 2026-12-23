# FrostTune

FrostTune is a single-file PowerShell 5.1+ / WPF utility for transparent Windows configuration and hardware reporting.

> **Status: experimental / not yet validated on a range of Windows hardware.** Review the script before running it elevated. No FPS increase is guaranteed.

## What it does

- Uses a dark WPF interface with Turkish and English labels.
- Collects CPU, GPU, RAM-module, disk and PCI display/network device information.
- Provides optional CORE, PRO and EXTREME actions.
- Saves registry and service start-mode snapshots to `%ProgramData%\FrostTune\state.json` before changing those values.
- Writes an activity log and provides a Restore All action.
- Moves selected older cache files to a quarantine directory instead of permanently deleting them.
- Treats MSI mode as report-only in v1; it does not force driver interrupt settings.
- Offers a generic HTTPS license API contract which must be adapted to a real provider before paid packages can be used.

## Important safety notes

- A Windows System Restore point is best-effort and is not a full-system backup. Windows may prevent another restore point within 24 hours.
- Registry/service restoration is limited to the settings FrostTune records. Service delayed-start metadata, third-party changes made afterward, locked files, and external driver/firmware behavior may not be perfectly reversible.
- BCD adjustments are optional, BitLocker guarded, and can still require recovery media if Windows fails to boot. Keep a separate recovery method.
- TCP/Nagle, Multimedia SystemProfile and Ultimate Performance changes are workload-dependent and may not improve latency or FPS. Test before/after in the same game and scenario.
- HAGS availability and benefit depend on Windows build, GPU, driver and game.
- RAM module count does not prove whether memory is running in single- or dual-channel mode. Confirm channel mode in BIOS/UEFI or a trusted hardware tool.
- Standard WMI data does not provide reliable CPU temperature readings on every motherboard.
- Do not execute a remote script through `irm | iex` unless you have reviewed and verified the exact source and release hash. Prefer downloading the script, inspecting it, and running it locally.

## Requirements

- Windows 10/11 client
- Windows PowerShell 5.1
- Administrator rights for configuration actions
- WPF support (not PowerShell 7 on non-Windows platforms)

## Run

Recommended review-first workflow:

1. Open the `FrostTune.ps1` file on GitHub and inspect it.
2. Download the file from the repository.
3. Verify the SHA-256 hash published with the release.
4. Run from Windows PowerShell 5.1. The script requests elevation and STA mode when needed.

The convenience bootstrap URL, once the file is published, is:

```powershell
irm https://raw.githubusercontent.com/Emirrses/FrostTune/main/FrostTune.ps1 | iex
```

This command executes the current contents of the default branch and should not be treated as a pinned or immutable release.

## State and recovery

State, language preference, logs and cache quarantine are stored under:

```text
%ProgramData%\FrostTune\
```

Use **Tümünü Geri Al / Restore All** from the application to restore journaled registry/service/power/BCD entries and to move quarantined files back where the original path is free. Inspect the activity log and `state.json` after any warning. Do not delete the state directory while changes are applied.

## Licensing

The client includes placeholders for Shopier URLs and a generic HTTPS JSON validation endpoint. It is **not a complete KeyAuth integration**. Do not embed seller/master secrets in a public PowerShell script. A production license system should validate keys server-side and bind delivery to an order securely.

## Contributing

Please open an issue with Windows edition/build, hardware details, exact steps and logs. Do not post license keys, personal data or machine identifiers.

## License

MIT. See [LICENSE](LICENSE).
