# SamFWDumper｜从三星固件里提取镜像

把三星完整固件的 **ZIP 下载链接**粘贴到 GitHub，服务器就会帮你下载、解压，再把选中的文件打包给你。电脑不用装开发工具，也不用连接手机。**这不是刷机工具，不会修改手机。**

[开始提取](https://github.com/xcdh119/SamFWDumper/actions/workflows/dump.yml) · [查看提取结果](https://github.com/xcdh119/SamFWDumper/releases) · [第一次用 Google 云端硬盘？先点这里](#drive) · [7 天后令牌过期续期](#renew)

> [!WARNING]
> 只处理你有权使用和发布的固件。公开仓库的运行记录和发布结果可能被任何人看到。不要粘贴带登录凭据、临时令牌的长链接。即使仓库是私有的，上传到 GoFile 的文件也不受 GitHub 仓库权限保护。

## 第一步：准备一个链接

- **普通下载地址**：点开就能直接下载完整固件 ZIP。需要登录、输入验证码或点击广告的介绍页不算直链。普通直链不用配置 Google。
- **Google Drive（谷歌云端硬盘）**：在文件旁点「⋮」→「分享」→「复制链接」。选文件，不要选文件夹。链接通常像 `https://drive.google.com/file/d/文件编号/view`。第一次用要先完成下方的[授权设置](#drive)，即使是公开文件也一样。授权账号必须有下载权限，不用把私人文件改成公开。

## 第二步：让 GitHub 开始工作

1. 登录有仓库写入权限的 GitHub 账号，打开 [Images Extractor（提取镜像）](https://github.com/xcdh119/SamFWDumper/actions/workflows/dump.yml)。不要选旁边的 System Files Extractor，那是另一个任务。
2. 点右边 **Run workflow（运行工作流）** 展开表单，分支保留 `main`。
3. 把链接粘贴到 **Firmware ZIP URL**。第一次使用，其他选项保持下表默认值即可。
4. 点表单底部绿色的 **Run workflow**。回到任务列表，点最上面这一次，再点 **dump** 查看进度。黄色表示等待或运行中，绿色对勾表示成功，红叉表示失败。任务开始后可以关闭网页。

| 页面选项 | 默认值 | 怎么选 |
|---|---|---|
| Compression level（压缩等级） | `0` | 最快，仍然会压缩。数字越大通常越慢 |
| Upload destination（保存位置） | `github releases` | 在仓库发布页下载。改选 `gofile` 会上传到第三方网盘 |
| `vendor_boot.img` | 已勾选 | 厂商启动镜像 |
| `boot.img` | 已勾选 | 启动镜像 |
| `init_boot.img` | 已勾选 | 初始启动镜像 |
| `dtbo.img` | 已勾选 | 硬件配置镜像 |

只需要一个文件，就取消另外三个勾。至少留一个。不同机型不一定包含全部四项，绿色对勾不代表四个文件都存在。

## 第三步：取回文件

打开 [Releases（发布页）](https://github.com/xcdh119/SamFWDumper/releases)，核对时间和固件版本，再展开 **Assets（附件）**。点需要的 `.img.xz` 文件，解压一次才是 `.img`；如果已经是 `.img`，不用再解压。Windows 可用 [7-Zip](https://www.7-zip.org/)，Mac 可用 [Keka](https://www.keka.io/)。不要下载 **Source code**，那是工具的源代码。

选择 GoFile 时，请查看发布说明或 `links.txt` 里的链接。即使选择 GitHub Releases，当前脚本也会把超过 2 GiB 的单个附件发到 GoFile。不能接受第三方存储时，不要用这个流程处理敏感文件。

<a id="drive"></a>
## 第一次使用 Google Drive：给 GitHub 下载权限

**目标：把三项授权信息分别保存到 GitHub 的保险箱（Secrets）。** 以后只贴分享链接，工作流会自动更新短期访问令牌。授权不是解除限额，Google 仍然可以限制下载。

> [!IMPORTANT]
> 下方的只读权限可读取账号有权访问的所有 Drive 文件，不限于这一个固件。建议用专用 Google 账号，只分享需要的固件给它。仅向可信人员开放仓库写权限。不要将密钥发给别人、写进代码、贴到运行表单或截图分享。

### A. 打开 Google 的下载接口

1. 用准备下载固件的账号打开 [Google Cloud 控制台](https://console.cloud.google.com/)，点页面顶部的项目选择框 → **新建项目**，名称可填 `SamFWDumper`。创建后选中这个项目，下面所有操作都在同一个项目中完成。
2. 打开 [Google Drive API](https://console.cloud.google.com/apis/library/drive.googleapis.com)，点 **启用**。如果显示「管理」，说明已经开启。
3. 打开 [Google Auth Platform](https://console.cloud.google.com/auth/overview)。首次使用点「开始」，应用名称可填 `SamFWDumper`，支持邮箱和联系邮箱填自己的邮箱。个人账号选择「外部」。按提示完成创建。
4. 在「受众群体 / Audience」中，如果状态为「测试」，在「测试用户」里添加你下载文件用的 Google 邮箱并保存。在「数据访问 / Data Access」→「添加或移除范围」搜索并选择 `https://www.googleapis.com/auth/drive.readonly`，更新并保存。

### B. 拿到前两项：客户端 ID 和客户端密钥

1. 打开 [客户端 / Clients](https://console.cloud.google.com/auth/clients)，点击「创建客户端」，应用类型选 **Web 应用**。
2. 找到 **已获授权的重定向 URI**（不是 JavaScript 来源），点「添加 URI」，原样粘贴下面一行，末尾不要加斜杠：

```text
https://developers.google.com/oauthplayground
```

3. 点「创建」。安全保存 **Client ID（客户端 ID）** 和 **Client Secret（客户端密钥）**。若提示密钥只显示一次，请在关闭窗口前保存好。

### C. 拿到第三项：刷新令牌

1. 打开 Google 官方 [OAuth 2.0 Playground](https://developers.google.com/oauthplayground/)，点右上角齿轮。**Access type** 选 `Offline`，勾选 **Use your own OAuth credentials**，填入上一步的 ID 和密钥，关闭设置面板。
2. 在左侧 **Step 1** 下方的输入框粘贴这一整行：

```text
https://www.googleapis.com/auth/drive.readonly
```

3. 点 **Authorize APIs**，选有权下载固件的 Google 账号。确认是自己刚创建的应用和只读权限，再按 Google 提示完成授权。若被拒绝，检查测试用户和账号政策。
4. 回到 **Step 2**，点 **Exchange authorization code for tokens**。复制 **Refresh token**，不是 **Access token**。如果没有刷新令牌，检查齿轮里的 `Offline`，选择强制显示同意页面后重新授权。

### D. 把三项分别放进 GitHub

打开 [本仓库的 Actions Secrets 设置](https://github.com/xcdh119/SamFWDumper/settings/secrets/actions)。点击 **New repository secret**，在 **Name** 填左边的英文名，**Secret** 粘贴右边对应的值，点 **Add secret**。重复三次，每次只存一项。

| Name（照抄） | Secret（填自己的值） |
|---|---|
| `GDRIVE_CLIENT_ID` | B 步的 Client ID |
| `GDRIVE_CLIENT_SECRET` | B 步的 Client Secret |
| `GDRIVE_REFRESH_TOKEN` | C 步的 Refresh token |

保存后只能看到名称是正常的。确认三个名字都在，再回到[提取页面](https://github.com/xcdh119/SamFWDumper/actions/workflows/dump.yml)运行。不再使用时，可在 [Google 账号授权管理](https://myaccount.google.com/connections) 撤销授权，并删除对应的三个 Secrets。

<a id="renew"></a>
### E. 7 天后令牌过期怎么续期？

外部应用处于测试模式时，`GDRIVE_REFRESH_TOKEN` 每 **7 天**会自动过期（运行日志会报 `400: invalid_grant` 或 `401`）。**不用重做 A、B 步**，前两项长期有效，只需重新拿一次刷新令牌并覆盖第三项：

1. 准备好之前的 **Client ID** 和 **Client Secret**。如果忘了保存密钥（GitHub 保存后无法查看明文），打开 [Google Cloud 客户端页面](https://console.cloud.google.com/auth/clients)（顶部确认选对项目）点进原来的 Web 客户端：复制客户端 ID，再点「添加密钥」生成新密钥，稍后把 GitHub 里的 `GDRIVE_CLIENT_SECRET` 一并更新即可。
2. 打开 [OAuth 2.0 Playground](https://developers.google.com/oauthplayground/)，点右上角齿轮：**Access type** 选 `Offline`，**Force prompt** 选 `Consent Screen`（强制弹出同意页，确保返回新的刷新令牌），勾选 **Use your own OAuth credentials** 并填入 ID 和密钥，关闭设置面板。
3. 在左侧 **Step 1** 底部输入框粘贴 `https://www.googleapis.com/auth/drive.readonly`，点 **Authorize APIs**，选测试用户里的 Google 账号完成授权；跳到 **Step 2** 后点 **Exchange authorization code for tokens**，复制新的 **Refresh token**（不是 Access token）。
4. 打开 [本仓库的 Actions Secrets 设置](https://github.com/xcdh119/SamFWDumper/settings/secrets/actions)，找到 `GDRIVE_REFRESH_TOKEN` 点右侧**铅笔图标（编辑）**，粘贴新值并点 **Update secret** 保存即可。

## 出现红叉怎么办？

点开失败的任务 → **dump** → 展开带红叉的步骤，读最后几行。不要只看 `exit code 1`，具体原因通常在它上面。

| 看到的内容 | 下一步 |
|---|---|
| 找不到 Run workflow | 确认已登录、仓库已启用 Actions、你有写入权限，且左侧选中了 Images Extractor |
| `Configure GitHub Actions repository secrets` | 按 D 步补齐提示中的名字，注意下划线 |
| `redirect_uri_mismatch` | 检查 B 步的网址，确保没多空格或斜杠，Playground 勾选了使用自己的凭据 |
| `invalid_grant` 或 `401` | 授权可能已失效。外部应用处于测试模式时，此权限的刷新令牌通常 7 天过期。按 [E 步](#renew)重新获取并更新 `GDRIVE_REFRESH_TOKEN` |
| `download quota exceeded` | Google 限制了下载。稍后再试，可能需要 24 小时；不要连续重跑 |
| 其他 `403` 或 `404` | 用授权的账号确认文件仍在且允许下载，再检查 API 是否启用、分享链接是否完整 |
| `HTML page`、`No valid ZIP` 或只有 2 KB | 下载到的可能是网页而非固件。检查直链是否过期、是否需要登录，以及文件是否确实为 ZIP |
| 找不到 AP 或镜像 | 检查是否选了包含 AP 包的三星完整固件，以及机型是否有你勾选的分区 |

## 来源、许可与致谢

本版本基于 [Xiatsuma/SamFWDumper](https://github.com/Xiatsuma/SamFWDumper)，调整了提取选项和 Google Drive 下载方式。仅限个人及非商业用途，详见 [PolyForm Noncommercial License 1.0.0](LICENSE)。商业授权请联系原作者。

Required Notice: Copyright (C) 2026 Xiatsuma (https://github.com/Xiatsuma)

原作者关于分发的说明：无论是否修改，仅允许通过原仓库的 GitHub 官方 fork 机制再分发；禁止直接复制、重新上传或建立独立仓库。

感谢 [SamFW](https://samfw.com) 提供固件来源，感谢 [Ravindu Deshan](https://github.com/ravindu644)、[DevCatowa](https://github.com/DevCat3)、[QOS3](https://github.com/QOS3) 和 [MRX7014](https://github.com/mrx7014) 的贡献与支持。

<details>
<summary>使用的开源工具和第三方服务</summary>

- [nmeum/android-tools](https://github.com/nmeum/android-tools) (Apache-2.0) - simg2img, img2simg, ext2simg, append2simg
- [LonelyFool/lpunpack_and_lpmake](https://github.com/LonelyFool/lpunpack_and_lpmake) (Apache-2.0) - lpunpack, lpdump, lpmake
- [sekaiacg/erofs-utils](https://github.com/sekaiacg/erofs-utils) (GPL-2.0/Apache-2.0) - EROFS 文件系统工具
- [AOSP platform/external/avb](https://android.googlesource.com/platform/external/avb) (Apache-2.0) - avbtool
- [AOSP platform/external/e2fsprogs](https://android.googlesource.com/platform/external/e2fsprogs) (Apache-2.0) - e2fsdroid, mke2fs.android
- [AOSP platform/external/f2fs-tools](https://android.googlesource.com/platform/external/f2fs-tools) (Apache-2.0) - make_f2fs, sload_f2fs
- [AOSP platform/system/tools/mkbootimg](https://android.googlesource.com/platform/system/tools/mkbootimg) (Apache-2.0) - mkbootimg, unpack_bootimg, repack_bootimg
- [AOSP platform/system/libufdt](https://android.googlesource.com/platform/system/libufdt) (Apache-2.0) - mkdtboimg
- [tytso/e2fsprogs](https://github.com/tytso/e2fsprogs) (GPL-2.0/LGPL-2.1) - debugfs
- [tukaani/xz](https://github.com/tukaani-project/xz) (LGPL-2.1/GPL-2.0) - xz 压缩
- [lz4](https://github.com/lz4/lz4) (BSD-2-Clause) - LZ4 压缩

上传服务： [GoFile API](https://gofile.io/api).

</details>
