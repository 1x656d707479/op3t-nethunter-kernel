# Ядро Kali NetHunter для OnePlus 3 / 3T — LineageOS 22.2 (Android 15)

Краткое описание по‑русски. Полная версия — в [README.md](README.md) (на
английском).

Это ядро **Kali NetHunter** для **OnePlus 3 / 3T** (`oneplus3` / `oneplus3t`,
msm8996) на **LineageOS 22.2 (Android 15)**, ядро **4.4.302‑perf+**.
Официального ядра NetHunter для этого аппарата под 4.4 / Android 15 нет: ядро из
комплекта NetHunter (`los-ten`) — версии 3.18 и **падает в kernel panic** на
этой прошивке. Здесь ядро LineageOS `op3-22.2` пересобрано с опциями NetHunter
так, чтобы оно загружало именно эту прошивку, плюс добавлены вспомогательные
скрипты и документация.

> В репозитории **только** исходники: патчи, конфиг, скрипты, документация.
> Никаких прошивок, образов и проприетарных бинарников. Ничего не
> загружается, не прошивается и никуда не логинится. Собирайте сами и сначала
> проверяйте через `fastboot boot` (только в ОЗУ).

## Что внутри
- Чистая серия патчей `patches/0001`–`0016` поверх ветки **`op3-22.2`**
  (`arvedviehweger/android_kernel_oneplus_msm8996`, базовый коммит `96c1bdd7`).
- Фрагмент конфигурации `config/nethunter.config` (mac80211 + инъекция, USB‑HID/
  ACM/EEM gadget, драйверы внешних USB Wi‑Fi/BT/CAN модулями, NFS и т.д.).
- Скрипты сборки/упаковки `scripts/` (Linux/WSL2, clang 19, `LLVM=1 LLVM_IAS=1`).
- Рецепт упаковки AnyKernel3 (`anykernel3/`).
- Служебные скрипты Magisk `service.d` (`magisk/service.d/`): USB‑HID gadget,
  bind‑монтирование chroot, bluebinder, авто‑загрузка модулей адаптеров.
- Документация `docs/`: NFC, USB Arsenal, Bluetooth/Wi‑Fi, тач‑кнопки S1302,
  фикс хотспота и честный список ограничений.

## Сборка (кратко)
Нужен Linux/WSL2 и **clang ≥ 19** (эталон — AOSP `clang-r536225`, clang 19.0.1).
```bash
GIT_TERMINAL_PROMPT=0 git clone --depth=1 -b op3-22.2 \
  https://github.com/arvedviehweger/android_kernel_oneplus_msm8996.git kernel
./scripts/apply-patches.sh "$PWD/kernel"
export KSRC="$PWD/kernel" OUT="$PWD/out" CLANG="$HOME/clang-r536225"
source scripts/env.sh
scripts/build.sh
```
**Ограничение размера:** `image_size` ядра не должно превышать **33 030 144
байт**, иначе телефон зависнет на логотипе без логов. Эталонная сборка v3 —
`32 231 424` (запас ≈798 КБ). **Новые драйверы — только модулями (`=m`).**

## Упаковка boot‑образа (замена только ядра)
Безопаснее не собирать boot с нуля, а заменить секцию ядра в готовом `boot.img`
(стоковом или пропатченном Magisk), сохранив ramdisk, заголовок, cmdline и
адреса байт‑в‑байт:
```bash
scripts/repack-boot.sh  base-boot.img  out/arch/arm64/boot/Image.gz-dtb  new-boot.img
python3 scripts/verify_bootimg.py out/arch/arm64/boot/Image.gz-dtb base-boot.img new-boot.img
```

## Сначала безопасная проверка (`fastboot boot` — только ОЗУ, без прошивки)
```bash
fastboot boot new-boot.img      # загрузка ядра в ОЗУ; плохое ядро = просто перезагрузка
adb shell uname -a              # ожидается 4.4.302-perf+ ... op3t-nethunter
```
Прошивать «насовсем» — только после чистой загрузки через `fastboot boot`.

## Установка Kali NetHunter поверх этого ядра
Сам NetHunter ставится **модулем Magisk**, из официального zip устройства, но
**без его ядра** (вариант **NOKERNEL**):
1. LOS 22.2 → Magisk → первая загрузка.
2. Прошить/`fastboot boot` это ядро, затем **Magisk → Install → Direct Install**
   (Magisk патчит только ramdisk, ядро остаётся наше).
3. Поставить NOKERNEL‑zip модулем Magisk:
   ```
   su -c 'magisk --install-module /sdcard/kali-nethunter-<...>-nokernel.zip'
   ```
   и перезагрузиться. Если есть только полный zip — после него снова прошейте
   это ядро (или подмените в zip `kernel-nethunter.zip` нашим AK3‑zip).
4. Открыть приложение NetHunter, при необходимости обновить его и Store,
   завершить chroot в Kali Chroot Manager.

### Chroot должен лежать на НЕшифрованном разделе
Из‑за обходного решения бага fscrypt/`cryptd` держите rootfs Kali на
**нешифрованном** каталоге и bind‑монтируйте его в путь NetHunter. Установите
`magisk/service.d/20-nethunter-chroot-bind.sh` как
`/data/adb/service.d/20-nethunter-chroot-bind.sh` (chmod 0755): он на загрузке
монтирует `/data/unencrypted/nhsystem` → `/data/local/nhsystem`. Разовую
подготовку см. в шапке скрипта.

### Служебные скрипты (в `/data/adb/service.d/`, chmod 0755)
- `10-nethunter-hid.sh` — USB‑HID клавиатура (`/dev/hidg0`) через ConfigFS.
  `attach`/`detach` вручную. См. `docs/usb-arsenal.md`.
- `20-nethunter-chroot-bind.sh` — bind‑монтирование нешифрованного chroot.
- `30-nethunter-bluebinder.sh` — `start`/`stop`: выключить Android BT, запустить
  bluebinder в chroot, поднять `hci0` (нужен `/dev/vhci`, встроен в ядро).
- `40-nethunter-modules.sh` — авто‑загрузка модулей адаптеров на загрузке.

## Откат
- Плохое ядро после `fastboot boot` — просто **перезагрузка**, вернётесь на
  установленное ядро; на диск ничего не писалось.
- Прошитое ядро — `fastboot flash boot <стоковый или Magisk backup>.img`; `/data`
  и `/system` не затрагиваются. Храните `boot-lineage-stock.img` /
  `boot-magisk-patched.img`.

## Ограничения (прочитать до того, как ждать работы функции)
Подробно — `docs/known-limitations.md`. Коротко: тач‑кнопки «Назад/Меню» (S1302)
на этом экземпляре не отвечают (скорее всего «железо»); встроенный Wi‑Fi не
умеет инъекцию (нужен USB‑адаптер с прилагаемыми модулями); встроенный
Bluetooth работает только при выключенном Android‑BT через bluebinder, либо через
USB‑донгл; **NFC из Kali недоступен** (встроенный чип — только через Android‑HAL,
используйте внешний USB‑ридер, см. `docs/nfc.md`); хотспот чинится отдельно —
ветка **`hotspot-fix`** (`docs/hotspot.md`).

## Честное замечание о статусе
Всё здесь **собрано и проверено по размеру**, boot‑образы отличаются от исходных
только секцией ядра. **На телефоне пока ничего не тестировалось.** Используйте
чек‑лист из `BUILD-NOTES.md`, прилагаемого к готовым boot‑образам, и сначала
`fastboot boot`.
