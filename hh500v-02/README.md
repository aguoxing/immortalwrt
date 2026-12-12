hh500v-02 baseline (2026-12-12 14:26)

- target/linux/qualcommax/image/ipq807x.mk: drop kmod-mhi-pci-generic from DEVICE_PACKAGES
  (mirrors vendor behaviour: stock rootfs ships mhi_pci_generic.ko.bak). MHI probe powered the
  SDX55 over PCIe, AT never answered, and the resulting error recovery rebooted the whole box.
- hh500v-02/0001-qmodem-at-only-1402.patch: qmodem side changes (modem_scand AT-only branch for
  slots without a net device + 305a:1402 port rule with the correct AT port 1.2 + scan_pcie_usb_tty
  + fastat timeout). Apply with: git -C feeds/qmodem apply ../hh500v-02/0001-qmodem-at-only-1402.patch
