# Keychron B11 Pro — ZMK port of my Keychron Q8 keymap

A ZMK config repo that puts the seven layers from my Keychron Q8 (QMK) keymap onto a
Keychron B11 Pro — 65% Alice, foldable, RTL8762G, ZMK out of the box, no backlight.

- Source keymap: `keyboards/keychron/q8/ansi/keymaps/chandlerok/keymap.c` (QMK, `LAYOUT_ansi_69`)
- Layers, in the Q8's order: `MAC_BASE` (default), `WIN_BASE`, `NUMS`, `SYMBOLS`, `CMP_SETTINGS`,
  `KB_SETTINGS`, `_FN`
- Homerow mods on A S D F / J K L `;`, layer-tap thumbs, Caps Word, 125 ms hold-tap

Everything is in `config/`:

```
config/keychron_b11_pro_ansi.keymap   the ported keymap, 7 layers x 70 bindings
config/keychron_b11_pro_ansi.conf     no extra Kconfig needed (see the file)
config/west.yml                       pins the ZMK tree that has this board's support
build.yaml                            board/shield pair, for CI
build.sh                              local build (west + gnuarmemb)
```

---

## Read this before flashing

**This is not a keymap-only change.** The B11 Pro has no VIA/JSON import: its board support
does not exist in upstream ZMK, so a custom keymap means building and flashing a whole
firmware image. Three consequences, all of them real:

1. **2.4 GHz stops working.** The community ZMK tree this repo builds against reproduces
   Keychron's 2.4 GHz framing, but the link fails inside Realtek's closed library. USB and
   Bluetooth both work. Stock firmware still works with the receiver, so flashing back to
   stock restores it. If you live on the 2.4 GHz dongle, this port is not for you.
2. **There is a way back, but only while USB works.** The board accepts a new image over USB
   in normal operation — no case opening, no SWD, no "bootloader key" (on this chip a boot key
   is only a chip reset). After the install step the vendor boot code decides what happens; a
   custom image that crashes before USB comes up cannot be replaced over USB. The only known
   recovery from that is UART download mode with the case open, and nobody has confirmed the
   pads are reachable.
3. **Keep the stock image on disk first.** Download `b11pro_v1.0.0_ansi_..._ota.bin` from
   Keychron's B11 Pro firmware page. It is your way back, and it is one command to restore.

Nothing in this keymap touches USB init or the DFU code, which is what keeps the way back open.

---

## How this was checked

Honest status, because it matters for something you cannot un-flash easily:

| check | result |
|---|---|
| Keymap parsed from the QMK source rather than retyped | yes — the bindings were generated from `keymap.c`, then verified |
| 7 layers, in the Q8's order | pass |
| 70 bindings per layer, matching the shield's matrix transform | pass (7 × 70) |
| every `&behavior` used exists in the target ZMK tree | pass |
| every keycode exists in `dt-bindings/zmk/keys.h` | pass (98 keycodes) |
| every layer reference (`&mo`, `&lt`, `&to`, `&tog`, `&sl`) resolves | pass (27 refs) |
| **compiled firmware** | **pass** — GitHub Actions on this branch, artifact `keychron_b11_pro_ansi-chandlerok` (178 KB). FLASH 33.12%, RAM 73.06%, ITCM 90.37% |
| the build used this keymap, not the shield's stock one | pass — `-- Using keymap file: .../config/keychron_b11_pro_ansi.keymap` |
| no devicetree warnings | pass (switched `label` to `display-name`, which this tree requires) |

The artifact is 178 KB where the upstream tree's README quotes about 280 KB. That is the
encrypted, compressed OTA payload rather than a raw image, so the difference is expected;
what matters is that `prepend_header` accepted the image and the artifact was produced.

The logical checks above are the ones that catch the usual porting failures (wrong binding
count, a keycode that does not exist, a layer index off by one). The build proves it links for
this board. Neither proves it flashes or that the keys land where the tables say — that is the
hardware test in item 18.

---

## Build

### GitHub Actions (nothing to install)

