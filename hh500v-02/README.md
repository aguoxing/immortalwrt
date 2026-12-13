hh500v-02: 1426 baseline (2026-12-12 14:26) -> quiet final (15:00)
Tag: hh500v-02-final-20261212

== What is on this branch ==

- target/linux/qualcommax/image/ipq807x.mk: drop kmod-mhi-pci-generic from DEVICE_PACKAGES
  (mirrors vendor behaviour: stock rootfs ships mhi_pci_generic.ko.bak). MHI probe powered the
  SDX55 over PCIe, AT never answered, and the resulting error recovery rebooted the whole box.
- target/linux/qualcommax/dts/ipq8072-linkhub-hh500v.dts: &wifi status="disabled" (02 radio OTP
  chains < HH500V BDF, Q6 asserts and drags the modem down).
- feeds.conf.default: add src-git qmodem https://github.com/FUjr/QModem.git;main so the feed used
  by the two patches below is reproducible from a clean checkout.
- hh500v-02/0001-qmodem-at-only-1402.patch: qmodem side changes (modem_scand AT-only branch for
  slots without a net device + 305a:1402 port rule with the correct AT port 1.2 + scan_pcie_usb_tty
  + fastat timeout). This is a mixed patch (feed repo + main repo), so apply the two halves:
    git apply --include='target/linux/*' hh500v-02/0001-qmodem-at-only-1402.patch
    git -C feeds/qmodem apply --exclude='target/linux/*' ../../hh500v-02/0001-qmodem-at-only-1402.patch
- hh500v-02/0003-qmodem-ppp-dial.patch: 01's PPP dial logic, ported to this unit (0002 quiet
  watchdog removed on 2026-12-13 at the owner's request). Adds:
    * generic.sh   - get_driver() honours qmodem.<section>.force_driver (same as 01).
    * modem_dial.sh- ppp_dial / ppp_hang / ppp_chat_prepare / ppp_port_select, dial+hange
      dispatch, and set_if() writing proto=ppp, device=/dev/ttyUSB2, pppd_options=115200,
      persist=1 maxfail=0 holdoff=10 ipv6=0 peerdns=1 auto=0.
    * modem_hook.sh- post_init fills force_driver=ppp / pdp_type=ip / apn=ctnet for name
      gm800-1402 when unset (never overwrites user values).
    * modem_support.json - gm800-1402 modes += ppp.
    * etc/config/qmodem  - enable_dial back to 1 (no quiet_* knobs, no qmodem_quiet service).
  Apply with: git -C feeds/qmodem apply ../../hh500v-02/0003-qmodem-ppp-dial.patch
  Ordering on a clean feeds/qmodem checkout:
    0001 (qmodem half) -> 0003
  NOTE: this unit's AT port and PPP data port are the SAME ttyUSB2 (1402 = DIAG + invalid +
  AT-MODEM), unlike 01 (AT=ttyUSB1, PPP=ttyUSB2). Any qmodem/LuCI AT read while pppd owns the
  port lands in the PPP byte stream; expect link flaps if status polling is triggered.

== Final verification (15:00 quiet image — historical; 0002 removed 2026-12-13) ==

Squashfs contains etc/init.d/qmodem_quiet, etc/rc.d/S98qmodem_quiet,
usr/share/qmodem/modem_quiet.sh and the new main options; MHI PCI generic driver still absent.
Boot timeline (logread / dmesg):
  24.66s   /dev/ttyUSB2 appears; qmodem_quiet waits 3s, then AT+CFUN=0 -> OK (06:34:58)
  06:35:05 qmodem_network: cfg:3_1 current:0;target:0 (no dial)
           added modem section=3_1 name=gm800-1402, at_port=/dev/ttyUSB2
  57.26s   one-shot "usb 3-1: USB disconnect" (power-on self reset; the first CFUN=0 cannot
           prevent it)
  98.68s   re-enumeration
  06:36:29 daemon re-check sees CFUN back at 1/4, re-applies AT+CFUN=0 -> OK
  06:36:46 modem section re-added; no further USB disconnect up to 06:39:31 (~3 min)
Conclusion: the 30s watchdog re-apply is what makes this unit stable; no image rebuild needed.
Post-flash state: 305a:1402, three option ports, AT+ZSWITCH? = +ZSWITCH: x, no /dev/wwan*,
lspci still shows 01:00.0 SDX55 without a driver (MHI intentionally not loaded).

== SIM / AT port notes (corrected 15:44) ==

