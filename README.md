# 黄果短剧 · HarmonyOS 原生版

基于 HarmonyOS ArkTS + ArkUI（HDS）原生开发的短剧观看应用。相比 Flutter 版本，直接复用系统的 ArkUI 渲染、AVPlayer 播放器和网络栈，安装包体积从 ~105 MB 降到 ~200 KB。

## 功能特性

- **首页**：热门剧集网格、状态/热度筛选、分页加载
- **搜索**：关键词搜索短剧与演员
- **详情**：剧集信息、选集列表、观看历史
- **播放**：AVPlayer 原生播放、进度记忆与续播、±10 秒跳转
- **播放控制**：倍速（1.0/1.25/1.5/2.0）、画面比例切换（原始比例/裁剪填充/拉伸铺满）、下一话
- **自适应布局**：手机竖屏单栏；2in1/平板宽屏 HdsNavigation 自动分栏，左侧列表与右侧播放区之间可拖动分隔条调整宽度
- **封面解密**：站点封面为 AES-128-CBC 密文，内置解密后转 PixelMap 显示

## 技术栈

| 项目 | 方案 |
| --- | --- |
| 语言 / UI | ArkTS + ArkUI，UIDesignKit（HdsNavigation / HdsTabs） |
| 网络 | `@ohos.net.http` + `@kit.RemoteCommunicationKit` |
| 播放 | `@ohos.multimedia.media` AVPlayer + XComponent |
| 存储 | `@ohos.data.preferences` |
| 架构 | 模块级 `NavPathStack` 单例导航 + ComponentV2 状态管理 |
| SDK | compatibleSdk 6.1.0(23)，targetSdk 26 |

## 目录结构

```
huangguo/
├── AppScope/                    # 应用级配置与图标
├── entry/src/main/
│   ├── ets/
│   │   ├── api/                 # 接口层（ApiClient / 图片解密 / 偏好存储）
│   │   ├── common/              # 主题 token、沉浸式窗口、导航栈、材质门禁
│   │   ├── components/          # DramaCard / CryptoImage
│   │   ├── entryability/        # EntryAbility
│   │   ├── model/               # 数据模型
│   │   └── pages/               # 首页/搜索/我的/详情/播放
│   ├── resources/               # 字符串、颜色、媒体、页面配置
│   └── module.json5
├── build-profile.json5          # 构建配置（不含签名密钥）
├── hvigorfile.ts
└── oh-package.json5
```

## 构建

### DevEco Studio

用 DevEco Studio 打开工程根目录，选择 `entry` 模块，Build > Build HAP(s)。

### 命令行

```bash
export DEVECO_SDK_HOME="<DevEco Studio 安装目录>/sdk"
<DevEco Studio 安装目录>/tools/hvigor/bin/hvigorw.bat \
  assembleHap --mode module -p module=entry@default \
  -p product=default -p buildMode=release --no-daemon
```

产物在 `entry/build/default/outputs/default/`：
- `entry-default-unsigned.hap` — 未签名发行包
- `entry-default-signed.hap` — 签名包（需先配置签名）

## 本地签名

本仓库**不包含任何签名证书、profile 或密钥密码**（`.gitignore` 已屏蔽）。要在真机安装，请用以下任一方式：

1. **DevEco Studio 自动签名**：File > Project Structure > Project > Signing Configs，勾选 Automatically generate signature，登录华为账号后自动生成并写入本地 `build-profile.json5`。
2. **手动配置**：在本机 `build-profile.json5` 的 `app.signingConfigs` 中填入自己的 `certpath` / `profile` / `storeFile` 及密码，再构建 signed 包。

签名配置属于本地私有信息，提交前请确认 `git status` 中没有证书文件被跟踪。

## 数据来源与声明

应用通过公开接口 `https://huangguoai.com` 获取剧集信息与播放地址；封面图片的 AES 解密参数来自站点前端脚本。本项目仅作技术学习与个人使用，请勿用于商业用途或绕过站点正常授权机制。若站点接口或加密方式变更，需同步调整 `api/ApiClient.ets` 与 `api/ImageCrypto.ets`。