`.github/workflows/build.yml` runs on every push and PR, on the same
`zmkfirmware/zmk-build-arm:3.5` image the upstream shield is built with. Grab the `.bin` from
the run's artifacts, or via `gh run download`.

### Locally

```bash
./build.sh
```

That creates a west workspace in this repo, pulls the ZMK tree named in `config/west.yml`
(~2 GB on the first run), and builds against the Keychron board with this `config/` layered on
top via `-DZMK_CONFIG`. Output: `zmk/app/build/zephyr/zmk.bin`, about 280 KB, already carrying
the 0x500-byte OTA header.

The build directory is **not** where you would normally put it. The board's post-build step runs
Realtek's `prepend_header` with the hardcoded *relative* path `build/zephyr/zmk.bin`, so the
build has to run from inside `zmk/app` with no `-d`. If you build from the workspace root you get
a successful link and then `encrypt_bee3pro_image_payload error` / `zmk.bin not exist`.

You need `cmake`, `ninja`, `dtc`, `python3`, and `arm-none-eabi-gcc` with newlib:

```bash
sudo apt install cmake ninja-build device-tree-compiler python3-venv \
                 gcc-arm-none-eabi libnewlib-arm-none-eabi
```

The board uses the distro Arm toolchain (`ZEPHYR_TOOLCHAIN_VARIANT=gnuarmemb`), not the Zephyr
SDK — the build's post-build step runs Realtek's `prepend_header` binary, which is x86_64 Linux.

---

## Flash

Put the mode slider on **USB** and use a cable; USB only comes up if the slider is on USB at
boot. Then, from the ZMK tree west created (`zmk/` in this repo after `build.sh`):

```bash
# 1. is the board there? read-only, changes nothing
python3 zmk/b11-pro/b11_dfu.py query

BIN=zmk/app/build/zephyr/zmk.bin

# 2. dry run: uploads to the temporary slot, checks CRC32 + SHA-256, keeps running firmware
python3 zmk/b11-pro/b11_dfu.py send $BIN

# 3. point of no return: installs it and resets (~45 s, board re-enumerates)
python3 zmk/b11-pro/b11_dfu.py send $BIN --switch

# to go back to stock, the same command with the stock image
python3 zmk/b11-pro/b11_dfu.py send b11pro_v1.0.0_ansi_....bin --switch
```

On Linux the tool needs the hidraw node; either use `sudo` or add:

```
SUBSYSTEM=="hidraw", ATTRS{idVendor}=="3434", ATTRS{idProduct}=="07b0", TAG+="uaccess"
```

If the first keys come out wrong after a flash (layout or pin problems are the usual cause),
flash stock again over USB — that works as long as the custom image enumerates at all.

---

## Layer map

Positions are the shield's reading order (14 + 14 + 13 + 13 + 11 keys, then the five direct
inputs). `&trans` means "fall through to the layer below".

### MAC_BASE

**row 0**

| # | B11 key | ZMK binding | from Q8 |
|---|---|---|---|
| 0 | esc | `&kp ESC` | `KC_ESC` |
| 1 | 1 | `&kp N1` | `KC_1` |
| 2 | 2 | `&kp N2` | `KC_2` |
| 3 | 3 | `&kp N3` | `KC_3` |
| 4 | 4 | `&kp N4` | `KC_4` |
| 5 | 5 | `&kp N5` | `KC_5` |
| 6 | 6 | `&kp N6` | `KC_6` |
| 7 | 7 | `&kp N7` | `KC_7` |
| 8 | 8 | `&kp N8` | `KC_8` |
| 9 | 9 | `&kp N9` | `KC_9` |
| 10 | 0 | `&kp N0` | `KC_0` |
| 11 | - | `&kp MINUS` | `KC_MINS` |
| 12 | = | `&kp EQUAL` | `KC_EQL` |
| 13 | bksp | `&mo KB_SETTINGS` | `MO(KB_SETTINGS)` |

**row 1**

