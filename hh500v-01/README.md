# hh500v-01 (TCL LINKHUB HH500V / 01 机)

基线 = `origin/main` (aea2f22457)。本分支只放 01 机的改动，全部以 patch 形式留在本目录，
由 `apply.sh` 应用到 `feeds/qmodem`（feeds 不受本仓库 git 管理）。

## 0001-qmodem-gm801-ppp.patch（纯新增 91 行，无删改）

1. `modem_support.json` 新增 `modem_support.usb.gm801`，带 `id: 305a:1421`。
   根因：`detect_profile()` 先用 AT+CGMM 取型号（GM801 -> `gm801`），usb 表里只有 `gm800`；
   回退 `match_profile_by_id()` 又要求条目里有 `id: vid:pid`，305a 只出现在白名单和
   `manufacturer_id` 里，两个匹配路径都失败，扫描 5 次后 give up，LuCI 显示「未配置调制器」。
2. `generic.sh get_driver()` 支持 `qmodem.<section>.force_driver` 覆盖（仅新增 3 行）。
3. `modem_dial.sh` 新增 `ppp_dial()` / `ppp_hang()` / `ppp_chat_prepare()` 与 `driver=ppp` 分派。
   PPP 交给 netifd 的 `proto ppp` 托管（device `/dev/ttyUSB2`、`pppd_options=115200`、
   `persist=1`、`maxfail=0`），默认路由 / DNS / 防火墙随接口走，不再手工起 pppd。

## 用法

    cd /home/wsl/op/immortalwrt
    sh hh500v-01/apply.sh          # 幂等，已应用则跳过
    make -j$(nproc)

## 设备侧配置（sysupgrade -n 后需重设）

    uci set qmodem.3_1.apn='ctnet'
    uci set qmodem.3_1.enable_dial='1'
    # QMI 不通时切 PPP：
    uci set qmodem.3_1.force_driver='ppp'
    uci commit qmodem && /etc/init.d/qmodem_network restart

## 刷完即用（无需手敲 uci）

`modem_hook.sh` 的 `post_init` 分支对 `name=gm801` 的 section 自动补：
`force_driver=ppp`、`pdp_type=ip`、`apn=ctnet`（仅当尚未设置时不覆盖）。
所以 sysupgrade -n 之后，模组一被扫到就会按 PPP 拨号；`3_1v6` 也不再创建。
