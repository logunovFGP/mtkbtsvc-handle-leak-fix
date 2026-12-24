# mtkbtsvc.exe holds millions of handles: the fix

<!-- {% comment %} The part up to the end mark is shown on GitHub only. The website has its own buttons and table. -->

**[Download the fix](https://github.com/logunovFGP/mtkbtsvc-handle-leak-fix/releases/latest/download/mtkbtsvc-handle-leak-fix.zip)** · [Website](https://logunovfgp.github.io/mtkbtsvc-handle-leak-fix/) · [Русская версия](README.ru.md)

[![Downloads](https://img.shields.io/github/downloads/logunovFGP/mtkbtsvc-handle-leak-fix/total?label=downloads&color=0b6a0b)](https://github.com/logunovFGP/mtkbtsvc-handle-leak-fix/releases) [![Visits](https://hits.sh/github.com/logunovFGP/mtkbtsvc-handle-leak-fix.svg?label=visits&color=005fb8)](https://hits.sh/github.com/logunovFGP/mtkbtsvc-handle-leak-fix/)

| `mtkbtsvc.exe` on the same laptop | Open handles |
|---|---|
| Original, after 3 hours | 57,951 |
| Original, after 77 hours | 892,811 |
| **With the patch, after 25 hours** | **115** |

<!-- {% endcomment %} -->

`mtkbtsvc.exe` is the Bluetooth service of MediaTek adapters such as RZ616, RZ608, MT7922 and MT7921. It has a bug. The service keeps taking *handles* from Windows, which are like tickets for the things a program uses, and never gives them back.

After a few days it can hold close to a million. They take up memory, and owners report that the computer gets slow or stutters until they restart it.

This free patch stops the leak. It is unofficial and not made by MediaTek.

## Contents

- [Do you have this problem?](#do-you-have-this-problem)
- [Fix it](#fix-it)
- [If Check says that the patch does not fit](#if-check-says-that-the-patch-does-not-fit)
- [Is it safe?](#is-it-safe)
- [Which computers have it?](#which-computers-have-it)
- [More](#more)

## Do you have this problem?

1. Open Task Manager with `Ctrl+Shift+Esc` and go to **Details**.
2. Right-click any column header, choose **Select columns** and tick **Handles**.
3. Find `mtkbtsvc.exe`. A few hundred handles are normal. **Tens of thousands or more mean that it leaks.**

Other signs:

- The computer is fine after a restart and slow again hours or days later.
- Memory is almost full, but the programs in Task Manager do not add up to it.
- `mtkbtsvc.exe` itself looks harmless, with only about 1 MB of memory.

The file comes with the Bluetooth driver, and the genuine one is `C:\Windows\System32\mtkbtsvc.exe`. Many handles alone do not mean a virus. [More symptoms and a one-minute test](SYMPTOMS.md).

## Fix it

**First look for a newer Bluetooth driver** on the website of your computer's maker. An official fix is better than this patch. No fixed version is known yet.

If the leak stays:

1. **[Download the ZIP file](https://github.com/logunovFGP/mtkbtsvc-handle-leak-fix/releases/latest/download/mtkbtsvc-handle-leak-fix.zip).**
2. Right-click it, choose **Extract All** and open the new folder.
3. Double-click **Check**. It changes nothing and tells you whether the patch fits your computer.
4. If it fits, double-click **Install**. Type `Y`, press Enter, and choose **Yes** when Windows asks for administrator rights. Bluetooth may drop out for a moment.
5. Restart the computer.

If **Check** or **Install** asks you to restart the computer first, do it. Restarting a service with so many handles could freeze Windows for minutes.

**To undo it,** double-click **Rollback** in the same folder.

**After every Windows or driver update,** double-click **Check** again. An update can remove the patch without any message.

**If Windows warns you** about an unknown publisher, that is because these files are not signed. If you downloaded them from this page, choose **More info**, then **Run anyway**, or just **Run**. Do not run copies from other websites.

## If Check says that the patch does not fit

The patch works with one exact file, from Bluetooth driver 1.1045.0.559. It refuses every other version, so that it cannot break anything.

- Restart the computer when it gets slow. That clears the handles for a while.
- [Open an issue](https://github.com/logunovFGP/mtkbtsvc-handle-leak-fix/issues) with your computer model and the text that **Check** shows. It helps to know which versions people have.

## Is it safe?

- **You can go back.** MediaTek's file stays where it is. The patch changes a copy, and **Rollback** restores the original service.
- **It does not guess.** The patch compares the checksum of your file and stops if a single byte differs.
- **What was tested:** one laptop, an Acer Nitro 16 AN16-41. It ran for 25 hours with a Windows restart before, a night of sleep in between, and Bluetooth music worked.
- **What was not tested:** several days without a restart, calls with a Bluetooth microphone, and hibernation. On the test laptop the Windows question about administrator rights is switched off, so that step was not tested either.
- **What can block it:** the patched file loses MediaTek's digital signature. Smart App Control or security software may refuse it.
- There is no warranty. The code is open, and you can [verify every changed byte](TECHNICAL.md#verify-it-yourself).

## Which computers have it?

The bug is in the Bluetooth driver, so it is not limited to one brand. Reports so far:

- Acer Nitro 16 AN16-41, Nitro V 15 ANV15-41 and ANV15-51
- Lenovo ThinkBook 16p 2025 and another Lenovo laptop
- An HP laptop
- Desktop PCs, for example with the MSI MAG B550 TOMAHAWK MAX WIFI board

[All reports with numbers and sources](TECHNICAL.md#affected-computers).

## More

- [Symptoms](SYMPTOMS.md): how to tell this leak from other problems
- [Technical details](TECHNICAL.md): the bug in the code, measurements, commands and the patch byte by byte
- [All versions](https://github.com/logunovFGP/mtkbtsvc-handle-leak-fix/releases)
- `AcerCentralService.exe` or `AcerSystemCentralService.exe` also has too many handles? Use the [fix for the Acer services](https://github.com/logunovFGP/acer-service-handle-leak-fix)

The script and the texts are free under the [MIT license](https://github.com/logunovFGP/mtkbtsvc-handle-leak-fix/blob/main/LICENSE). Please do not share the patched `.exe`, it belongs to MediaTek.