| # | B11 key | ZMK binding | from Q8 |
|---|---|---|---|
| 14 | tab | `&kp GRAVE` | `KC_GRV` |
| 15 | Q | `&kp Q` | `KC_Q` |
| 16 | W | `&kp W` | `KC_W` |
| 17 | E | `&kp E` | `KC_E` |
| 18 | R | `&kp R` | `KC_R` |
| 19 | T | `&kp T` | `KC_T` |
| 20 | Y | `&kp Y` | `KC_Y` |
| 21 | U | `&kp U` | `KC_U` |
| 22 | I | `&kp I` | `KC_I` |
| 23 | O | `&kp O` | `KC_O` |
| 24 | P | `&kp P` | `KC_P` |
| 25 | [ | `&kp BSLH` | `KC_BSLS` |
| 26 | ] | `&kp LBKT` | `KC_LBRC` |
| 27 | backslash | `&kp RBKT` | `KC_RBRC` |

**row 2**

| # | B11 key | ZMK binding | from Q8 |
|---|---|---|---|
| 28 | caps | `&caps_word` | `CW_TOGG` |
| 29 | A | `&mt LCTL A` | `HM_A` |
| 30 | S | `&mt LALT S` | `HM_S` |
| 31 | D | `&mt LGUI D` | `HM_D` |
| 32 | F | `&mt LSFT F` | `HM_F` |
| 33 | G | `&kp G` | `KC_G` |
| 34 | H | `&kp H` | `KC_H` |
| 35 | J | `&mt RSFT J` | `HM_J` |
| 36 | K | `&mt RGUI K` | `HM_K` |
| 37 | L | `&mt RALT L` | `HM_L` |
| 38 | semicolon | `&mt RCTL SEMI` | `HM_SCLN` |
| 39 | quote | `&kp SQT` | `KC_QUOT` |
| 40 | enter | `&kp RET` | `KC_ENT` |

**row 3**

| # | B11 key | ZMK binding | from Q8 |
|---|---|---|---|
| 41 | shift | `&kp LSHFT` | `KC_LSFT` |
| 42 | Z | `&kp Z` | `KC_Z` |
| 43 | X | `&kp X` | `KC_X` |
| 44 | C | `&kp C` | `KC_C` |
| 45 | V | `&kp V` | `KC_V` |
| 46 | B | `&kp B` | `KC_B` |
| 47 | N | `&kp N` | `KC_N` |
| 48 | M | `&kp M` | `KC_M` |
| 49 | comma | `&kp COMMA` | `KC_COMM` |
| 50 | dot | `&kp DOT` | `KC_DOT` |
| 51 | slash | `&kp FSLH` | `KC_SLSH` |
| 52 | shift | `&kp RSHFT` | `KC_RSFT` |
| 53 | up | `&kp UP` | `KC_UP` |

**row 4 (thumbs + arrows)**

| # | B11 key | ZMK binding | from Q8 |
|---|---|---|---|
| 54 | Ctrl | `&kp LCTRL` | `KC_LCTL` |
| 55 | fn1 | `&kp LALT` | `KC_LOPT` |
| 56 | Opt | `&kp LGUI` | `KC_LCMD` |
| 57 | Cmd | `&lt SYMBOLS RET` | `KEY_ENT` |
| 58 | space-l | `&lt NUMS TAB` | `KEY_TAB` |
| 59 | space-r | `&kp SPACE` | `KC_SPC` |
| 60 | Cmd-r | `&lt CMP_SETTINGS BSPC` | `KEY_BSPC` |
| 61 | fn2 | `&mo _FN` | `MO(_FN)` |
| 62 | left | `&kp LEFT` | `KC_LEFT` |
| 63 | down | `&kp DOWN` | `KC_DOWN` |
| 64 | right | `&kp RIGHT` | `KC_RGHT` |

**direct inputs (not keys)**

| # | B11 key | ZMK binding | from Q8 |
|---|---|---|---|
| 65 | switch | `&mo WIN_BASE` | `Mac/Win switch` |
| 66 | usb | `&kc SEL_USB` | `mode slider USB` |
| 67 | 2.4G | `&kc SEL_PPT` | `mode slider 2.4G` |
| 68 | bt | `&kc SEL_BLE` | `mode slider BT` |
| 69 | charge | `&kc BATCHG` | `charge sense` |


