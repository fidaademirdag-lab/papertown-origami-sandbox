# V2 第一阶段 · 真纸工作台

目标为兼容八张图谱、三套图例和纸谷手账，完成双纸型、翻面、单步展开、旋纸、整叠、对齐和裁剪。

在 `scripts/paper_sheet.gd` 中以 UV 保存压痕和剪口。未变动的折叠回放原折面，剪裁或翻转后的步骤仅反射幸存纸片。界面、输入及金线分别在 `workshop_ui.gd`、`workshop_scene.gd` 和 `workshop_marks.gd`。旧手账默认方纸。

2026-12-22 已完成。Godot 4.7.2 Forward+ 四套验收通过，共 1,061 项，零错误、零警告。M1 325 项，玩家模拟 298 项，离线 M2 217 项，联网 M2 221 项。飞龙套件继续沿用原评分标定，只有实际移除纸片的剪口才触发裁剪轮廓积分。

已逐张查看 `qa_shots/v2_p1/` 的四张实机图。按钮无重叠，对称剪纸的对称度为 1.0。操作和复测命令见 `README.md`。验收报告位于 `qa_shots/m1/metrics.json`、`qa_shots/v2_p1/player_sim_report.json` 和 `qa_shots/m2/metrics_m2_{offline,live}.json`。测试使用独立手账。
