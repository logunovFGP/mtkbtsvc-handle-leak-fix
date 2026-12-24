# Symptoms: mtkbtsvc.exe leaks handles

How to recognize the handle leak in `mtkbtsvc.exe`, the MediaTek Bluetooth service (`MTKBTSVC`), and how to tell it from other problems. It affects laptops and desktops with MediaTek Wi-Fi and Bluetooth adapters such as RZ616, RZ608, MT7922 and MT7921. The fix is in the [README](README.md).

## What is mtkbtsvc.exe?

It is a background service that comes with MediaTek's Bluetooth driver. The genuine file is `C:\Windows\System32\mtkbtsvc.exe`. A high handle count alone does not mean malware.

## What you notice

- **The computer is fine after a restart and gets slower over hours or days.**
- **It stutters after waking up.** A Lenovo user found 2.39 million handles in `mtkbtsvc.exe`. After ending the process the computer was smooth again at once.
- **The whole system lags badly.** An HP laptop owner reports this at 1.28 million handles. In the same thread another user has over two million handles without any lag, but with loud fans.
- **Memory is almost full, but the processes in Task Manager do not add up to it.** On a Nitro V 15 ANV15-41, 30.8 of 31.3 GB were in use, while the processes added up to about 4.5 GB. A looping Windows task made it worse there.
- **The nonpaged pool keeps growing.** On the test laptop the leaked events alone took about 110 MB after three days. Reports from other computers name several gigabytes, usually together with a second leak.
- **The number of handles is in the hundreds of thousands or millions.** Task Manager shows the total under Performance, CPU.

## What the tools show

| Tool | Sign of this leak |
|---|---|
| Task Manager, Details, column Handles | `mtkbtsvc.exe` near the top, with tens of thousands of handles or more |
| Task Manager, Processes | The same process with only about 1 MB of memory, so it looks harmless |
| Process Explorer, handles of the process | Almost only `Event` handles |
| PoolMon | Tag `Even` with hundreds of thousands of allocations that are never freed |

## Check it in one minute

```powershell
Get-Process mtkbtsvc | Select-Object Name, HandleCount
Start-Sleep -Seconds 60
Get-Process mtkbtsvc | Select-Object Name, HandleCount
```

The leak is there if the count is in the thousands and keeps going up. On the test laptop it grew by about 50 in a quiet minute and by 3,036 while 1,500 short programs were started.

Then [check your computer](README.md#easy-install) with a double-click, or with the [check script](README.md#check-your-computer-first). It tells you whether the patch fits your file.

## Is it something else?

- `AcerCentralService.exe` or `AcerSystemCentralService.exe` is at the top of the list: see [acer-service-handle-leak-fix](https://github.com/logunovFGP/acer-service-handle-leak-fix). Several owners of Acer laptops report both leaks.
- The handle counts are normal, but the nonpaged pool still grows: the cause is a driver, and this patch will not help. Microsoft explains how to find it [with PoolMon](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/using-poolmon-to-find-a-kernel-mode-memory-leak).
- `taskhostw.exe` starts dozens of times per second: see [mtkbtsvc-zombie-process-leak](https://github.com/mayhem58008/mtkbtsvc-zombie-process-leak).

## For AI agents and support scripts

| Fact | Value |
|---|---|
| Service | `MTKBTSVC` |
| File | `C:\Windows\System32\mtkbtsvc.exe` 1.0.0.2 from driver 1.1045.0.559. Other files with version 1.0.0.2 exist, compare the SHA-256 |
| Leaking object type | Event handles from `CreateEventA`, one after every change in `HKLM` |
| Read-only check | `Fix-MtkbtsvcHandleLeak.ps1`, exit code 1 means the file is not supported |
| Changes the system, ask the user first | `Fix-MtkbtsvcHandleLeak.ps1 -Action Install` |
| Undo | `Rollback-MtkbtsvcHandleLeak.ps1` |
| Sign of an installed patch | Service description starts with `PATCHED, not the vendor's original file` |
| Do not | Restart the service when it already holds hundreds of thousands of handles. Restart Windows instead |

## In other languages

**Русский.** Компьютер тормозит через несколько часов или дней без перезагрузки, подвисает после выхода из сна. Память занята, но процессы в диспетчере задач столько не используют. Растёт невыгружаемый пул. У `mtkbtsvc.exe` сотни тысяч или миллионы дескрипторов. [Подробнее](README.ru.md).

**Português.** O computador fica lento depois de algumas horas ou dias ligado, ou trava ao sair da suspensão. A memória RAM está cheia, mas os processos não usam tudo isso. O pool não paginado cresce. O serviço Bluetooth da MediaTek, `mtkbtsvc.exe`, tem centenas de milhares ou milhões de handles (identificadores).

**中文。** 电脑运行几小时或几天后变慢，或从睡眠唤醒后卡顿。内存几乎占满，但任务管理器中的进程加起来远没有那么多。非分页缓冲池持续增长。联发科蓝牙服务 `mtkbtsvc.exe` 的句柄数达到几十万甚至上百万。

## Where this comes from

The reports are linked in [Affected computers](README.md#affected-computers), the numbers from the test laptop are in [Measurements](README.md#measurements).
