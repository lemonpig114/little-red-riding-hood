# 半个钟头 · 完整管弦乐

## 第六稿 · 鼓点引入与第二轮变奏

用 `py tools/dawn_music_samples.py` 补齐 VSCO 库中的小军鼓和通鼓（共校验 80 个文件）。依次运行 `py tools/dawn_music_full.py --v6`、`py tools/dawn_music_drum_compare.py --v6 --audit`、`py tools/dawn_music_pack.py --v6`。成品在 full_v6，分轨在 render_v6。第八组为架子鼓，底鼓与踩镲由合成生成。第七组保留管弦打击乐及倒放的实录镲。MIDI 的反向镲仅标记位置，实际听感以音频为准。

1:22 开始逐渐加密，1:28.33、1:29.37 两次重音，1:30.42 第一轮，1:45.11 第二轮。第 55 小节右手高音多留近一拍，小提琴在第三拍演奏三连音。Variation_AB 前半保留原句，后半变奏。Light 将鼓声降至约 38%，保持反向镲不变，再匹配平均能量。

## 第五稿 · 入口三击

沿用第四稿时间轴。高潮片段从全曲 1:24.42 开始。第 44 小节其他声部提前收住，钢琴在片段约 3.91、4.61、5.31 秒逐拍重复同一和弦，中提琴和定音鼓同拍加强。去掉片段 11.04 秒的钢琴右手上行音，让小提琴接完下行句。第二轮原样保留。

重建依次用 `py tools/dawn_music_full.py --v5`、`py tools/dawn_music_pack.py --v5`。输出位于 full_v5，分轨缓存在 render_v5。已有第四稿 WAV 时，运行 `py tools/dawn_music_v4_compare.py --v5` 生成两版对照与独奏。

## 第四稿 · 钢琴主奏

沿用第三稿钢琴变奏，入场前最后四小节改为每分钟 91、93、93、86 拍，三个短重音改成两记和弦。两轮高潮从 1:30.42 和 1:45.11 开始，1:59.62 接回主题。旋律保持原有落拍，补入钢琴低八度和长音内声部，开放高频，减轻最高音采样的低频敲击与起音尖峰。

按下方说明准备采样，运行 `py tools/dawn_music_full.py --v4` 和 `py tools/dawn_music_pack.py --v4`。输出目录 full_v4，缓存 render_v4。已有第三稿钢琴完整版时，运行 `py tools/dawn_music_v4_compare.py` 导出两段按平均能量匹配的 38 秒对照和独立归一化钢琴片段。第 6 秒进入高潮。

## 第三稿 · 高潮实验

三版均为 72 小节，约 2 分 30 秒，未加哼唱。前 40 小节沿用第二稿。1:22 起加速，短重音后留出一点空白，1:29.74 手风琴或钢琴进入。1:44.43 第二轮重现，1:51.49 起把第一轮向下的答句抬高，1:58.94 回到第八版，2:15.45 收回钢琴。

| 版本 | 领奏和起句 | 命令参数 |
| --- | --- | --- |
| [钢琴](../../exports/dawn/music/full_v3p/Half_an_Hour.mp3) | 第八版前四音，钢琴八度加强，第一轮弦乐稍让开 | `--piano` |
| [手风琴](../../exports/dawn/music/full_v3a/Half_an_Hour.mp3) | 同一主题变奏，合成簧片主奏 | `--v3` |
| [高音起句](../../exports/dawn/music/full_v3b/Half_an_Hour.mp3) | 合成簧片主奏，每轮前四小节换新旋律，后四小节保留共同答句 | `--alt` |

在下方重建和打包命令后分别加表内参数。谱面改动在 tools/dawn_music_refrain.py。输出目录与分轨缓存分别使用 full_v3p、full_v3a、full_v3b 和 render_v3p、render_v3a、render_v3b。钢琴版七组分轨，另两版多一组合成手风琴，未使用手风琴录音。三版均渲染后运行 `py tools/dawn_music_crest_compare.py` 导出相同区间。下文具体时间、分轨说明为前两稿记录。

## 第二稿