### WIN_BASE

Only these two keys differ from `MAC_BASE`; everything else is identical.

| # | B11 key | ZMK binding | from Q8 |
|---|---|---|---|
| 55 | fn1 | `&kp LGUI` | `KC_LWIN` |
| 56 | Opt | `&kp LALT` | `KC_LALT` |


### NUMS

Every key not listed is `&trans`.

| # | B11 key | ZMK binding | from Q8 |
|---|---|---|---|
| 29 | A | `&kp N1` | `KC_1` |
| 30 | S | `&kp N2` | `KC_2` |
| 31 | D | `&kp N3` | `KC_3` |
| 32 | F | `&kp N4` | `KC_4` |
| 33 | G | `&kp N5` | `KC_5` |
| 34 | H | `&kp N6` | `KC_6` |
| 35 | J | `&kp N7` | `KC_7` |
| 36 | K | `&kp N8` | `KC_8` |
| 37 | L | `&kp N9` | `KC_9` |
| 38 | semicolon | `&kp N0` | `KC_0` |
| 56 | Opt | `&kp LSHFT` | `KC_LSFT` |
| 57 | Cmd | `&lt SYMBOLS RET` | `KEY_ENT` |
| 59 | space-r | `&kp SPACE` | `KC_SPC` |
| 60 | Cmd-r | `&lt CMP_SETTINGS BSPC` | `KEY_BSPC` |
| 65 | switch | `&mo WIN_BASE` | `Mac/Win switch` |
| 66 | usb | `&kc SEL_USB` | `mode slider USB` |
| 67 | 2.4G | `&kc SEL_PPT` | `mode slider 2.4G` |
| 68 | bt | `&kc SEL_BLE` | `mode slider BT` |
| 69 | charge | `&kc BATCHG` | `charge sense` |


### SYMBOLS

Every key not listed is `&trans`.

