# Ядро Kali NetHunter для OnePlus 3 / 3T — LineageOS 22.2 (Android 15)

> **Прочитайте сначала.** Мне не хватило сил и желания делать всё это вручную, поэтому весь проект сделан через Claude (ИИ-ассистента).
> Я **не собираюсь** активно поддерживать этот проект. Я делала его в первую очередь для себя и выкладываю на случай, если кому-то пригодится.
> Используйте всё здесь **на свой страх и риск**: телефон может превратиться в «кирпич», данные могут пропасть. Поддержки и гарантий нет.

Ядро Kali NetHunter для **OnePlus 3 / 3T** (`oneplus3` / `oneplus3t`, msm8996) под управлением **LineageOS 22.2 (Android 15)**, ядро **4.4.302-perf+**.
Официального ядра NetHunter для этого устройства на 4.4 / Android 15 нет: штатное ядро NetHunter `los-ten` имеет версию 3.18 и на этой ROM вызывает
**kernel panic**. Этот репозиторий пересобирает ядро LineageOS `op3-22.2` с опциями NetHunter, чтобы оно по-прежнему загружало именно эту ROM, и добавляет
«клей» (вспомогательные скрипты и документацию), чтобы функции NetHunter можно было использовать.

> **Здесь только исходники ядра, патчи, конфигурация, скрипты и документация.** Прошивки (blobs), образы ROM/boot и проприетарные бинарные файлы не коммитятся.
> Ничего отсюда ничего не загружает, не прошивает и нигде не авторизуется. Соберите сами и проверьте через `fastboot boot` (только в ОЗУ), прежде чем прошивать.

