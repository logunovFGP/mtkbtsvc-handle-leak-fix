# Исправление утечки хендлов в mtkbtsvc.exe (служба MediaTek Bluetooth)

[English version](README.md)

Бинарный патч для `mtkbtsvc.exe`, службы MediaTek Bluetooth `MTKBTSVC`. После каждого изменения в разделе реестра `HKLM` служба создаёт новое событие, а старое не закрывает. За несколько дней работы набирается почти миллион хендлов.

Исправление неофициальное, MediaTek к нему отношения не имеет. Файлов MediaTek здесь нет: скрипт меняет копию файла, который уже есть на компьютере.

> **Статус: ранняя версия.** Проверено в эмуляторе и одним живым запуском примерно на 45 секунд на одном ноутбуке, Bluetooth-мышь оставалась подключена. Долгая работа, звук по Bluetooth и сон ещё не проверены.

## Поддерживаемый файл

Патч подходит **только** к этому файлу. Скрипт сверяет SHA-256 и отказывается работать с любым другим, даже если отличается один байт.

| | `mtkbtsvc.exe` |
|---|---|
| Версия файла | 1.0.0.2 |
| Драйвер Bluetooth | 1.1045.0.559 от 15.10.2025 |
| Размер | 535 448 байт |
| SHA-256 оригинала | `75D6F6BD28C23137B5D960DEF5578069578526344A351118639D4DE377FE5C75` |
| SHA-256 после патча | `A064293E610D6F781334FFC25F8882B59D91430CD86D45785534BAD20C7EB3A0` |

Одной версии файла мало: в других драйверах под тем же номером может быть другой файл. Решает только хеш.

Написано и проверено на Acer Nitro 16 AN16-41, адаптер RZ616 Bluetooth (`USB\VID_0489&PID_E0E4`), Windows 11 26H2, сборка 26300.10251, x64.

## Сначала проверь свой компьютер

Ничего не меняет, права администратора не нужны:

```powershell
git clone https://github.com/logunovFGP/mtkbtsvc-handle-leak-fix
cd mtkbtsvc-handle-leak-fix
powershell -ExecutionPolicy Bypass -File .\Fix-MtkbtsvcHandleLeak.ps1
```

| Вердикт | Что значит |
|---|---|
| `SUPPORTED, not patched` | Ровно тот файл, для которого написан патч |
| `NOT SUPPORTED, do not patch` | Другая версия. Скрипт завершится с кодом 1 и откажется устанавливать |
| `PATCHED` | Уже работает пропатченная копия |

Поле `Handles` в том же отчёте показывает утечку. У пропатченной службы на тестовом ноутбуке их было около 120, десятки тысяч означают утечку.

## Установка и откат

В PowerShell, запущенном от имени администратора. Устройства Bluetooth могут на мгновение отвалиться:

```powershell
powershell -ExecutionPolicy Bypass -File .\Fix-MtkbtsvcHandleLeak.ps1 -Action Install
powershell -ExecutionPolicy Bypass -File .\Fix-MtkbtsvcHandleLeak.ps1 -Action Uninstall
```

Что делает `Install`:

1. Проверяет файл до первого изменения.
2. Кладёт пропатченную копию в `C:\Program Files\MtkbtsvcHandleLeakFix`. Оригинал в `System32` не меняется. Папка выбрана не случайно: служба работает с правами `SYSTEM`, поэтому обычный пользователь не должен иметь права туда писать.
3. Направляет службу на копию и перезапускает её. Если служба не удержалась, прежние путь и описание возвращаются.
4. Помечает службу, чтобы человек или ИИ-агент мог найти источник файла:

```text
PATCHED, not the vendor's original file: handle leak fix v0.1.0. Source and rollback: https://github.com/logunovFGP/mtkbtsvc-handle-leak-fix
```

Пометка стоит в описании службы, её видно в `services.msc`. Рядом с файлом лежит `patch-info.json`: хеши, исходный путь и исходное описание. Найти помеченные службы:

