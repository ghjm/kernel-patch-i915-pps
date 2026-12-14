# i915 eDP reproduction logs

These captures are from a Dell Precision 5680 with a Dell WD25TB5 dock.
All seven boots used `drm.debug=0x1e`. The Fedora captures used
`7.2.11-300.fc45.x86_64`. The upstream reproduction used
`7.4.0-rc6-drm-tip-repro+` at drm-tip commit
`7d1d3796a8f238e6e4208dce03535189b2e6211e`. The patched drm-tip test
used the same base with commits `020ddf6409a2` and `ab4cd80f6dd3`,
built as `7.4.0-rc6-drm-tip-repro-i915-pps-v1`.
The v2 test used drm-tip base `28a267bdafae334b83ffd9aed878725e8dd6a71a`
with commits `9100bc40b671` and `19fde3240ed4`, built as
`7.4.0-rc6-drm-tip-repro-i915-pps-v2`.
The v3 test used the same v2 tree with the additional fallback for BIOS
VDD cleanup, built as `7.4.0-rc6-drm-tip-repro-i915-pps` (build #5).

| Log | Capture | Later event windows |
| --- | --- | --- |
| [`i915-drm-tip-lid-closed.log`](i915-drm-tip-lid-closed.log) | Unpatched drm-tip, booted docked with the lid closed. DDI A selects PPS 1, rejects it as unusable, and drops eDP. The built-in screen stays black after opening the lid and undocking. The log also captures redocking. | 135–170 s |
| [`i915-drm-tip-patched-lid-closed.log`](i915-drm-tip-patched-lid-closed.log) | drm-tip with both submission patches, booted docked with the lid closed. DDI A falls back to PPS 0, waits 210 ms before the first AUX read, and trains the internal link at 2.7 Gb/s per lane over two lanes. The external display initialized normally, and the built-in panel rendered on lid open and stayed usable after undocking. The log also captures redocking. | 6–65 s |
| [`i915-drm-tip-v2-lid-closed.log`](i915-drm-tip-v2-lid-closed.log) | Rebased drm-tip with both v2 patches, booted docked with the lid closed. DDI A falls back to PPS 0, waits 210 ms before reading DPCD over AUX, and trains eDP at 2.7 Gb/s per lane over two lanes. The log shows successful eDP link training before undocking, after undocking, and after redocking. | 6–65 s |
| [`i915-drm-tip-v3-lid-closed.log`](i915-drm-tip-v3-lid-closed.log) | Docked lid-closed boot with v3. DDI A falls back to PPS 0 and waits 210 ms for AUX. eDP trains at 2.7 Gb/s per lane over two lanes before undocking, after undocking, and after redocking. DDI B reports PPS 1 as its initial sequencer and turns off BIOS-enabled VDD. This exercises the initial assignment path. The new last-resort cleanup path was tested in simulation. | 6–65 s |
| [`i915-fedora-lid-closed.log`](i915-fedora-lid-closed.log) | Stock Fedora driver, booted docked with the lid closed. DDI A selects PPS 1 and drops eDP. | 25–56 s |
| [`i915-fedora-lid-open.log`](i915-fedora-lid-open.log) | Stock Fedora driver, booted docked with the lid open. DDI A selects PPS 0 and the built-in panel trains successfully at 2.7 Gb/s per lane over two lanes. | 6–12 s |
| [`i915-fedora-patched-200ms.log`](i915-fedora-patched-200ms.log) | Fedora driver with the PPS fallback fix and the 200 ms diagnostic wait. The lid was closed at boot. DDI A selects PPS 0, waits before the first AUX read, and trains at 2.7 Gb/s per lane over two lanes. The later window includes an undock and redock. | 17–36 s and 9045–9065 s |

## How the logs were trimmed

Each file was exported from the kernel journal using
`journalctl -k -b <boot-id> -o short-monotonic --no-pager`. All timestamped
records through 6 seconds after boot were retained. After that, only selected
records in the windows above were kept. These include DDI A and eDP power,
DPCD, and link-training messages, DisplayPort connector status changes,
selected modeset errors, and dock disconnect and identification messages.
Times are monotonic seconds since boot.

The retained records keep their original timestamps, text, and order. Header
lines beginning with `#` mark the trim and the start of the later events. The
200 ms capture went from about 364 MiB to 662 KiB.

For all three patched drm-tip tests, the later window keeps DDI A and eDP-1
records, external DP connector status and link-training messages, lid
messages, and dock USB and Thunderbolt identification and disconnect
records. Filtering reduced v1 from 3.6 MiB to 647 KiB and v2 from
3.0 MiB to 630 KiB. The v3 capture went from 4.5 MiB to 635 KiB.
