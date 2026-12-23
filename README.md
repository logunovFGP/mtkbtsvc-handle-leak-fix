# mtkbtsvc.exe handle leak fix (MediaTek Bluetooth service)

[Русская версия](README.ru.md)

Binary patch for `mtkbtsvc.exe`, the MediaTek Bluetooth service `MTKBTSVC`. The service creates a new event handle after every change in the `HKLM` registry hive and never closes the old one. After a few days of uptime it holds close to a million handles.

This is an unofficial fix, not made or endorsed by MediaTek. No MediaTek files are included: the script changes a copy of the file that is already on your computer.

> **Status: early.** Checked in an emulator and in one live run of about 45 seconds on one laptop, where a Bluetooth mouse stayed connected. Long uptime, Bluetooth audio and sleep have not been tested yet.

## Supported file

The patch works **only** with this exact file. The script compares the SHA-256 and refuses everything else, even if a single byte differs.

| | `mtkbtsvc.exe` |
|---|---|
| File version | 1.0.0.2 |
| Bluetooth driver | 1.1045.0.559, dated 2025-10-15 |
| Size | 535,448 bytes |
| Original SHA-256 | `75D6F6BD28C23137B5D960DEF5578069578526344A351118639D4DE377FE5C75` |
| Patched SHA-256 | `A064293E610D6F781334FFC25F8882B59D91430CD86D45785534BAD20C7EB3A0` |

The file version alone is not enough: other drivers may carry a different file with the same number. Only the hash counts.

Written and tested on: Acer Nitro 16 AN16-41, RZ616 Bluetooth adapter (`USB\VID_0489&PID_E0E4`), Windows 11 26H2 build 26300.10251, x64.

## Check your computer first

Changes nothing and does not need administrator rights:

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

`Handles` in the same report shows the leak. The patched service held about 120 on the test laptop; tens of thousands means a leak.

## Install and roll back

In PowerShell opened as administrator. Bluetooth devices may drop out for a moment:

```powershell
powershell -ExecutionPolicy Bypass -File .\Fix-MtkbtsvcHandleLeak.ps1 -Action Install
powershell -ExecutionPolicy Bypass -File .\Fix-MtkbtsvcHandleLeak.ps1 -Action Uninstall
```

`Install` does the following:

1. Checks the file before it changes anything.
2. Puts a patched copy in `C:\Program Files\MtkbtsvcHandleLeakFix`. The original in `System32` stays as it is. The folder matters: the service runs as `SYSTEM`, so ordinary users must not be able to write there.
3. Points the service at the copy and restarts it. If it does not stay running, the old path and description come back.
4. Marks the service, so that you, an administrator or an AI agent can find out where the file came from:

```text
PATCHED, not the vendor's original file: handle leak fix v0.1.0. Source and rollback: https://github.com/logunovFGP/mtkbtsvc-handle-leak-fix
```

The mark is the service description, visible in `services.msc`. `patch-info.json` next to the patched file keeps the hashes, the original path and the original description. To list marked services:

```powershell
Get-CimInstance Win32_Service | Where-Object Description -like 'PATCHED*' | Format-List Name, Description, PathName
```

## The bug

The service watches two registry keys: its own `...\Services\MTKBTFilterX64\state\mtkbt\BTL0P4` and, because the first entry in its table has no key name, all of `HKLM` with every subkey. After each change it arms the watch again:

```c
RegOpenKeyExA(watch->root, watch->name, 0, KEY_READ, &watch->key);   // the old key is not closed
watch->event = CreateEventA(NULL, FALSE, FALSE, NULL);               // the old event is not closed
ResetEvent(watch->event);
RegNotifyChangeKeyValue(watch->key, TRUE, 5, watch->event, TRUE);
```

This is a reconstruction from the machine code, not MediaTek's source. Something writes to `HKLM` all the time, so the service leaks all the time. On the test laptop every process start cost two handles.

| Test laptop | Handles |
|---|---|
| Original, 77 hours after boot | 893,000 |
| Original, 45 seconds after a restart | 347 and growing |
| Patched, 46 seconds after a restart | 115 |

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

## Limits

- The patch breaks the file's digital signature. Windows still starts it by default, but Smart App Control, an application control policy or security software may block it.
- A Bluetooth driver update can point the service back at a new original. Run the check again after updates.
- Provided without warranty. Do not redistribute the patched `.exe`, it is MediaTek's.

## Related

- [mtkbtsvc-zombie-process-leak](https://github.com/mayhem58008/mtkbtsvc-zombie-process-leak): reports a leak in the same service with driver 1.1044.0.556 on an MT7921 adapter. It slows the leak down by turning off a scheduled task, or stops it by disabling the service.
- [acer-service-handle-leak-fix](https://github.com/logunovFGP/acer-service-handle-leak-fix): a similar leak in two Acer services, found on the same laptop.

## Search terms

mtkbtsvc.exe high handle count, mtkbtsvc handle leak, MTKBTSVC memory leak, MediaTek Bluetooth service handle leak, MediaTek Bluetooth nonpaged pool, RZ616 Bluetooth handle leak, MT7922 Bluetooth handle leak, MT7921 Bluetooth handle leak, hundreds of thousands of event handles, millions of handles Windows 11, утечка дескрипторов mtkbtsvc, утечка хендлов MediaTek Bluetooth, mtkbtsvc.exe 句柄泄漏, mtkbtsvc.exe 句柄溢出.

## License

[MIT](LICENSE) for the script and the documentation.
