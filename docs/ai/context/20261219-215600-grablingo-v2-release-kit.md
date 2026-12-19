# 《拿捏英语 GrabLingo》v2 提审资料同步与 AIX 打包记录

- **时间**：2026-12-19 21:56 (JST)
- **分支与前置提交**：`main`（文档更新提交 `fa638f7`，基于 `5754552`）
- **对应应用构建号**：`2026-12-19.grablingo-v2.3-fast-lock`（`agent/AGENTS.md` `v0.2.0`，目标运行时 `AIUI 0.17.0`）

## 完成事项

1. **升级 `docs/release-kit.md` 至 v2 正式版**
   - 将旧版 `v1.0.2+`（居家寻宝 / 街头 3×3 BINGO / 生活小剧场 / Google Stitch HUD）全面更新为 **v2 多邻国风 AR 实景动作闯关智能体** 正式提审文案：
     - 无框纯黑 `#000000` 空间悬浮界面（保留 70%+ 视野）+ 原创教练小精灵 IP「芽芽」6 态动态立绘、新版近景绿鸟带蓝框小镜头图标、Lottie 动效与 5 种反馈短音效；
     - `S0` 开局一次四图扫房定制 5 道地道生活词块与手部微动作题（支持提前开局与一键盲抽）+ 分步状态机页面；
     - `1.32x ~ 1.44x` PCM + Web Audio 倍速自然朗读与播报/识别期镜腿防误触硬锁；
     - 五心血量 + `Lv.1 / Lv.2 / Lv.3（无字幕纯听）` 阶梯晋级 + 每轮 3 次「答词义线索、严禁剧透方位」语音提问小循环 + 前滑无限次免费重听；
     - 官方 `open` 模块 `api.account.getProfile()` 真实头像周榜联赛与 `scan` 万物收录私人词库。
   - 补齐 **国际站（`v1.0.9` 审核中，参评国际化单项奖）** 与 **国内站 AIUI Studio（Spatial Joy 2026 赛事进度页唯一关联查询源）** 的 Agent ID 区分说明，以及模拟器录屏须显著标注「模拟器实测」的提审规范。
   - 对齐 Spatial Joy 2026《听懂了就动手》赛道的官方评分权重（评委 70% + 用户指标 30%）。

2. **自动化测试、严格规范校验与 AIX CLI 打包**
   - `npm test`：6 套件 / 21 项单元测试全部通过（`fail: 0`）。
   - `npm run validate`（`validate_aiui_project.py agent --target-version 0.17.0 --strict`）：零错误通过，确认 `agent/config/vision.js` 与 `agent/config/leaderboard.js` 均为空密钥安全提交态。
   - `npx @yodaos-pkg/aix-cli@0.8.2 aix pack agent -o artifacts/grablingo.aix`：成功生成 `artifacts/grablingo.aix`（`254.64 KB`，共收录 43 个源文件）。

## 后续人工收尾项

- 使用参赛同账号登录**国内站 AIUI Studio**，导入仓库 `agent/` 目录（或 `artifacts/grablingo.aix`），复制 `docs/release-kit.md` 第二节 v2 文案与预览视频/截图提交审核，获取国内站最新 Agent ID 后填入 `https://spatialjoy.rokid.com/progress?id=15` 完成作品绑定（国际站 `v1.0.9` 保持审核中不动）。