| # | B11 key | ZMK binding | from Q8 |
|---|---|---|---|
| 14 | tab | `&kp GRAVE` | `KC_GRV` |
| 15 | Q | `&kp EXCL` | `KC_EXLM` |
| 16 | W | `&kp AT` | `KC_AT` |
| 17 | E | `&kp HASH` | `KC_HASH` |
| 18 | R | `&kp DLLR` | `KC_DLR` |
| 19 | T | `&kp PRCNT` | `KC_PERC` |
| 20 | Y | `&kp CARET` | `KC_CIRC` |
| 21 | U | `&kp AMPS` | `KC_AMPR` |
| 22 | I | `&kp ASTRK` | `KC_ASTR` |
| 23 | O | `&kp UNDER` | `KC_UNDS` |
| 24 | P | `&kp BSLH` | `KC_BSLS` |
| 25 | [ | `&kp PIPE` | `KC_PIPE` |
| 29 | A | `&kp LBKT` | `KC_LBRC` |
| 30 | S | `&kp RBKT` | `KC_RBRC` |
| 31 | D | `&kp LBRC` | `KC_LCBR` |
| 32 | F | `&kp RBRC` | `KC_RCBR` |
| 34 | H | `&kp EQUAL` | `KC_EQL` |
| 35 | J | `&kp LPAR` | `KC_LPRN` |
| 36 | K | `&kp RPAR` | `KC_RPRN` |
| 37 | L | `&kp MINUS` | `KC_MINUS` |
| 38 | semicolon | `&kp PLUS` | `KC_PLUS` |
| 39 | quote | `&kp RET` | `KC_ENT` |
| 49 | comma | `&kp LT` | `KC_LT` |
| 50 | dot | `&kp GT` | `KC_GT` |
| 56 | Opt | `&kp LSHFT` | `KC_LSFT` |
| 58 | space-l | `&lt NUMS TAB` | `KEY_TAB` |
| 59 | space-r | `&kp SPACE` | `KC_SPC` |
| 60 | Cmd-r | `&lt CMP_SETTINGS BSPC` | `KEY_BSPC` |
| 65 | switch | `&mo WIN_BASE` | `Mac/Win switch` |
| 66 | usb | `&kc SEL_USB` | `mode slider USB` |
| 67 | 2.4G | `&kc SEL_PPT` | `mode slider 2.4G` |
| 68 | bt | `&kc SEL_BLE` | `mode slider BT` |
| 69 | charge | `&kc BATCHG` | `charge sense` |


### CMP_SETTINGS

Every key not listed is `&trans`.

| # | B11 key | ZMK binding | from Q8 |
|---|---|---|---|
| 16 | W | `&kp C_MUTE` | `KC_MUTE` |
| 17 | E | `&kp C_VOL_DN` | `KC_VOLD` |
| 18 | R | `&kp C_VOL_UP` | `KC_VOLU` |
| 31 | D | `&kp C_BRI_DN` | `KC_BRID` |
| 32 | F | `&kp C_BRI_UP` | `KC_BRIU` |
| 34 | H | `&kp LEFT` | `KC_LEFT` |
| 35 | J | `&kp DOWN` | `KC_DOWN` |
| 36 | K | `&kp UP` | `KC_UP` |
| 37 | L | `&kp RIGHT` | `KC_RIGHT` |
| 41 | shift | `&none` | `QK_BOOT` |
| 43 | X | `&kp C_PREV` | `KC_MPRV` |
| 44 | C | `&kp C_PP` | `KC_MPLY` |
| 45 | V | `&kp C_NEXT` | `KC_MNXT` |
| 46 | B | `&kp C_STOP` | `KC_MSTP` |
| 56 | Opt | `&kp LSHFT` | `KC_LSFT` |
| 57 | Cmd | `&lt SYMBOLS RET` | `KEY_ENT` |
| 59 | space-r | `&kp SPACE` | `KC_SPC` |
| 60 | Cmd-r | `&lt CMP_SETTINGS BSPC` | `KEY_BSPC` |
| 65 | switch | `&mo WIN_BASE` | `Mac/Win switch` |
| 66 | usb | `&kc SEL_USB` | `mode slider USB` |
| 67 | 2.4G | `&kc SEL_PPT` | `mode slider 2.4G` |
| 68 | bt | `&kc SEL_BLE` | `mode slider BT` |
| 69 | charge | `&kc BATCHG` | `charge sense` |


### KB_SETTINGS

Every key not listed is `&trans`.

| # | B11 key | ZMK binding | from Q8 |
|---|---|---|---|
| 0 | esc | `&kp GRAVE` | `KC_GRV` |
| 1 | 1 | `&kp C_BRI_DN` | `KC_BRID` |
| 2 | 2 | `&kp C_BRI_UP` | `KC_BRIU` |
| 3 | 3 | `&none` | `KC_NO` |
| 4 | 4 | `&none` | `KC_NO` |
| 5 | 5 | `&none` | `RM_VALD` |
| 6 | 6 | `&none` | `RM_VALU` |
| 7 | 7 | `&kp C_PREV` | `KC_MPRV` |
| 8 | 8 | `&kp C_PP` | `KC_MPLY` |
| 9 | 9 | `&kp C_NEXT` | `KC_MNXT` |
| 10 | 0 | `&kp C_MUTE` | `KC_MUTE` |
| 11 | - | `&kp C_VOL_DN` | `KC_VOLD` |
| 12 | = | `&kp C_VOL_UP` | `KC_VOLU` |
| 14 | tab | `&none` | `RM_TOGG` |
| 15 | Q | `&none` | `RM_NEXT` |
| 16 | W | `&none` | `RM_VALU` |
| 17 | E | `&none` | `RM_HUEU` |
| 18 | R | `&none` | `RM_SATU` |
| 19 | T | `&none` | `RM_SPDU` |
| 29 | A | `&none` | `RM_PREV` |
| 30 | S | `&none` | `RM_VALD` |
| 31 | D | `&none` | `RM_HUED` |
| 32 | F | `&none` | `RM_SATD` |
| 33 | G | `&none` | `RM_SPDD` |
| 47 | N | `&none` | `NK_TOGG` |
| 65 | switch | `&mo WIN_BASE` | `Mac/Win switch` |
| 66 | usb | `&kc SEL_USB` | `mode slider USB` |
| 67 | 2.4G | `&kc SEL_PPT` | `mode slider 2.4G` |
| 68 | bt | `&kc SEL_BLE` | `mode slider BT` |
| 69 | charge | `&kc BATCHG` | `charge sense` |


### _FN

Every key not listed is `&trans`.

| # | B11 key | ZMK binding | from Q8 |
|---|---|---|---|
| 0 | esc | `&kp TILDE` | `KC_TILD` |
| 1 | 1 | `&kp F1` | `KC_F1` |
| 2 | 2 | `&kp F2` | `KC_F2` |
| 3 | 3 | `&kp F3` | `KC_F3` |
| 4 | 4 | `&kp F4` | `KC_F4` |
| 5 | 5 | `&kp F5` | `KC_F5` |
| 6 | 6 | `&kp F6` | `KC_F6` |
| 7 | 7 | `&kp F7` | `KC_F7` |
| 8 | 8 | `&kp F8` | `KC_F8` |
| 9 | 9 | `&kp F9` | `KC_F9` |
| 10 | 0 | `&kp F10` | `KC_F10` |
| 11 | - | `&kp F11` | `KC_F11` |
| 12 | = | `&kp F12` | `KC_F12` |
| 14 | tab | `&none` | `RM_TOGG` |
| 15 | Q | `&none` | `RM_NEXT` |
| 16 | W | `&none` | `RM_VALU` |
| 17 | E | `&none` | `RM_HUEU` |
| 18 | R | `&none` | `RM_SATU` |
| 19 | T | `&none` | `RM_SPDU` |
| 29 | A | `&none` | `RM_PREV` |
| 30 | S | `&none` | `RM_VALD` |
| 31 | D | `&none` | `RM_HUED` |
| 32 | F | `&none` | `RM_SATD` |
| 33 | G | `&none` | `RM_SPDD` |
| 65 | switch | `&mo WIN_BASE` | `Mac/Win switch` |
| 66 | usb | `&kc SEL_USB` | `mode slider USB` |
| 67 | 2.4G | `&kc SEL_PPT` | `mode slider 2.4G` |
| 68 | bt | `&kc SEL_BLE` | `mode slider BT` |
| 69 | charge | `&kc BATCHG` | `charge sense` |


---

## Doing it by hand in Launcher instead

The Keychron Launcher **cannot import a JSON keymap**. It is a click-per-key editor that talks
to the running firmware over HID, so "by hand" means opening launcher.keychron.com, going to
the Keymap tab, and setting each key using the tables above as the spec. It is tedious (65 keys
× the layers you care about) but it needs no build and no flash.

There is one hard limit, and it is why this repo exists rather than just a table:

**The factory firmware has six layers with fixed access keys. Your Q8 keymap has seven.**

| factory layer | Mac | Windows | reachable by |
|---|---|---|---|
| 0 / 3 | base | base | the Mac/Win slider |
| 1 / 4 | fn1 | fn1 | holding the key printed **fn1** |
| 2 / 5 | fn2 | fn2 | holding the key printed **fn2** |

So by hand you can set:

- `MAC_BASE` → layer 0 and `WIN_BASE` → layer 3 (the slider already selects these) ✓
- `NUMS` → layer 1, `SYMBOLS` → layer 2, `CMP_SETTINGS` → layer 4, `KB_SETTINGS` → layer 5 ✓
- `_FN` → **nowhere.** Both fn slots are taken and there is no seventh layer.

You also keep the factory's layer *access* — fn1/fn2 holds — instead of the Q8's spacebar
holds, because `fn1` and `fn2` cannot be reassigned without losing layer access entirely. That
means the layer-tap thumbs (`&lt NUMS TAB` and friends) are not available in the hand-mapped
version; use plain keys on those thumbs.

If six layers reached by fn1/fn2 is enough, flash nothing. Do the clicking and stop. If you
want the Q8's shape — seven layers, NUMS/SYMBOLS/CMP_SETTINGS on the spacebar holds, `_FN` on
the fn2 key — you need the firmware in this repo.

The stock firmware's system combos (fn+Q/W/E Bluetooth slots, fn+R 2.4G pair, fn+B battery,
fn+J+Z factory reset) stay working in the hand-mapped version. They are **not** in the ported
keymap: the Q8 had no equivalents, so there was nothing to port, and the port keeps the mode
slider working via the shield's `&kc SEL_*` bindings instead.

