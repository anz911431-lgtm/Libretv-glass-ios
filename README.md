# LibreTV Glass（iOS 原生 SwiftUI 影视站）

简约大自然气息 + 苹果液态玻璃（Liquid Glass）设计的 iOS 原生影视站 App 源码。
功能对齐网页版：源管理（Apple CMS V10 接口，用户自填，**不内置任何影视源**）、
跨源聚合搜索、首页最新/分类、详情选集多线路、AVPlayer 播放 HLS
（倍速、断点续播、自动连播）、收藏与观看历史、直达链接播放。
极度个性化设置：主题色、背景风格、玻璃透明度、柔光模糊、圆角、字体大小、
海报列数、默认倍速、自动连播、深色模式等，全部持久化并实时生效。

**v1.1.7 一键更新通道：** 工作流构建后自动发布 GitHub Release
（IPA + altstore.json 订阅源）。在 SideStore/AltStore 添加订阅源
`https://github.com/anz911431-lgtm/Libretv-glass-ios/releases/latest/download/altstore.json`
即可像正常 App 一样点更新、自动重签覆盖安装。App「我的」页新增
「检查更新」，发现新版可直达 SideStore 更新或打开发布页。

**v1.1.6 与 GitHub 仓库版合并：** 仓库 main 是 v1.1.1 快照，
GitHub Copilot 的两个修复 PR（#1/#2，saveProgress 命名冲突）
未合并；本版已吸收 PR #2 的四处运行时修复（探测结果过期守卫、
首页分页源集一致、搜索竞态守卫、按源 UUID 匹配），并包含
v1.1.2–v1.1.5 全部改动（播放诊断、测活重试、首页并发、
滑块偏移、播放黑屏修复），作为合并后的统一版本推回仓库。

**v1.1.5 真机反馈修复三处：**
- 首页加载慢：16 个源此前串行请求且全部回来才上屏。改并发聚合、
  谁先回来谁先显示，单源超时压到 10 秒只试 2 轮；搜索同样增量上屏。
- 底部液态玻璃滑块下沉偏移：ZStack 纵向居中又加了 y=6 偏移，
  滑块探出栏外；偏移改 0 与栏体对齐。
- 播放黑屏无声无提示：AVPlayer 此前不带浏览器请求头，源站 CDN
  拒绝分片时只黑屏。现带 UA + Referer 起播，激活音频会话，
  缓冲时显示「正在连接播放源…」，15 秒未出画面判定失败走
  诊断/自动换线，不再无限黑屏。

**v1.1.4 修复源测活 `The network connection was lost`（-1005）：**
网页版由服务器代请求，App 是手机直连，个别源直连时连接被中途断开。
接口请求改独立会话（不复用坏连接），网络错误自动重试 3 轮换请求头，
最后一轮 http/https 互换再试；仍失败给出中文原因与小火箭
DIRECT / PROXY 切换排查指引（使用说明同步新增该条）。

**v1.1.3 修复 GitHub Actions 构建失败：** `PlayerView.teardown(saveProgress:)` 的
Bool 参数遮蔽了同名方法 `saveProgress(at:)`，Xcode 报
`cannot call value of non-function type 'Bool'`；参数内部名改
`shouldSaveProgress`，调用处不变。

**v1.1.2 同步网页版播放诊断（针对「分流没问题、个别源播不了、连接不到源站」）：**
- 播放失败先诊断：提取这部片全部集数地址域名，并深探每条线路首集+尾集的
  播放列表收分片/密钥 CDN 域名（不只采样首集）；与已知直连清单比对，
  诊断面板逐条给出还没进小火箭规则的 `DOMAIN-SUFFIX,<域名>,DIRECT`
  可复制规则，带「已加好规则，重试播放」按钮。
- 自动探测并切换到能播的其他线路，保留播放进度；「个性化设置 → 播放器行为」
  新增「播放失败自动换线」开关（默认开，持久化）。
- http 播放地址自动升级 https 再试。
- 网页播放页线路（如 `/share/` 类、`.html` 结尾）识别跳过，
  详情页线路列表与选集格子会标记「网页页」，默认选第一条可播线路。
- 全部线路失败时，诊断面板可一键换源：跨其他启用源搜同名片，
  点候选即同集续播并保留进度（完整实现，非跳转搜索）。
- 失败检测：AVPlayerItem 状态 KVO + 播放失败通知 + 20 秒起播超时看门狗。
- 使用说明「播放不了时排查」节同步更新上述诊断流程。
- 示例域名统一为 `example.invalid` 占位；仍不内置任何影视源。

