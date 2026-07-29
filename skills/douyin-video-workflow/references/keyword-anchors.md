# `keyword_anchors.json` 与 ChatCut 对时导出

`keyword_anchors.json` 是旁白锁定后的唯一对时数据源。文稿、旁白哈希、动效与音效任一项变化，都必须重新提取或核验。

## 文稿标记

在 `SCRIPT.md` 的口播正文中用 `『』` 标出需要画面或声音响应的关键词：

```text
都说 AI 能提效，我试了一次，结果『一团糟』。
```

列表项、主体完整揭示、转场、警示与完成事件都必须各有一个标记。标记按文稿和旁白中的出现顺序唯一匹配；重复关键词也按顺序匹配。

## ChatCut 词级时间输入

`extract-anchors.sh` 接受 JSON 顶层 `words`、`tokens` 或 `items` 数组，也接受 `segments[].words`。推荐使用明确秒数字段：

```json
{
  "time_unit": "seconds",
  "words": [
    {"text": "结果", "start_s": 2.00, "end_s": 2.20},
    {"text": "一团糟", "start_s": 2.20, "end_s": 2.65}
  ]
}
```

也支持 `start_ms` / `end_ms`、`start_frame` / `end_frame`，或由顶层 `time_unit` 声明的 `start` / `end`。无法按顺序匹配全部标记时，脚本失败且不写出半成品。

```bash
bash scripts/extract-anchors.sh \
  --script SCRIPT.md \
  --words timeline/chatcut-words.json \
  --audio assets/audio/voice-master-VO_LOCKED_DO_NOT_TRIM.mp3 \
  --output keyword_anchors.json \
  --voice doubao:xiaohe \
  --speed-ratio 1.07
```

脚本会写入锁定音频的 SHA-256、时长、总帧数、关键词帧和默认 motion / SFX 触发器。编辑时把默认 motion target 与音效选择落实到 HyperFrames 和 ChatCut；不得手工维护另一份帧表。

## ChatCut 时间线核验输入

从 ChatCut 取得事件后，归一化导出为：

```json
{
  "version": 1,
  "fps": 30,
  "audio_sha256": "<与锁定旁白相同的64位哈希>",
  "motion_events": [
    {"anchor_id": "A01", "target": "MG-A01", "frame": 64}
  ],
  "sfx_cues": [
    {"anchor_id": "A01", "cue": "library:deep-short-whoosh", "frame": 65}
  ]
}
```

核验命令：

```bash
bash scripts/check-anchors.sh \
  keyword_anchors.json \
  timeline/chatcut-timeline-export.json \
  verify/V1/anchors-diff.md
```

音频哈希不一致、缺事件、SFX cue 为空或任一误差超过 3 帧，均退出非零。
