> [!IMPORTANT]
> **公告（2026-12-30）：v1.3.16 已知 bug**
>
> 当前版本 v1.3.16 存在一些 bug：首页浏览时上下滚动会出现卡死；进入 App 有时会出现白屏。作者后续会修复，修复后会在此更新说明。在此之前如遇卡死/白屏，可尝试杀掉 App 后重新进入（临时办法，不保证对所有情况有效）。给大家带来不便，敬请谅解。

# LibreTV Glass

一款简约自然风的 iOS 影视站 App，采用苹果液态玻璃（Liquid Glass）设计，支持极度个性化自定义。

> 本 App 不内置任何影视源。所有内容来自用户自行添加的 Apple CMS V10 接口，请只添加你有权使用的源。

## 功能

- **源管理**：添加/编辑/启停/测活，支持订阅导入
- **聚合搜索**：跨源搜索，首页最新与分类浏览
- **播放**：多线路选集、倍速、断点续播、自动连播、全屏横屏
- **播放诊断**：播不了时自动换线、换源，并给出分流规则建议
- **收藏与历史**：收藏、观看记录、进度恢复
- **数据备份**：源/收藏/历史一键导出（密码加密）与导入
- **极度自定义**：主题、背景、玻璃效果、字体、布局、清晰度、画面比例等全部可调
- **接口代理**：可选 SOCKS5/HTTP 代理走接口请求，播放直连，免开关 VPN

## 安装

需要自签名安装（iOS 17+）。推荐用 [SideStore](https://sidestore.io) 添加订阅源，即可一键安装与更新：

```
https://github.com/anz911431-lgtm/Libretv-glass-ios/releases/latest/download/altstore.json
```

也可以在 [Releases](https://github.com/anz911431-lgtm/Libretv-glass-ios/releases) 下载未签名 IPA，用 AltStore / Sideloadly 等工具签名安装。免费 Apple ID 签名有效期 7 天，需定期续签。

## 使用

1. 打开 App →「源管理」→ 添加你的 Apple CMS 接口地址
2. 回到首页即可浏览与搜索
3. 播放或加载遇到问题，先看 App 内「使用说明」的排查章节

## 隐私

- 无账号、无统计、无广告，不收集任何数据
- 源站地址、收藏、历史只存在本机
- 代理密码存系统钥匙串；备份文件密码加密

## 构建

推送到 `main` 分支后，GitHub Actions 会自动构建未签名 IPA 并发布到 Releases。本地构建需要 Xcode 26 与 XcodeGen：

```bash
xcodegen generate
open LibreTVGlass.xcodeproj
```

## 说明

本项目为个人学习作品，与 LibreTV 官方无关。使用者自行添加的源站内容由使用者负责，请遵守当地法律法规。

## 贡献者

- **anz911431-lgtm** — 项目发起与维护
- **Muse**（Meta AI）— 主要开发：功能实现、液态玻璃界面、播放诊断、安全加固与发布维护
- **Claude**（Anthropic）— 代码评估与优化：播放控制层、稳定性与数据容错改进

## 许可证

本项目以 [GNU General Public License v3.0](LICENSE) 开源。你可以自由使用、修改和分发本项目，但修改后的版本在分发时必须同样以 GPL-3.0 开源，并保留原版权声明。详见 [LICENSE](LICENSE) 文件。
