# RE2 Enemy ESP ｜ 生化危机2 重制版 敌人透视

一个基于 [REFramework](https://github.com/praydog/REFramework) 的《生化危机2 重制版》敌人透视小 Mod：
**3D 方框 + 骨骼透视 + 头部受击圈**，可穿墙显示，支持尸体过滤、距离限制、颜色/粗细自定义。

> 仅用于**单机离线**娱乐。请勿用于联机 / 竞技 / 任何商业化场景。

![screenshot](screenshots/preview.png)

## ✨ 功能

- **3D 立体方框**：透视显示敌人位置（可穿墙）
- **骨骼透视**：跟随丧尸动作的真实骨架（按距离显示，默认 30 米内）
- **头部受击圈**：在头部画一个空心圆环，方便瞄头
- **只显示存活**：自动过滤掉尸体
- 可调：显示距离 / 骨骼距离 / 骨骼数量 / 线宽 / 颜色 / 头部圈半径
- **F8** 一键开关；设置面板在 REF 菜单里

## 📦 系统要求

- Windows + PC 版《Resident Evil 2 重制版》（Steam / 微软商店 Xbox Game Pass 均可）
- [REFramework](https://github.com/praydog/REFramework/releases)（Lua 脚本需要它来加载）
- 建议游戏为 2023 年后的较新版本

## 🚀 安装

### 方式 A：用 Release 一键包（推荐）

到本仓库的 [Releases](../../releases) 页面下载 zip：

- `RE2_EnemyESP_v11.zip` —— 只含脚本（体积小），**前提是你已装好 REFramework**；
- `RE2_EnemyESP_v11_with_REFramework.zip` —— 已内置 REFramework 内核，解压即用。

把压缩包里的内容解压到**游戏根目录**（和 `re2.exe` 同一层）：

- Steam：库 → 右键游戏 → 管理 → 浏览本地文件
- 微软商店 / Xbox Game Pass：一般是 `...\XboxGames\RESIDENT EVIL 2\Content`

解压后目录应类似：

```
游戏根目录\
  re2.exe
  dinput8.dll                ← REFramework 内核（仅“含REF完整包”自带）
  reframework\
    autorun\
      enemy_esp.lua          ← 本 Mod
```

### 方式 B：手动安装（已装 REF 的用户）

1. 先装好 REFramework（把 `dinput8.dll` 放到游戏根目录，启动一次游戏让它生成 `reframework\` 目录）；
2. 把本仓库的 `enemy_esp.lua` 放到：
   ```
   游戏根目录\reframework\autorun\enemy_esp.lua
   ```
3. 重启游戏即可。

> 中文界面：把 `enemy_esp.zh.lua` 改名为 `enemy_esp.lua` 覆盖即可，但**需要中文字体**：
> 在 REF 菜单 `Configuration → Fonts` 选择 `NotoSansSC-Regular.otf`（字体文件自行准备）。

## 🎮 使用

1. 启动游戏，按 **Insert** 打开 REF 菜单；
2. 进入 `Script Generated UI → Enemy ESP (Box / Skeleton)`；
3. 勾选 **Enable ESP**（或直接按 **F8** 开关）。

| 选项 | 说明 |
| --- | --- |
| Enable ESP (F8) | 总开关 |
| 3D Box / 2D Box | 方框样式 |
| Skeleton ESP | 骨骼透视（跟随动作） |
| Skeleton Distance | 骨骼显示距离（默认 30 米） |
| Max Skeletons | 骨骼最多绘制数量（防掉帧） |
| Skeleton Thickness | 骨骼线宽 |
| Alive Only | 只显示活着的（过滤尸体） |
| Head Hitbox Ring | 头部受击空心圈 |
| Head Ring Radius | 头部圈半径（0 = 自动） |
| Max Draw Distance | 方框最大显示距离 |
| Color | 方框/骨骼颜色 |

## ❓ 常见问题

- **进游戏没反应 / 没有菜单？**
  确认 `dinput8.dll` 与 `reframework` 文件夹放在 `re2.exe` 同目录；微软商店版注意是 `Content` 那一层。
- **杀软报 `dinput8.dll` 有风险？**
  常见误报。REFramework 是注入型代理 DLL，很多模组都在用，加信任即可。本 Mod 自身只是 `.lua` 脚本，不含 DLL。
- **游戏更新后失效？**
  多半是 REFramework 版本需要跟着更新，到 REF 官方仓库下载新版 `dinput8.dll` 替换即可，脚本一般不用改。
- **界面是英文？**
  为避免中文字体变方块，默认英文界面；需要中文界面见上文“中文界面”。

## ⚠️ 免责声明

本项目仅供学习与**单机离线**娱乐使用。使用本 Mod 产生的一切后果由使用者自行承担。
本项目与 Capcom / 卡普空无任何关联，相关游戏商标归其所有。请勿用于联机、竞技或任何盈利行为。

## 🙏 致谢

- [praydog/REFramework](https://github.com/praydog/REFramework) —— 强大的 RE 引擎模组框架（MIT）
- 思路参考了社区各种 RE 引擎 ESP / Overlay 脚本

## 📄 许可证

本仓库的 Lua 脚本采用 **MIT License**，详见 [LICENSE](LICENSE)。
若你使用“含 REFramework 完整包”，其中 `dinput8.dll` 的版权归 [praydog/REFramework](https://github.com/praydog/REFramework) 所有，按其许可证分发。

## 📝 更新日志

见 [CHANGELOG.md](CHANGELOG.md)。

---

**English**: An enemy ESP (3D boxes + skeleton + head hitbox ring) for *Resident Evil 2 Remake*, built on REFramework. Single-player only. Drop `enemy_esp.lua` into `reframework/autorun/` and press F8. See Releases for ready-to-use zips.