**v1.1.1 同步网页版底部液态玻璃滑块：** 选中项后为带镜面高光、边缘折射与主题色反光的玻璃胶囊，切页弹簧滑动带液体拉伸；按住底栏左右拖动可拖着滑块切页，拖动时放大变透、松手吸附最近标签。个性化设置新增「底部液态玻璃滑块」选项（液态玻璃 / 柔和色块 / 关闭）。

**v1.1.0 同步网页版改动：**
- 大自然气息加强：森绿远山剪影背景（浓度可调）、液态玻璃卡片与悬浮导航、深色森夜。
- 极度个性化设置升级：一键预设（7 种）、设置搜索、实时预览，外观 / 布局海报 /
  首页搜索 / 播放清晰度 / 画面比例与本机屏幕 / 播放器行为 / 备份重置共 7 组细调，
  设置可导出/导入 JSON 备份。
- 视频清晰度调节：自动/最高/2160p–360p/最省流，播放页可切换并显示当前实际
  分辨率与源站档位；多档 HLS 切 variant 播放，单档源用 preferredPeakBitRate
  限制峰值码率并如实提示。
- 播放画面比例：原画、1:2、4:3、16:9、21:9、9:16、1:1、本机屏幕、当前窗口、
  任意自定义宽高；设置里显示本机屏幕分辨率/倍率/比例并适配；填充方式
  （完整/铺满/拉伸）、缩放、偏移、亮度/对比度/饱和度可调
  （滤镜为 SwiftUI 图层滤镜，非 CIFilter 逐帧处理）。
- 使用说明独立页（首页右上角书本按钮、「我的」页入口）：快速上手、VPN 与小火箭
  分流、播放不了排查、清晰度与比例、个性化设置；首页无常驻 VPN 横幅。
- 源站 403 处理：浏览器式请求头 + 403/429 换策略重试；原生 App 本机直连源站。
- 小火箭分流规则生成：「我的 → 网络与 VPN」根据已添加源与播放列表探测到的
  分片/密钥 CDN 域名，生成逐条可复制可勾选的 DOMAIN-SUFFIX,...,DIRECT 清单
  与逐步指引（全局路由选「配置」等）。

> ⚠️ 诚实说明：本工程是在 Linux 环境里编写的，那里没有 Xcode / iOS SDK，
> 所以**没有直接编译出 IPA，也没有在真机上验证过**。交付的是完整源码工程
> + GitHub Actions 工作流：你在 GitHub 上跑一次，就能在 macOS 云端编译出
> 未签名 IPA，再用你自己的 Apple ID 手动签名安装。

---

## 拿到 IPA 的步骤（约 10 分钟）

### 1. 把工程推到你自己的 GitHub

1. 在 GitHub 新建一个**私有**仓库（例如 `libretv-glass-ios`），不要勾选初始化 README。
2. 把本工程目录里的全部文件上传到仓库根目录。注意 `.github/workflows/build-ipa.yml`
   这个隐藏目录也要一起上传（网页上传容易漏掉隐藏文件，推荐用 git 命令）：

```bash
cd libretv-glass-ios
git init
git add -A
git commit -m "LibreTV Glass iOS"
git branch -M main
git remote add origin https://github.com/你的用户名/libretv-glass-ios.git
git push -u origin main
```

### 2. 跑 GitHub Actions 编译

- push 到 `main` 分支会自动触发构建；也可以到仓库 **Actions** 页，
  选择 **Build unsigned IPA** → **Run workflow** 手动触发。
- 工作流会在 macOS runner 上：安装 XcodeGen → 生成工程 →
  `xcodebuild` 无签名构建 → 打包成 `LibreTVGlass-unsigned.ipa`。
- 构建成功后，在该次运行页面底部的 **Artifacts** 里下载
  `LibreTVGlass-unsigned-ipa`，解压得到 `LibreTVGlass-unsigned.ipa`。

### 3. 自己签名安装到 iPhone

任选一种工具，用你自己的 Apple ID 签名：

- **AltStore / SideStore**：电脑装 AltServer（SideStore 可免电脑续签），
  手机装 AltStore 后在里面选这个 IPA 安装。
- **Sideloadly**：电脑打开 Sideloadly，拖入 IPA，填 Apple ID，点 Start。

签名时工具会自动把 Bundle ID 改成带你团队后缀的形式
（源码里占位的是 `com.example.libretvglass`，不用手动改）。
首次打开如提示「不受信任的开发者」，到
**设置 → 通用 → VPN与设备管理** 里信任你的 Apple ID。

### 4. 免费 Apple ID 的限制（重要）

- 免费 Apple ID 签名的 App **7 天后过期**，需要重新签名/续签
  （AltStore/SideStore 可自动续签，保持同一 Wi-Fi 即可）。