第 21–28 小节（0:41 起）保留原木管问答，钢琴左手恢复强弱弱。右手在两次起句时短弹主题的前四音，竖琴在后半句回应。第 45–52 小节（1:30 起）从小调开始，圆号把主题的上跳和重复音拉长，钢琴与低弦在弱拍之间加重音；后半段小提琴接回原来的短句并推向高音。最后留下紧张的和声，接 1:47 的主题。保留三拍子和原有时间轴。

先按下方说明准备依赖和采样。第二稿从项目根目录或解包目录运行 `py tools/dawn_music_full.py --v2` 和 `py tools/dawn_music_pack.py --v2`，成品在 exports/dawn/music/full_v2，分轨缓存为 RedhoodMusic/render_v2。省略参数会生成第一稿。两稿都生成后可运行 `py tools/dawn_music_compare.py`，对比片段仅做平均能量匹配，先旧后新。

## 第一稿时间表

64 小节，三拍子，约 2 分 18 秒。第八版是旋律基准。前奏保留四小节，第五小节进入的钢琴保留原有的 26 个音和轻重。小节从 1 开始计数，脚本里从 0 开始。

| 时间 | 起始小节 | 听什么 |
| --- | --- | --- |
| 0:00 | 1 | 钢琴左手独自走四小节。 |
| 0:08.5 | 5 | 第八版主题，第一次完整弹出。 |
| 0:25 | 13 | 低一层的单簧管与钢琴一起唱前半句，长笛接后半句，竖琴从空隙里出现。 |
| 0:41 | 21 | 新写的长句像林子里透进来的光，长笛先唱，单簧管回答。 |
| 0:58 | 29 | 开头的音型落入低声部，圆号回应，大鼓开始出现。 |
| 1:14 | 37 | 中提琴短弓、大提琴拨弦和定音鼓往前推。三拍子略加速。 |
| 1:30 | 45 | 小提琴展开长句，圆号在下面托住。 |
| 1:47 | 53 | 第八版重新出现，木管、高弦和钢琴同唱。 |
| 2:03 | 61 | 慢下来，钢琴重提四个音，竖琴回应，最后只听琴音散去。 |

## 编辑

七组立体声 FLAC 均为 32 kHz、24 位，起点与 WAV 完全一致。全部从零秒导入，音量推子放在 0 dB，保持立体声，关闭自动拉伸和响度归一化。混响已包含在各组内。按顺序为钢琴、竖琴、木管、弦乐长音、弦乐短音、圆号、打击乐。分轨叠加与 WAV 采样差值峰值小于 0.000001。

MIDI 包括速度轨和 14 条乐器轨。首音从第一拍开始，和音频对齐时整体后移 0.32 秒。音频留有额外混响尾巴。通用 MIDI 播放器仅供看谱和改音，特殊奏法、起音提前量、声场与细节力度以渲染脚本和分轨为准。用于进度变化时，可先在同一时间轴上试听去掉 06、07 两轨的版本。尚未制作游戏内切换。

## 重建

在项目根目录或解压目录使用 Python 3.13、NumPy、soundfile、mido、FFmpeg 和 curl。先运行 `py tools/dawn_music_samples.py`，再运行 `py tools/dawn_music_full.py`。需要联网下载音源，缓存位于 Windows 本地应用数据目录 RedhoodMusic 下，钢琴在临时目录 redhood-piano。输出在 exports/dawn/music/full，FLAC 分轨在 RedhoodMusic/render。用 `py tools/dawn_music_pack.py` 复核并打包。

乐谱在 tools/dawn_music_score.py，速度、声部音量和混响在 tools/dawn_music_full.py，原主题在 tools/dawn_music_phrases.py。未包含外部采样库。

## 音源署名

钢琴使用 Alexander Holm 的 [Salamander Grand Piano](https://archive.org/details/SalamanderGrandPianoV3)，经 Tone.js 分发，按 [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) 使用。已移调、滤波、调整包络并混音。发布时保留署名。

管弦乐使用 Versilian Studios 的 [VSCO 2 Community Edition](https://versilian-studios.com/vsco-community/)，CC0。[固定版本](https://github.com/sgossner/VSCO-2-CE/tree/440300901dfe9275fd84e0b7763af1f8443ae62e)的 76 个文件通过 Git 文件摘要校验。做了采样移调、弓弦和气息起音修整、力度曲线和混响。