## Что это
- Чистая объединённая **серия патчей** (`patches/0001`–`0016`) поверх
  [`arvedviehweger/android_kernel_oneplus_msm8996`](https://github.com/arvedviehweger/android_kernel_oneplus_msm8996),
  ветка **`op3-22.2`** (базовый коммит `96c1bdd7`).
- **Фрагмент конфигурации** (`config/nethunter.config`) со всем, что нужно NetHunter (mac80211 + инъекция, USB-HID/ACM/EEM gadget,
  внешние USB-драйверы Wi-Fi/BT/CAN как модули, NFS и т.д.).
- **Скрипты сборки и упаковки** (`scripts/`) для хоста Linux / WSL2 с clang 19.
- Рецепт упаковки **AnyKernel3** (`anykernel3/`).
- **Вспомогательные скрипты Magisk `service.d`** (`magisk/service.d/`): USB-HID gadget, bind-монтирование Kali-chroot, bluebinder и автозагрузка модулей адаптеров.
- **Документация** (`docs/`): NFC, USB Arsenal, Bluetooth/Wi-Fi, сенсорные кнопки S1302, фикс hotspot и честный список известных ограничений.

### Что входит в серию
| # | Патч | Назначение |
|---|------|-----------|
| 0001 | исправление KDF ext4/fscrypt v1 | устраняет аварию `cryptd` use-after-free при интенсивном вводе-выводе `/data` |
| 0002–0011 | патчи NetHunter 4.04 | monitor/инъекция mac80211, исправления rt2800/ath9k, rtl88xxau 5.6.4.2, разделённый драйвер rtl8xxxu, UB500 btusb, hci_uart |
| 0012–0013 | `vendor/nethunter/nethunter.config` | фрагмент конфигурации (+ меню MediaTek WLAN) |
| 0014 | сенсорные кнопки S1302 | повторять неудавшийся probe, логировать точную ошибку I²C, исправить UAF при unbind |
| 0015 | Bluetooth встроенный | RFCOMM/BNEP/HIDP, btusb, **vhci** (для bluebinder) встроены в ядро |
| 0016 | **v3** USB serial/CDC-EEM | более широкое покрытие внешних адаптеров (модули) |

## Требования для сборки
- Хост **Linux / WSL2** (на Windows это ядро нативно не собирается).
- **clang ≥ 19**: этому дереву он нужен. В эталонной сборке использовался AOSP `clang-r536225` (clang 19.0.1),
  то же семейство компилятора, что и у ядра ROM. Сборка с `LLVM=1 LLVM_IAS=1`.
- `make bc python3 lz4 xz zip cpio device-tree-compiler libssl-dev` и т.д.

## Сборка
```bash
# 1. Клонируйте ядро (публичный HTTPS; запроса пароля быть не должно, если он появился, URL неверный)
GIT_TERMINAL_PROMPT=0 git clone --depth=1 -b op3-22.2 \
  https://github.com/arvedviehweger/android_kernel_oneplus_msm8996.git kernel

# 2. Примените серию из этого репозитория
./scripts/apply-patches.sh "$PWD/kernel"

# 3. Укажите окружению свой checkout и clang, затем соберите
export KSRC="$PWD/kernel" OUT="$PWD/out" CLANG="$HOME/clang-r536225"
source scripts/env.sh
scripts/build.sh            # слияние defconfig + Image.gz-dtb + модули + проверка размера
```
Цепочка defconfig: `vendor/xiaomi/mi8996_defconfig vendor/oneplus/oneplus3.config vendor/nethunter/nethunter.config`.
Результат: `out/arch/arm64/boot/Image.gz-dtb` и модули.

**Лимит размера:** `image_size` arm64 (Image вместе с bss) должен быть **меньше 33 030 144 байт** (DTB загружается по адресу `0x82000000`);
иначе телефон зависает на логотипе без лога. `build.sh` это проверяет. Эталонная сборка v3: `32 231 424` (запас около 798 КБ).
**Добавленные драйверы держите модулями (`=m`).**

## Упаковка boot-образа (замена только ядра)
Самый безопасный путь **не** собирает boot-образ с нуля, а подставляет ядро в существующий `boot.img` (стоковый или с патчем Magisk),
сохраняя ramdisk, заголовок, cmdline и адреса загрузки байт в байт:
```bash
# нужен magiskboot (из APK Magisk). На устройство ничего не пишет.
scripts/repack-boot.sh  base-boot.img  out/arch/arm64/boot/Image.gz-dtb  new-boot.img
python3 scripts/verify_bootimg.py out/arch/arm64/boot/Image.gz-dtb base-boot.img new-boot.img
```
`verify_bootimg.py` подтверждает, что изменилась только секция ядра и что `image_size` меньше лимита.
Берите базу с патчем Magisk, чтобы сохранить root.

Либо соберите устанавливаемый zip **AnyKernel3**, который перепаковывает живой раздел boot на устройстве и ставит модули + прошивки адаптеров
как systemless-модуль Magisk: см. `anykernel3/README.md` и `scripts/package-modules.sh`.

## Сначала проверьте безопасно (`fastboot boot` — только ОЗУ, ничего не прошивает)
```bash
fastboot boot new-boot.img      # загружает ядро в ОЗУ; плохое ядро = просто перезагрузка
adb shell uname -a              # ожидается 4.4.302-perf+ ... op3t-nethunter
adb shell su -c 'dmesg | grep -iE "bug|oops|warn|fscrypt|ext4"'   # должно быть чисто
```
Прошивайте по-настоящему только после чистого `fastboot boot`.

## Установка Kali NetHunter (поверх этого ядра)
NetHunter ставится как **модуль Magisk**, из официального zip для устройства, но **без его ядра** (NOKERNEL):
1. Установите LOS 22.2 → Magisk → один раз загрузитесь.
2. Прошейте / `fastboot boot` это ядро; затем **Magisk → Install → Direct Install**, чтобы вернуть Magisk поверх него
   (Magisk патчит только ramdisk и сохраняет это ядро).
3. Установите NetHunter **NOKERNEL** zip как модуль Magisk:
   ```
   su -c 'magisk --install-module /sdcard/kali-nethunter-<ver>-oneplus3-3t-los-<...>-nokernel.zip'
   ```
   (или приложение Magisk → Модули → Установить из хранилища), затем перезагрузитесь. Берите вариант NOKERNEL, чтобы NetHunter **не перезаписал** это ядро;
   если есть только полный zip, прошейте это ядро ещё раз после него либо подставьте наш AK3 zip вместо его `kernel-nethunter.zip`.
4. Откройте приложение NetHunter; обновите его и Store, если предложит; завершите настройку chroot в Kali Chroot Manager.

### Chroot должен лежать на НЕшифрованном пути
Из-за аварии fscrypt/`cryptd`, которую это ядро обходит, держите rootfs Kali в **нешифрованном** каталоге и bind-монтируйте его по пути,
которого ждёт NetHunter. Установите `magisk/service.d/20-nethunter-chroot-bind.sh` как `/data/adb/service.d/20-nethunter-chroot-bind.sh`
(chmod 0755); при загрузке он монтирует `/data/unencrypted/nhsystem` → `/data/local/nhsystem`. Разовая настройка описана в заголовке скрипта.

### Вспомогательные скрипты service
Скопируйте их в `/data/adb/service.d/` (chmod 0755):
- `10-nethunter-hid.sh`: поднимает USB-HID клавиатуру (`/dev/hidg0`) через ConfigFS (`/config/usb_gadget/g1`, UDC `6a00000.dwc3`).
  Автоподключение при загрузке по желанию; `attach` / `detach` по требованию. См. `docs/usb-arsenal.md`.
- `20-nethunter-chroot-bind.sh`: bind-монтирование нешифрованного chroot (выше).
- `30-nethunter-bluebinder.sh`: `start`/`stop`: отключает Bluetooth Android, запускает bluebinder в chroot, поднимает `hci0` (нужен `/dev/vhci`, встроен).
- `40-nethunter-modules.sh`: автозагрузка модулей внешних адаптеров при старте (в этой ROM нет автозагрузки по modalias).

## Откат
- Плохое ядро после `fastboot boot`: просто **перезагрузитесь**, вы снова на установленном ядре; ничего не записывалось.
- Прошитое ядро: `fastboot flash boot <стоковый-или-magisk-boot-бэкап>.img` возвращает загружаемое ядро; `/data` и `/system` не затрагиваются.
  Храните заведомо рабочие `boot-lineage-stock.img` / `boot-magisk-patched.img`.
- Чтобы убрать вспомогательный скрипт, удалите его из `/data/adb/service.d/`.

## Известные ограничения (прочитайте, прежде чем ждать работы функции)
См. **`docs/known-limitations.md`**. Кратко: сенсорные кнопки «Назад»/«Недавние» (S1302) на этом экземпляре не отвечают (вероятно, железо);
встроенный Wi-Fi не умеет инъекцию (используйте USB-адаптер с включёнными модулями); встроенному Bluetooth нужен выключенный Bluetooth Android + bluebinder
либо USB-донгл; **NFC из Kali не управляется** (встроенный чип доступен только через Android HAL, используйте внешний USB-ридер, `docs/nfc.md`);
hotspot требует отдельного фикса в ветке **`hotspot-fix`** (`docs/hotspot.md`).

## Статус / честная заметка
Всё здесь **собрано и проверено по размеру**, а boot-образы проверены на то, что отличаются от исходных только ядром.
Проверено на реальном OnePlus 3T на более ранней сборке «nh2» (патчи 0001–0015): ядро загружается, Magisk и Kali-chroot работают,
USB-HID gadget (`/dev/hidg0`) создаётся, `/dev/vhci` существует, а `bluebinder` поднимает `hci0` и находит устройства (при выключенном Bluetooth Android),
добавленные модули Wi-Fi/USB (например, `88XXau`) загружаются.
**НЕ проверено на телефоне:** патч 0016 (новые модули USB serial / CDC-EEM), вспомогательные скрипты `service.d` в том виде, как они лежат здесь,
инъекция Wi-Fi с реальным USB-адаптером и фикс hotspot сверх базового запуска SAP. Выполните тестовый чек-лист из `BUILD-NOTES.md`,
который идёт вместе с релизными boot-образами (и всегда начинайте с `fastboot boot`).

## Лицензии и авторство
Ядро и все патчи под **GPL-2.0** (ядро Linux). Патчи NetHunter происходят из публичных `kali-nethunter-kernel-builder` / `kali-nethunter-kernels` Kali (GPL-2.0).
AnyKernel3 создан osm0sis. Внешний драйвер `rtl88xxau` поставляется со своей лицензией. Скрипты и документация этого репозитория распространяются под GPL-2.0,
чтобы соответствовать ядру. Проект не связан с OnePlus, LineageOS, Offensive Security или Kali.