- 免费账号同时最多装 3 个自签名 App。
- 如果你有付费开发者账号（99 美元/年），签名有效期为 1 年。

---

## 本地用 Xcode 打开（有 Mac 时）

```bash
brew install xcodegen
xcodegen generate
open LibreTVGlass.xcodeproj
```

在 Xcode 里选你的签名团队后即可真机运行。部署目标 iOS 17+；
液态玻璃原生效果（`glassEffect`）需要 iOS 26 系统，
iOS 17–25 自动用毛玻璃材质 + 高光描边兜底，观感接近。

---

## 使用说明

1. 打开 App → **我的 → 源管理** → 添加你有权使用的 Apple CMS V10 接口，
   地址形如 `https://example.invalid/api.php/provide/vod/`，可先点「测试连接」。
2. 首页自动聚合所有启用源的最新更新；搜索页跨源并发搜索并合并同名结果。
3. 详情页可选线路、选集；播放页支持 0.75–3 倍速、自动连播、断点续播。
4. 搜索页底部可粘贴 m3u8/mp4 直达链接直接播放。
5. **我的 → 个性化设置**：预设、搜索、7 组细调全部可调，拖滑块实时预览。
6. 开 VPN 播不了时看**使用说明 → VPN 与小火箭分流**，再到
   **我的 → 网络与 VPN** 生成直连规则加进小火箭。

## 工程结构

```
libretv-glass-ios/
├── project.yml                        # XcodeGen 工程定义
├── .github/workflows/build-ipa.yml    # 云端编译 unsigned IPA
└── LibreTVGlass/
    ├── LibreTVGlassApp.swift          # 入口 + 液态玻璃悬浮底栏
    ├── Models.swift                   # 源/影片/收藏/历史模型 + CMS 解析
    ├── CMSClient.swift                # Apple CMS V10 接口客户端
    ├── Store.swift                    # 本地持久化（源/收藏/历史）
    ├── Settings.swift                 # 个性化设置存储
    ├── Glass.swift                    # 液态玻璃设计系统（卡片/滑块/开关/分段）
    ├── PosterViews.swift              # 海报卡片与网格
    ├── HomeSearchViews.swift          # 首页 + 跨源聚合搜索
    ├── DetailView.swift               # 详情选集多线路
    ├── PlayerView.swift               # AVPlayer 播放 + 直达链接
    ├── LibraryViews.swift             # 收藏 + 观看历史
    ├── SourcesView.swift              # 源管理（增删改/启停/测活）
    ├── SettingsView.swift             # 极度个性化设置 + 我的
    ├── PlaybackOptions.swift          # 清晰度/画面比例/本机屏幕参数
    ├── PlaylistProbe.swift            # HLS 档位与 CDN 域名探测 + 分流规则生成
    ├── PlaybackDiagnosis.swift        # 播放诊断：全集数域名提取/网页页识别/https 升级
    ├── GuideView.swift                # 使用说明 + 网络与 VPN（小火箭分流）
    └── Assets.xcassets/               # App 图标
```

## 已知限制 / 未验证项

- 未在真机编译运行验证（编写环境无 Xcode）；代码已逐文件自查，
  若 Actions 构建报错，把日志发回即可修复。
- 播放依赖源站返回的 m3u8/mp4 直链；部分源站有防盗链/地区限制时可能播不了，
  这是源站问题，换源即可。
- 不支持订阅 JSON / TVBox 配置批量导入（网页版有），原生版逐个添加源。
- 后台播放、画中画未做（自定义播放层支持 AirPlay 外放；系统全屏按钮未接入）。
- 视频滤镜为 SwiftUI 图层滤镜（亮度/对比度/饱和度），非 CIFilter 逐帧处理。
- 清晰度切档依赖源站提供多档 master playlist；单档源只能限制峰值码率。
- 设置用 UserDefaults 持久化（效果与 @AppStorage 等价，改动实时生效）。
- v1.1.2 播放诊断未真机实测：诊断面板的「还没进规则」是与 App 已知直连清单
  （源站域名 + 此前探测记录）比对的结果，App 读不到小火箭的实际配置；
  若规则已加进小火箭但 App 清单里没有，面板仍会列出，逐条核对即可，
  面板在无缺失时也会给出全部规则供核对。深探上限为每条线路首尾集、
  合计最多 24 条播放列表（并发 6），集数地址域名则全部覆盖。
  网页播放页识别为保守判断（/share/、.html 等强信号），
  个别伪装成媒体地址的网页页仍可能起播失败，此时自动换线/诊断面板兜底。
  20 秒起播超时在极慢网络下可能误判失败并触发换线，可在设置里关自动换线。
