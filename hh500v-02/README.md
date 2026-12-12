hh500v-02 baseline (2026-12-12 14:26) -> quiet final (15:00)

- target/linux/qualcommax/image/ipq807x.mk: drop kmod-mhi-pci-generic from DEVICE_PACKAGES
  (mirrors vendor behaviour: stock rootfs ships mhi_pci_generic.ko.bak). MHI probe powered the
  SDX55 over PCIe, AT never answered, and the resulting error recovery rebooted the whole box.
- hh500v-02/0001-qmodem-at-only-1402.patch: qmodem side changes (modem_scand AT-only branch for
  slots without a net device + 305a:1402 port rule with the correct AT port 1.2 + scan_pcie_usb_tty
  + fastat timeout). This is a mixed patch (feed repo + main repo), so apply the two halves:
  git apply --include='target/linux/*' hh500v-02/0001-qmodem-at-only-1402.patch
  git -C feeds/qmodem apply --exclude='target/linux/*' ../../hh500v-02/0001-qmodem-at-only-1402.patch
- hh500v-02/0002-qmodem-cfun0-quiet.patch: boot-time "quiet modem" for this unit. Its SIM/radio
  stack is broken (+CPIN: SIM failure, +CGSN: memory failure); with CFUN=1 the modem resets its
  USB link every ~90s and drags the board into reboot. Measured: enable_dial=0 -> 3 -> 5 USB
  disconnects in 180s; AT+CFUN=0 -> 8 -> 8 in 180s. The patch adds:
    * usr/share/qmodem/modem_quiet.sh  - wait for /dev/ttyUSB2, send AT+CFUN=0 under the same
      /var/lock/qmodem-at-*.lock as qmodem's at()/fastat(), then re-check every 30s and re-apply
      if USB re-enumeration restores CFUN=1.
    * etc/init.d/qmodem_quiet          - procd instance, START=98 (S98qmodem_quiet auto-linked).
    * etc/config/qmodem                - main.enable_dial=0 (no dial attempts) and the
      quiet_modem / quiet_at_port / quiet_delay / quiet_interval / quiet_wait_max /
      quiet_at_cmd / quiet_check_cmd knobs.
  Apply with: git -C feeds/qmodem apply ../../hh500v-02/0002-qmodem-cfun0-quiet.patch
  Disable at runtime: uci set qmodem.main.quiet_modem=0; uci commit qmodem; reboot
  (or /etc/init.d/qmodem_quiet stop). Re-enable dial with qmodem.main.enable_dial=1.

Verified in the 15:00 image: squashfs contains etc/init.d/qmodem_quiet, etc/rc.d/S98qmodem_quiet,
usr/share/qmodem/modem_quiet.sh and the new main options; MHI PCI generic driver still absent.