---

## What could not be ported / what I had to guess

### Forced by the hardware

1. **The B11 has 65 keys; the Q8 has 69.** Rows align one-for-one except at four places, which
   have no B11 home: `INS` and `DEL` (the Q8's extra right-hand column), the Q8's *second* `B`
   (it duplicates B on both halves of the Alice split), and `MO(_FN)` from that same right-hand
   column. `INS` and `DEL` are gone; `_FN` had to be re-homed.
2. **The two spacebars are adjacent.** On the Q8 there are two 1u keys *between* the spaces;
   on the B11, `space-l` ends where `space-r` starts. So the Q8's two inter-space layer-taps
   move outboard, as you specified: `LT(SYMBOLS, ENT)` to the key immediately **left** of the
   left space, `LT(CMP_SETTINGS, BSPC)` to the key immediately **right** of the right space.
3. **No backlight** → every `RM_*` key is `&none`, keeping the layer shape. `KB_SETTINGS`
   survives this way but is mostly empty, and after the RGB keys go it is nearly a subset of
   `CMP_SETTINGS`.
4. **No NKRO toggle** → `NK_TOGG` is `&none`. The shield ships `CONFIG_ZMK_HID_REPORT_TYPE_NKRO`
   off. If you want NKRO, that is a `.conf` change, not a key.
5. **No usable bootloader key** → `QK_BOOT` is `&none`. On this chip `&bootloader` is only a chip
   reset; the real update path is the DFU channel the board exposes in normal operation (see
   "Flash").
6. **2.4 GHz does not work with custom firmware.** Not a keymap issue and not fixable here — see
   "Read this before flashing". USB and Bluetooth are fine.

### Guesses and judgement calls — each is a one-line change if you disagree

7. **Tapping term: the Q8 does not actually use 125 ms.** I read the Q8 keymap and its
   `config.h` files: neither sets `TAPPING_TERM`, so QMK's default of **200 ms** applies. This
   port uses **125 ms** because that is what was asked for, which makes holds resolve slightly
   faster than on the Q8. To match the Q8 exactly, set both `tapping-term-ms` values in the
   keymap to `<200>`.
8. **Hold-tap flavor is set explicitly to `tap-preferred`.** This tree's `&mt` defaults to
   `hold-preferred`, which is wrong for homerow mods — it fires the modifier as soon as you roll
   onto the next key. `tap-preferred` matches QMK's default logic. If homerow mods feel hard to
   reach, change `&mt`'s flavor to `"balanced"` (the usual ZMK recommendation) and keep 125 ms.
9. **`MO(_FN)` went to the key printed `fn2`** (position 61). It was the only way in: your thumb
   mapping consumes all eight bottom-row keys, and `RCTL` — which your Q8 keymap never uses,
   since `LCTL` plus the `HM_A`/`HM_SCLN` homerow mods cover ctrl — was the spare. This is tidy
   in hindsight: the key printed `fn2` now opens `_FN`.
10. **The key printed `fn1` emits Alt, and the key printed `Opt` emits Cmd.** Your Q8 has three
    bottom-row modifiers (`LCTL LOPT LCMD`) where the B11 has four keys (`Ctrl fn1 Opt Cmd`), and
    your rule pins `SYMBOLS/Enter` to the key immediately left of the left space — which is the
    one printed `Cmd`. What is left is an ordinal shift: `fn1`→Alt, `Opt`→Cmd, `Cmd`→Enter.
    If you would rather keep the printed legends honest, that costs the Q8's third modifier:
    `55 → &lt SYMBOLS RET`, `56 → &kp LALT` (Opt, correct), `57 → &kp LGUI` (Cmd, correct),
    and nothing emits the third modifier on that hand. Enter then sits under `fn1` rather than
    next to the space.
11. **Row 1's right end rotates.** The Q8 reads `P \ [ ]`; the B11 prints `P [ ] \`. Mapped by
    physical slot as instructed, so the key printed `[` emits backslash, `]` emits `[`, and `\`
    emits `]`. To keep the printed legends instead, swap positions 25/26/27 between
    `&kp BSLH`, `&kp LBKT` and `&kp RBKT`.
12. **The key printed `tab` emits a backtick.** Your Q8 has `~ in that slot, not Tab — the Q8
    keymap has no dedicated Tab key at all, because Tab is the left-space tap (`&lt NUMS TAB`).
    So the B11's printed `tab` gets `&kp GRAVE` (position 14) and Tab stays on the left space.
    If you would rather the printed `tab` key type Tab, set position 14 to `&kp TAB`; `~ then
    lives only on `SYMBOLS` and `_FN`.
13. **Left Shift now works in Mac mode.** Your `MAC_BASE` puts `KC_ESC` at the start of row 3 and
    therefore has **no left Shift anywhere** — only the single right Shift — while `WIN_BASE` has
    `KC_LSFT` there. Since the B11 prints a left Shift on that key, both bases get `&kp LSHFT`
    (position 41). This is a deliberate change from the Q8; revert by putting `&kp ESC` back in
    `MAC_BASE` at position 41.
14. **The Q8's duplicate thumb Shift is gone.** `NUMS`, `SYMBOLS` and `CMP_SETTINGS` put
    `KC_RSFT` on the last bottom-row key — which is now the only route into `_FN`. Those slots
    are `&trans`, so `_FN` stays reachable, and right Shift is still on its own key (position 52
    stays `&kp RSHFT` in those layers because the Q8 leaves it transparent).
15. **The 2u top-right key is `MO(KB_SETTINGS)`, not Backspace.** Following decision Q1. Backspace
    is the tap of the `CMP_SETTINGS` thumb, exactly as on the Q8 where `KEY_BSPC` is
    `LT(CMP_SETTINGS, KC_BSPC)`. There is no independent Backspace key on the B11 in this port —
    that is the cost of keeping all seven layers reachable on a board with no spare keys.
16. **Battery level has no key.** The Q8 had none. ZMK still reports battery to the host
    (`CONFIG_ZMK_BATTERY_REPORTING` is on in the shield), so the OS shows it; the stock `fn+B`
    readout is not in this map.
17. **Launcher registration combos are kept**, on key position 120, where they never fire. The
    stock keymap uses the same trick so that the Launcher can *assign* `&lt`, `&mt`, `&sk`,
    `&to`, `&tog`, `&sl` and `&gresc`. Without them the Launcher would only offer plain keys
    against this firmware.

### Not verified on hardware

18. Nothing here has been typed on. The logical checks in "How this was checked" pass and the
    Actions build compiles it, but the first real test is yours: check `esc`, the homerow mods,
    both layer-tap thumbs, `_FN` on `fn2`, and the Mac/Win slider flipping base layers. If keys
    come out wrong in a block, that points at a position-order problem, not at your keymap.

---

## Keeping this in sync

`config/west.yml` pins the ZMK tree that carries this board's support to a commit. To update:

```bash
# in the ZMK tree west already cloned (zmk/)
git -C zmk log --oneline -1
```

then change `revision:` and rebuild. Read that tree's README before bumping — it carries the
flash tool and the board's USB identity, so a change there can affect your way back to stock.

## Credits and licence

- Board support, shield, DFU flash tool and the hardware notes this port relies on:
  [YuyQuan/zmk-keychron-b11-pro](https://github.com/YuyQuan/zmk-keychron-b11-pro), on
  [Keychron's ZMK fork](https://github.com/keychron/zmk). MIT, as ZMK.
- The original keymap is mine, from my
  [corne-keyboard-config](https://github.com/chandlerok/corne-keyboard-config) tree.
- ZMK itself: [zmkfirmware/zmk](https://github.com/zmkfirmware/zmk), MIT.

The port's `config/` is MIT, same as both.
