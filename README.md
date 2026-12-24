# mtkbtsvc.exe handle leak fix (MediaTek Bluetooth service)

**[Download ZIP](https://github.com/logunovFGP/mtkbtsvc-handle-leak-fix/archive/refs/heads/main.zip)** · [Easy install](#easy-install) · [Русская версия](README.ru.md)

Binary patch for `mtkbtsvc.exe`, the MediaTek Bluetooth service `MTKBTSVC`. The service creates a new event handle after every change in the `HKLM` registry hive and never closes the old one. After a few days of uptime it holds close to a million handles.

This is an unofficial fix, not made or endorsed by MediaTek. No MediaTek files are included: the script changes a copy of the file that is already on your computer.

> **Status: early.** Checked in an emulator and installed on one laptop on 23 December 2026, and measured there. Afterwards a Bluetooth device was connected as before. The patch survives a Windows restart, and Bluetooth audio works. It also ran for 13 hours, including a night of sleep, without leaking. Several days of uptime have not been tested yet.

> [!WARNING]
> **An update can undo this patch.** Windows Update, a Bluetooth driver update or your laptop maker's update tool can replace the file or point the service back at MediaTek's own file. The leak then comes back without any message. After every such update, [run the check again](#check-your-computer-first).

## Contents

- [Symptoms](#symptoms)
- [Affected computers](#affected-computers)
- [Supported file](#supported-file)
- [Easy install](#easy-install)
- [Check your computer first](#check-your-computer-first)
- [Install and roll back](#install-and-roll-back)
- [The bug](#the-bug)
- [Measurements](#measurements)
  - [With the patch installed](#with-the-patch-installed)
  - [Original file, latest test: still leaking](#original-file-latest-test-still-leaking)
- [The patch](#the-patch)
- [Verify it yourself](#verify-it-yourself)
- [Known issues and limits](#known-issues-and-limits)
- [Related](#related)
- [Search terms](#search-terms)
- [License](#license)

## Symptoms

- `mtkbtsvc.exe` holds tens of thousands to millions of handles. To see it, open Task Manager, Details, right-click a column header, Select columns, Handles.
- The total number of handles (Task Manager, Performance, CPU) grows until you restart Windows or the service.
- The nonpaged pool grows (Task Manager, Performance, Memory).
- The computer gets slow or stutters, for example after waking up. Owners report this; it was not measured here.
- The process looks harmless in the process list, with about 1 MB of memory.

This shows the five processes with the most handles:

```powershell
Get-Process | Sort-Object HandleCount -Descending | Select-Object -First 5 Name, Id, HandleCount
```

More detail, a one-minute test and how to tell it from other leaks: [SYMPTOMS.md](SYMPTOMS.md).

## Affected computers

The service belongs to the Bluetooth driver, so the leak is not limited to one laptop brand.

| Computer | Adapter and driver | Handles in `mtkbtsvc.exe` | Source |
|---|---|---|---|
| **Acer Nitro 16 AN16-41** | RZ616 (MT7922), 1.1045.0.559 | 892,811 after 77 hours | [Measured here](#measurements), patch written and tested on it |
| **Acer Nitro V 15 ANV15-41** | MT7921, 1.1044.0.556 | 699,266 | [mtkbtsvc-zombie-process-leak](https://github.com/mayhem58008/mtkbtsvc-zombie-process-leak) (Russian) |
| **Acer Nitro V 15 ANV15-51** | MT7921, driver not stated | About 7,000 per hour | [Complaint to Acer Brazil](https://www.reclameaqui.com.br/acer-brasil/notebook-nitro-anv15-51-servicos-da-acer-com-vazamento-de-handles-e-o-controle-das-ventoinhas-depende-deles_KlyBy8u4Ep7acFNi/) (Portuguese) |
| **Lenovo ThinkBook 16p 2025, AMD** | not stated | 16,711,680, the most that one Windows process can hold | [Lenovo forum](https://club.lenovo.com.cn/thread-9569070-1-1.html) (Chinese) |
| Lenovo, model not stated | Lenovo's own driver | More than 2.39 million. Ending the process took the whole system from over 3 million to 170,000 | [PCBeta forum](https://bbs.pcbeta.com/forum.php?mod=viewthread&tid=2070315) (Chinese) |
| HP laptop, model not stated | factory system | 1.28 million | [LINUX DO forum](https://linux.do/t/topic/2483013) (Chinese) |
| **Desktop, MSI MAG B550 TOMAHAWK MAX WIFI** | RZ616, 1.1044.0.556 | 1,393,486 | [just-core notes](https://github.com/delebash/just-core/blob/main/docs/plans/2026-11-07-family-release.md) |
| PC with an RZ608 adapter | RZ608 (MT7921), 1.1044.0.556 | 464,317, up to 760,000 per hour | [claude-overclock](https://github.com/marloncodess/claude-overclock) |

The patch has been tried only on the first one. Driver 1.1044.0.556 has not been checked and may contain a different file, so let the check decide. If your computer is missing, [open an issue](https://github.com/logunovFGP/mtkbtsvc-handle-leak-fix/issues) with the output of the check.

**Try a newer driver first.** MediaTek's [1.1147 series](https://www.elevenforum.com/t/drivers-amd-mediatek-wifi-bluetooth.11384/page-7) is newer than every driver in this table. No public measurement was found that shows whether it fixes the leak. If your computer maker offers it, install it and watch the handle count. An official fix is better than this patch.

## Supported file

The patch works **only** with this exact file. The script compares the SHA-256 and refuses everything else, even if a single byte differs.

| | `mtkbtsvc.exe` |
|---|---|
| File version | 1.0.0.2 |
| Bluetooth driver | 1.1045.0.559, dated 2025-10-15 |
| Size | 535,448 bytes |
| Original SHA-256 | `75D6F6BD28C23137B5D960DEF5578069578526344A351118639D4DE377FE5C75` |
| Patched SHA-256 | `A064293E610D6F781334FFC25F8882B59D91430CD86D45785534BAD20C7EB3A0` |

The file version alone is not enough. [Another `mtkbtsvc.exe`](https://github.com/Adversarial-Detection-Engineering/ofndb/blob/main/data/generated/mtkbtsvc.exe.json) is known with the same version 1.0.0.2 and a different SHA-256, which starts with `c0001ac0`. Only the hash counts.

Written and tested on: Acer Nitro 16 AN16-41, RZ616 Bluetooth adapter (`USB\VID_0489&PID_E0E4`), Windows 11 26H2 build 26300.10251, x64.

## Easy install

You need no Git, no commands and no knowledge of PowerShell.

1. **[Download the ZIP file](https://github.com/logunovFGP/mtkbtsvc-handle-leak-fix/archive/refs/heads/main.zip).**
2. Right-click the ZIP file and choose **Extract All**. Open the new folder until you see the files `Check`, `Install` and `Rollback`.
3. Double-click **Check**. It changes nothing and tells you whether the patch fits your computer.
4. If it fits, double-click **Install**. Type `Y`, press Enter, and choose **Yes** when Windows asks for administrator rights. Bluetooth devices may drop out for a moment.
5. Restart the computer.

**To undo it,** double-click **Rollback** in the same folder. If you deleted the folder, download the ZIP file again.

**After every driver or Windows update,** run **Check** again, because an update can remove the patch.

**Windows may warn you** about an unknown publisher, because these files are not signed. If you downloaded them from this page, choose **More info**, then **Run anyway**, or just **Run**. Do not run copies from other websites. If Smart App Control blocks the files, the easy way does not work on your computer.

If **Check** or **Install** asks you to restart the computer first, do it: the service then holds so many handles that restarting it could freeze Windows for minutes.

## Check your computer first

This is the same check with commands, for technical users. It changes nothing and does not need administrator rights. Clone the repository, or go to the folder with the extracted ZIP file and run only the last line:

```powershell
git clone https://github.com/logunovFGP/mtkbtsvc-handle-leak-fix
cd mtkbtsvc-handle-leak-fix
powershell -ExecutionPolicy Bypass -File .\Fix-MtkbtsvcHandleLeak.ps1
```

| Verdict | Meaning |
|---|---|
| `SUPPORTED, not patched` | Exactly the file this patch was written for |
| `NOT SUPPORTED, do not patch` | Another version. The script exits with code 1 and will refuse to install |
| `PATCHED` | The patched copy is in use |
| `PATCH OVERWRITTEN by an update, this file is SUPPORTED` | An update brought back the same MediaTek file. Install again |
| `PATCH OVERWRITTEN by an update, the new file is NOT SUPPORTED` | An update brought a new MediaTek file. The patch cannot be used with it. Run the rollback script to clear the mark, then watch the handle count to see whether MediaTek fixed the leak |
| `PATCHED, but an update replaced the original file` | The patched copy of the old version is still in use. Run the rollback script, then check again |
| `FILE MISSING` | The service points to a file that is gone, for example because the patch folder was deleted. Run the rollback script |

`Handles` in the same report shows the leak. The patched service held about 120 on the test laptop; tens of thousands means a leak.

## Install and roll back

Without commands: [Easy install](#easy-install). With commands, open PowerShell as administrator and first go to the folder with the files, because the window usually opens in `C:\Windows\System32`: `cd "C:\path\to\mtkbtsvc-handle-leak-fix"`. Then run this command. Bluetooth devices may drop out for a moment:

```powershell
powershell -ExecutionPolicy Bypass -File .\Fix-MtkbtsvcHandleLeak.ps1 -Action Install
```

To undo it:

```powershell
powershell -ExecutionPolicy Bypass -File .\Rollback-MtkbtsvcHandleLeak.ps1
```

`Install` does the following:

1. Checks the file before it changes anything.
2. Puts a patched copy in `C:\Program Files\MtkbtsvcHandleLeakFix`. The original in `System32` stays as it is. The folder matters: the service runs as `SYSTEM`, so ordinary users must not be able to write there.
3. Points the service at the copy and restarts it. If it does not stay running, the old path and description come back.
4. Marks the service, so that you, an administrator or an AI agent can find out where the file came from:

```text
PATCHED, not the vendor's original file: handle leak fix v0.2.0. Source and rollback: https://github.com/logunovFGP/mtkbtsvc-handle-leak-fix
```

The mark is the service description, visible in `services.msc`. `patch-info.json` next to the patched file keeps the hashes, the original path and the original description. To list marked services:

```powershell
Get-CimInstance Win32_Service | Where-Object Description -like 'PATCHED*' | Format-List Name, Description, PathName
```

[`Rollback-MtkbtsvcHandleLeak.ps1`](Rollback-MtkbtsvcHandleLeak.ps1) does the following:

- Restores the original path and description that `Install` saved, then restarts the service.
- If `patch-info.json` is lost or damaged, finds MediaTek's original file by its SHA-256.
- If an update has already replaced the patch, keeps the updated path and only restores the description.
- Does nothing to a service that is not patched.

Roll back before you install a Bluetooth driver update yourself.

## The bug

The service watches two registry keys: its own `...\Services\MTKBTFilterX64\state\mtkbt\BTL0P4` and, because the first entry in its table has no key name, all of `HKLM` with every subkey. After each change it arms the watch again:

```c
RegOpenKeyExA(watch->root, watch->name, 0, KEY_READ, &watch->key);   // the old key is not closed
watch->event = CreateEventA(NULL, FALSE, FALSE, NULL);               // the old event is not closed
ResetEvent(watch->event);
RegNotifyChangeKeyValue(watch->key, TRUE, 5, watch->event, TRUE);
```

This is a reconstruction from the machine code, not MediaTek's source. Something writes to `HKLM` all the time, so the service leaks all the time. How fast depends on what else runs on the computer.

## Measurements

Handles held by the original service on the Nitro 16 AN16-41:

| Time since the service started | Handles |
|---|---|
| 45 seconds | 347 |
| 8 minutes | 2,640 |
| 1 hour 9 minutes | 15,917 |
| 2 hours 44 minutes | 52,213 |
| 3 hours | 57,951 |
| 76.9 hours | 892,811 |
| Average per hour over 76.9 hours | about 11,600 |
| **Patched, 46 seconds** | **115** |

The rows come from three separate runs on 22 and 23 December 2026, so they do not form one curve.

- After 76.9 hours Windows held 992,942 event objects, which took 121 MB of nonpaged pool. `mtkbtsvc.exe` alone had 892,294 handles at that moment.
- Starting 1,500 short processes in 37 seconds added 3,036 handles, two per process. The trigger is the registry change, not the process itself: on [another PC](https://github.com/marloncodess/claude-overclock) 439 process starts added none.
- In a quiet minute the service gained about 50 handles, one to four at a time.
- Two other reports counted the handles by type and found almost only events, as here: [96,002 of 96,088](https://github.com/marloncodess/claude-overclock) and [16,856 of 16,944](https://github.com/delebash/just-core/blob/main/docs/plans/2026-11-07-family-release.md).
- The effect on speed and battery life was not measured.

### With the patch installed

Version 0.2.0, installed on 23 December 2026 on the same laptop with about 370 running processes:

| Time since the service started | Handles |
|---|---|
| 1.3 minutes, with 500 program starts in between | 115 |
| 2.3 minutes | 115 |
| 4.6 minutes | 115 |
| 8 minutes | 113 |

The count no longer grows.

One run of 13 hours, after the Windows restart on 23 December 2026. The laptop slept for 8 hours 36 minutes of it, between the last two rows:

| Time since the service started | Handles |
|---|---|
| 2 minutes | 117 |
| 26 minutes | 115 |
| 1 hour 43 minutes | 115 |
| 2 hours 2 minutes | 115 |
| 13 hours 2 minutes, after a night of sleep | 115 |

### Original file, latest test: still leaking

Tested on 23 December 2026 on Windows 11 build 26300.10251, driver 1.1045.0.559, right after a restart:

| Time since the service started | Handles |
|---|---|
| 2.8 minutes | 5,181 |
| 4.0 minutes | 5,828 |
| 6.2 minutes | 7,762 |
| 8.8 minutes | 8,606 |
| Growth in the last 50 seconds | +223 |

Before the restart Windows Update had installed `Acer Incorporated Extension Driver Update (1.2.112.0)`. It does not contain the Bluetooth driver: `mtkbtsvc.exe` kept the same version and SHA-256, so the patch still fits.

## The patch

The key and the event from service start are still valid, so there is no need to open them again. Seven bytes at file offset `0x97C` make the code load the existing event and jump straight to `ResetEvent`:

```asm
; before, 14000157A                    ; after
mov  rcx, [rdi]                        mov  rax, [rdi+18h]   ; the existing event
mov  [rsp+20h], rsi                    jmp  14000160A        ; ResetEvent, RegNotifyChangeKeyValue
call [RegOpenKeyExA]
...
call [CreateEventA]
```

The service still wakes up on every `HKLM` change. The patch removes the leak, not the wakeups.

## Verify it yourself

`Build` writes the patched file to a folder and does not touch the service:

```powershell
powershell -ExecutionPolicy Bypass -File .\Fix-MtkbtsvcHandleLeak.ps1 -Action Build -OutputFolder .\patched
Get-FileHash .\patched\mtkbtsvc.exe
```

- **Hash:** compare it with the table above.
- **Bytes:** `fc.exe /b C:\Windows\System32\mtkbtsvc.exe .\patched\mtkbtsvc.exe` must list seven bytes, `97C` to `982`.
- **Behaviour:** [`verify/emulate.py`](verify/emulate.py) runs the function in an emulator. For six registry changes the original makes 12 calls that open something, the patched file makes none.

```powershell
uv run --with pefile --with unicorn verify/emulate.py C:\Windows\System32\mtkbtsvc.exe .\patched\mtkbtsvc.exe
```

## Known issues and limits

- The double-click files were tested on 24 December 2026 with a harmless stand-in for the patch script, in 32 situations. With the real services, only **Check** was run. User Account Control is switched off on the test laptop, so the administrator prompt itself has not been tested yet.
- Windows restart with the patch, tested on 23 December 2026: the service started from the patched file and the handle count did not grow, 117 handles 2 minutes after its start and 113 after 5 minutes.
- Bluetooth audio with the patch, tested on 23 December 2026: Galaxy Buds2 played music in stereo (AAC, 48 kHz) and reconnected several times. The service stayed at 113 handles, and Windows logged no Bluetooth or audio errors.
- Short sleep with the patch, tested on 24 December 2026: after 11 seconds of Modern Standby the service kept running with 113 to 115 handles, and the earbuds were connected.
- Night of sleep with the patch, tested on 24 December 2026: after 13 hours of uptime, 8 hours 36 minutes of them in Modern Standby with the lid closed, the service was still the same process and held 113 to 115 handles. Without the patch it held 57,951 after only 3 hours. Windows logged no service errors during the night. No Bluetooth device was connected at the check after waking up. Windows pauses most work in standby, so the 4 hours 25 minutes awake are the stronger part of this test.
- Not tested yet: several days of uptime with the patch, calls with a Bluetooth microphone, and hibernation.
- If the service already holds hundreds of thousands of handles, restart Windows before you install or roll back. Both restart the service, and one [report](https://github.com/mayhem58008/mtkbtsvc-zombie-process-leak) warns that this can freeze Windows for minutes.
- The patch breaks the file's digital signature. Windows still starts it by default, but Smart App Control, an application control policy or security software may block it.
- An update can undo the patch, see the warning at the top.
- Provided without warranty. Do not redistribute the patched `.exe`, it is MediaTek's.

## Related

- Every report found so far is linked in [Affected computers](#affected-computers). No statement from MediaTek was found.
- [mtkbtsvc-zombie-process-leak](https://github.com/mayhem58008/mtkbtsvc-zombie-process-leak) slows the leak down by turning off a scheduled task, or stops it by disabling the service. It describes the leaked handles as process handles; here they are events.
- [claude-overclock](https://github.com/marloncodess/claude-overclock) can restart the service on a schedule.
- [acer-service-handle-leak-fix](https://github.com/logunovFGP/acer-service-handle-leak-fix): a similar leak in two Acer services, found on the same laptop.

## Search terms

mtkbtsvc.exe high handle count, mtkbtsvc.exe memory leak, mtkbtsvc handle leak, what is mtkbtsvc.exe, MTKBTSVC memory leak, MediaTek Bluetooth service handle leak, MediaTek Bluetooth nonpaged pool, RZ616 Bluetooth handle leak, RZ608 Bluetooth handle leak, MT7922 Bluetooth handle leak, MT7921 Bluetooth handle leak, MediaTek Bluetooth driver 1.1044.0.556 leak, MediaTek Bluetooth driver 1.1045.0.559 leak, hundreds of thousands of event handles, millions of handles Windows 11, RAM full but no process uses it, Lenovo ThinkBook 16p handle leak, HP laptop mtkbtsvc, Acer Nitro V 15 mtkbtsvc.

Утечка дескрипторов mtkbtsvc, утечка хендлов MediaTek Bluetooth. Vazamento de handles mtkbtsvc.exe, serviço Bluetooth MediaTek. mtkbtsvc.exe 句柄泄漏, mtkbtsvc.exe 句柄溢出, 联发科 蓝牙 句柄数 过高. mtkbtsvc 핸들 누수.

## License

[MIT](LICENSE) for the script and the documentation.