- The 12-11 "qmodem can detect the modem but cannot read SIM" case WAS a code/config bug:
  the AI-added "305a:1402": {"include": ["1.1"]} pinned the AT port to ttyUSB1, while the real
  AT port is 1.2 -> /dev/ttyUSB2. Restoring the hh.ubi originals gave +CPIN: READY on ttyUSB2.
  This is fixed here by 0001 (include: ["1.2"]); AT+ZSWITCH? answering on /dev/ttyUSB2 proves
  the correct port is in use.
- DO NOT read the 12-12 "+CPIN: SIM failure" / "+CGSN: +CME ERROR: memory failure" as proof of
  a broken SIM stack: those replies came from the correct ttyUSB2 while the 15:00 image had
  already applied AT+CFUN=0. CFUN=0 (minimum functionality) leaves the SIM interface
  uninitialised, so +CPIN? errors in that state carry no diagnostic value.
- To actually judge the SIM, open a short window (stop the daemon, restore CFUN, test, then
  start the daemon again so CFUN=0 is re-applied):
    /etc/init.d/qmodem_quiet stop
    tom_modem -d /dev/ttyUSB2 -o a -c "AT+CFUN=1,1" -t 5
    sleep 30
    tom_modem -d /dev/ttyUSB2 -o a -c "AT+CPIN?" -t 5; tom_modem -d /dev/ttyUSB2 -o a -c "AT+CGSN" -t 5
    /etc/init.d/qmodem_quiet start
  +CPIN: READY -> SIM/card slot fine, PPP (01's proven ATD*99# route) is worth trying next.
  Still SIM failure with CFUN=1 -> only then consider card slot / power / modem NVM
  (AT+ZSWITCH=8 legacy) or an actual modem firmware package.
- AT+ZSWITCH=x on this PCIe-form unit only changes the reported mode in NVM, not the USB
  composition: pid stays 305a:1402 with three ports (M.2 CONFIG_3 hardware strapping).
  Therefore 01's "switch back to 1421/QMI" method does NOT apply to 02. There is no RMNET/QMI
  interface in the 1402 composition; the AT-only qmodem path is the only one that works.

== Deliverables (E:\project\geek\web-uboot) ==

  immortalwrt-hh500v-02-20261212-1500-factory.ubi      md5 cd1e00d8480389461561d7840390b25c
  immortalwrt-hh500v-02-20261212-1500-sysupgrade.bin   md5 f00d63874ab37175093157210449f0db
  immortalwrt-hh500v-02-20261212-1426-{factory.ubi,sysupgrade.bin}  rollback baseline
  hh500v-01-20261212-1250-{factory.ubi,sysupgrade.bin} 01 final (tag hh500v-01-final-20261212)
  hh.ubi                                               vendor baseline that can read SIM
Flash the *-factory.ubi (UBI# header) via uBootKit; -squashfs-factory.bin (FIT) is rejected with
invalid_factory_firmware. uBootKit "update and reboot" switches NAND slot: check whether the boot
log shows "ubi0: attaching mtd2" (new slot) or mtd0 (old slot) before concluding a flash failed.

== 2026-12-13: quiet watchdog dropped, 01 PPP dial enabled ==

Owner decision: drop the boot-time quiet settings/scripts, use 01's dial logic, rebuild.

- No quiet_* option and no qmodem_quiet service/script exist in this image any more; qmodem will
  dial (PPP), which puts the modem online (CFUN=1) and starts the radio. Every measured CFUN=1
  session on this unit ended in "usb 3-1: USB disconnect" after ~75-90 s, then a fixed ~42 s
  re-enumeration window, repeating.
- post_init fills force_driver=ppp / pdp_type=ip / apn=ctnet for name gm800-1402 when unset, so
  the first boot after flashing dials ATD*99***1# on /dev/ttyUSB2 without manual config.
    change APN: uci set qmodem.3_1.apn='<apn>'; uci commit qmodem; /etc/init.d/qmodem restart
    stop dial : uci set qmodem.main.enable_dial=0; uci commit qmodem; reboot
- Silencing by hand (watchdog is gone, so it has to be manual now):
    uci set qmodem.main.enable_dial=0; uci commit qmodem
    /etc/init.d/qmodem_network stop; killall modem_dial.sh; killall modem_scand
    tom_modem -d /dev/ttyUSB2 -o a -c "AT+CFUN=0" -t 5
  Keep the 1500 quiet factory.ubi at hand as the rollback image for dial tests.
