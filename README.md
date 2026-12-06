# Clear User Restrictions

开机后清除阻止「应用克隆 / 私密空间 / 手机分身 / 工作资料」的 user restriction：

- `no_add_user`
- `no_add_clone_profile`
- `no_add_private_profile`
- `no_add_managed_profile`

## 原理

Android 13+ 的 clone profile、Android 15+ 的 private profile，在设备存在
Device Owner 时默认 restriction 为 `true`；部分 DPC 也会设置 `no_add_user`。
本模块在开机 late_start 阶段（system_server 就绪后）用：

```
pm set-user-restriction --user 0 <key> 0
```

将其清零，并在启动后前 4 分钟每 15 秒复查一次，防止被 DPM 重新注入。

## 看门狗与状态回显

- 轮询 `pm list users` 直到 system_server 就绪，再等 `sys.boot_completed`
- 清除后读回 `pm get-user-restriction --user 0 --all` 验证四条是否都不为 `true`
- 结果写回 `module.prop` 的 `description`，模块详情页可直接看到
  「开机清除成功…」或「开机清除失败…」，同时写一份 `status.txt`
- 守护循环结束后再验证一次，写入最终状态

## 手动测试

```
sh /data/adb/modules/clear_user_restrictions/service.sh --check
```

（`--once` 是 `--check` 的别名）

## 已验证

- Android 16 / HyperOS 3.0.308，KernelSU（uapi 6）
- 四个 key 设 `1` 后 `pm get-user-restriction --user 0 --all` 可见 `true`
- 执行 `service.sh --check` 后全部变为 `false`，`module.prop` 的 description 变为成功文案

## 注意

- Android 16 的 `pm` 要求数值 `1`/`0`，传 `true`/`false` 会报
  `Error: valid value not specified`。
- post-fs-data 阶段无法完成此操作：`system_server` 未启动、`pm` 不可用，
  且 Android 16 上 restriction 没有稳定的 XML 文件可改（`restrictions.xml` 不存在）。
- 恢复 / 卸载：删除 `/data/adb/modules/clear_user_restrictions`
  （或 `/data/adb/modules_update/clear_user_restrictions`）后重启。
- 如果设备以后真的转为 DeviceOwner，AOSP 可能会把 clone/private profile
  的默认值重新注入；模块的守护循环能处理一部分，但不保证永久生效。