```powershell
Get-CimInstance Win32_Service | Where-Object Description -like 'PATCHED*' | Format-List Name, Description, PathName
```

## В чём ошибка

Служба следит за двумя ключами реестра: своим `...\Services\MTKBTFilterX64\state\mtkbt\BTL0P4` и всем `HKLM` со всеми подразделами, потому что у первой записи в её таблице нет имени ключа. После каждого изменения она включает слежение заново:

```c
RegOpenKeyExA(watch->root, watch->name, 0, KEY_READ, &watch->key);   // старый ключ не закрыт
watch->event = CreateEventA(NULL, FALSE, FALSE, NULL);               // старое событие не закрыто
ResetEvent(watch->event);
RegNotifyChangeKeyValue(watch->key, TRUE, 5, watch->event, TRUE);
```

Это восстановлено по машинному коду, а не взято из исходников MediaTek. В `HKLM` постоянно кто-то пишет, поэтому и утечка идёт постоянно. На тестовом ноутбуке каждый запуск процесса стоил двух хендлов.

| Тестовый ноутбук | Хендлов |
|---|---|
| Оригинал, 77 часов после загрузки | 893 000 |
| Оригинал, 45 секунд после перезапуска | 347, число растёт |
| С патчем, 46 секунд после перезапуска | 115 |

## Что меняет патч

Ключ и событие, созданные при старте службы, остаются рабочими, открывать их заново незачем. Семь байт по смещению `0x97C` заставляют код взять готовое событие и сразу перейти к `ResetEvent`:

```asm
; было, 14000157A                      ; стало
mov  rcx, [rdi]                        mov  rax, [rdi+18h]   ; готовое событие
mov  [rsp+20h], rsi                    jmp  14000160A        ; ResetEvent, RegNotifyChangeKeyValue
call [RegOpenKeyExA]
...
call [CreateEventA]
```

Служба по-прежнему просыпается на каждое изменение в `HKLM`. Патч убирает утечку, но не эти пробуждения.

## Как проверить самому

`Build` кладёт пропатченный файл в папку и не трогает службу:

```powershell
powershell -ExecutionPolicy Bypass -File .\Fix-MtkbtsvcHandleLeak.ps1 -Action Build -OutputFolder .\patched
Get-FileHash .\patched\mtkbtsvc.exe
```

- **Хеш:** сравни с таблицей выше.
- **Байты:** `fc.exe /b C:\Windows\System32\mtkbtsvc.exe .\patched\mtkbtsvc.exe` должен показать семь байт, с `97C` по `982`.
- **Поведение:** [`verify/emulate.py`](verify/emulate.py) выполняет функцию в эмуляторе. На шесть изменений реестра оригинал делает 12 вызовов, которые что-то открывают, пропатченный файл ни одного.

```powershell
uv run --with pefile --with unicorn verify/emulate.py C:\Windows\System32\mtkbtsvc.exe .\patched\mtkbtsvc.exe
```

## Ограничения

- Патч ломает цифровую подпись файла. По умолчанию Windows его запускает, но Smart App Control, политика контроля приложений или защитная программа могут заблокировать.
- Обновление драйвера Bluetooth может вернуть службу на новый оригинал. После обновлений запусти проверку ещё раз.
- Гарантий нет. Не распространяй пропатченный `.exe`: это файл MediaTek.

## Связанное

- [mtkbtsvc-zombie-process-leak](https://github.com/mayhem58008/mtkbtsvc-zombie-process-leak): утечка в той же службе с драйвером 1.1044.0.556 на адаптере MT7921. Там её замедляют, выключая задачу планировщика, или убирают вместе со службой.
- [acer-service-handle-leak-fix](https://github.com/logunovFGP/acer-service-handle-leak-fix): похожая утечка в двух службах Acer, найдена на том же ноутбуке.

## Лицензия

[MIT](LICENSE) на скрипт и документацию.
