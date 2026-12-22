#!/usr/bin/env python3
"""Repeatable Font-as-Code builder for ELEMENT WARS v5.

Downloads official SIL OFL 1.1 variable fonts from Google Fonts into a temporary
cache, verifies license headers & Reserved Font Name rules, collects every glyph
used in godot/ plus a generous Traditional Chinese UI safety bank, instances
crisp STATIC font weights (preventing accidental ExtraLight 200 defaults), and
writes clean compact subsets + LICENSES.md into godot/assets/fonts/.

Usage:
    uv run --with fonttools --with brotli python3 tools/build_fonts.py
"""
from __future__ import annotations

import json
import sys
import tempfile
import urllib.request
from pathlib import Path

from fontTools.subset import Options, Subsetter
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "godot" / "assets" / "fonts"

SOURCES = {
    "noto_sans_tc": {
        "ttf": "https://raw.githubusercontent.com/google/fonts/main/ofl/notosanstc/NotoSansTC%5Bwght%5D.ttf",
        "ofl": "https://raw.githubusercontent.com/google/fonts/main/ofl/notosanstc/OFL.txt",
        "family": "Noto Sans TC",
    },
    "noto_serif_tc": {
        "ttf": "https://raw.githubusercontent.com/google/fonts/main/ofl/notoseriftc/NotoSerifTC%5Bwght%5D.ttf",
        "ofl": "https://raw.githubusercontent.com/google/fonts/main/ofl/notoseriftc/OFL.txt",
        "family": "Noto Serif TC",
    },
    "cinzel": {
        "ttf": "https://raw.githubusercontent.com/google/fonts/main/ofl/cinzel/Cinzel%5Bwght%5D.ttf",
        "ofl": "https://raw.githubusercontent.com/google/fonts/main/ofl/cinzel/OFL.txt",
        "family": "Cinzel",
    },
}

# Extra safety bank for custom player-authored sandbox levels, numbers, symbols & UI text
SAFETY_TEXT = (
    "一二三四五六七八九十百千萬零壹貳參肆伍陸柒捌玖拾"
    "甲乙丙丁戊己庚辛壬癸東西南北上下左右前後中央內外高低遠近大小多寡強弱快慢新舊"
    "風火水雷冰霜電光暗影土石木金鐵銅銀砂雪霧煙雨雲塵油蠟毒酸蝕"
    "熱冷暖溫涼燥寒冬夏春秋晝夜晨昏日月的星月辰"
    "戰棋回合行動移動技能攻擊防禦護甲生命靈能序列封印物遺物權能代價詛咒祝福"
    "敵軍我軍友軍英雄首領領主騎士祭司狙擊獵犬縱火築牆磁爐導管鐵柱油桶水缸冰塊鐵楔"
    "蓄水迴廊煉油斷橋風嘯祭壇深淵斷橋引雷試煉學院遠征沙盒圖鑑設定語言音量全螢幕"
    "開始繼續重置悔棋結束取消確認確定返回離開關閉展開收合顯示隱藏儲存載入匯入匯出複製"
    "勝利失敗戰敗完勝崩潰通關畢業晉升休整淨化裝備配戴選擇目標範圍方向射程成本冷卻持續"
    "預演預告鎖定結算脈搏湧現連鎖共鳴過載閃爆熱震碎晶碎甲定身暈眩凍結潮濕覆油易碎鍍金"
    "燃燒蒸發凝結滑行碰撞墜落擊殺陣亡堵門鎮壓延遲攔截轉律增幅速投觸媒靈步推擊牽引磁吸"
    "阻擋遮蔽視線地形表面空域佔位狀態屬性數值比例縮放速度抖動景深視差靜音音效音樂美術"
    "藍圖立體紙雕劇場塔羅卡牌徽章標記提示說明教學課程目錄進度紀錄存檔重播校驗錯誤警告"
    "測試自訂編輯繪製擦除清空畫筆參數預設還原平衡多樣性評測推薦分析優化品質效率"
    "魔法勇士寶箱神器地圖路徑關卡章節波次階段條件規則手冊指南摘要詳情備註作者版本號"
    "點擊拖曳滑鼠滾輪按鍵快捷鍵空格鍵空白鍵確認鍵返回鍵方向鍵縮放平移旋轉復位"
    "繁體中文簡體中文英文日文韓文台灣香港澳門"
)


def download(url: str, dest: Path) -> Path:
    if dest.exists() and dest.stat().st_size > 1000:
        return dest
    print(f"  downloading {dest.name} ...")
    req = urllib.request.Request(url, headers={"User-Agent": "EW5-FontBuilder/1.0"})
    with urllib.request.urlopen(req, timeout=60) as resp:
        dest.write_bytes(resp.read())
    return dest


def collect_project_chars() -> set[int]:
    chars: set[str] = set(SAFETY_TEXT)
    # Printable ASCII & Latin-1 punctuation/math
    for cp in range(0x20, 0x7F):
        chars.add(chr(cp))
    for cp in range(0xA0, 0x100):
        chars.add(chr(cp))
    # General punctuation, arrows, math, geometric shapes, CJK punctuation, fullwidth
    ranges = [
        (0x2000, 0x2070),  # general punctuation (en/em dash, ellipsis, bullets, quotes)
        (0x2150, 0x2190),  # fractions & Roman numerals
        (0x2190, 0x21FF),  # arrows
        (0x2200, 0x2266),  # math operators
        (0x2460, 0x2474),  # circled numbers ①..⑳
        (0x25A0, 0x25FF),  # geometric shapes (◆◇●○◉▲△▼▾▴▸◈)
        (0x3000, 0x3040),  # CJK symbols & punctuation (、。〈〉《》「」『』【】〔〕)
        (0xFF00, 0xFF66),  # fullwidth ASCII & punctuation
    ]
    for lo, hi in ranges:
        for cp in range(lo, hi):
            chars.add(chr(cp))
    # Explicit curated dingbats/symbols retained in prose/text
    chars.update("✦✧✓✔✕✖✗✘·•※★☆♡♦♠♣♪♫→←↑↓↔↺↻⚠⚡❄❖❂")

    # Scan all scripts, levels, tests, and top-level docs
    for pattern in ("godot/scripts/**/*.gd", "godot/levels/**/*.json", "godot/tests/**/*.gd", "manual.md", "tech_spec.md"):
        for p in ROOT.glob(pattern):
            try:
                txt = p.read_text(encoding="utf-8", errors="ignore")
            except OSError:
                continue
            for ch in txt:
                cp = ord(ch)
                if 0x20 <= cp <= 0xFFFF and ch not in "\r\n\t":
                    chars.add(ch)
    return {ord(c) for c in chars}


def build_static_subset(src_ttf: Path, out_ttf: Path, weight: int, unicodes: set[int]) -> dict:
    font = TTFont(str(src_ttf))
    cmap = font.getBestCmap() or {}
    present_cps = sorted(cp for cp in unicodes if cp in cmap)

    # Instance static weight FIRST so Godot receives clean non-variable outlines
    # (prevents FreeType/Godot defaulting variable fonts to ExtraLight 200).
    if "fvar" in font:
        static_font = instancer.instantiateVariableFont(font, {"wght": float(weight)}, inplace=False)
    else:
        static_font = font

    # Strip unused vertical metrics and heavy tables safely while keeping GPOS/GSUB kerning & tnum
    opts = Options()
    opts.layout_features = ["kern", "liga", "clig", "calt", "mark", "mkmk", "tnum", "lnum", "onum", "pnum", "zero", "frac"]
    opts.name_IDs = [0, 1, 2, 3, 4, 5, 6, 9, 10, 11, 12, 13, 14]
    opts.name_legacy = True
    opts.name_languages = [0x0409, 0x0404]
    opts.notdef_glyph = True
    opts.notdef_outline = True
    opts.recommended_glyphs = True
    opts.desubroutinize = True
    opts.drop_tables += ["DSIG", "BASE", "VORG", "vhea", "vmtx"]
    opts.hinting = False  # Clean unhinted outlines render sharper under Godot light/auto-hinting & HiDPI scaling

    subsetter = Subsetter(options=opts)
    subsetter.populate(unicodes=present_cps)
    subsetter.subset(static_font)

    # Set clean OS/2 usWeightClass & subfamily so OS/Godot recognize weight accurately
    if "OS/2" in static_font:
        static_font["OS/2"].usWeightClass = weight

    out_ttf.parent.mkdir(parents=True, exist_ok=True)
    static_font.save(str(out_ttf))
    size_kb = out_ttf.stat().st_size / 1024.0
    sub_cmap = static_font.getBestCmap() or {}
    gsub_feats = []
    if "GSUB" in static_font and static_font["GSUB"].table.FeatureList:
        gsub_feats = sorted({fr.FeatureTag for fr in static_font["GSUB"].table.FeatureList.FeatureRecord})
    print(f"  wrote {out_ttf.name}: {size_kb:.1f} KB | {len(sub_cmap)} glyphs | wght={weight} | GSUB={gsub_feats}")
    return {
        "file": out_ttf.name,
        "weight": weight,
        "size_kb": round(size_kb, 1),
        "glyphs": len(sub_cmap),
        "gsub": gsub_feats,
    }


def write_licenses(ofl_texts: dict[str, str], meta: list[dict]) -> None:
    lines = [
        "# Font Licenses & Third-Party Notices",
        "",
        "All bundled typefaces in `godot/assets/fonts/` are open-source and licensed under",
        "the **SIL Open Font License, Version 1.1 (OFL-1.1)**, permitting commercial and",
        "non-commercial game distribution, embedding, subsetting, and static weight instancing.",
        "",
        "Reserved Font Name compliance: upstream `Noto Sans TC` OFL references Reserved Font Name",
        "`'Source'`, which none of the bundled subset font files or internal names use.",
        "Subsets are generated reproducibly by `tools/build_fonts.py` from upstream Google Fonts.",
        "",
        "## Bundled Files",
        "",
        "| File | Family | Weight | Glyphs | Size | Source | License |",
        "|---|---|---:|---:|---:|---|---|",
    ]
    fam_map = {
        "Cinzel": "Cinzel",
        "NotoSansTC": "Noto Sans TC",
        "NotoSerifTC": "Noto Serif TC",
    }
    url_map = {
        "Cinzel": "https://github.com/NDISCOVER/Cinzel",
        "Noto Sans TC": "https://github.com/notofonts/noto-cjk",
        "Noto Serif TC": "https://github.com/notofonts/noto-cjk",
    }
    for m in meta:
        prefix = m["file"].split("_")[0]
        fam = fam_map.get(prefix, prefix)
        lines.append(
            f"| `{m['file']}` | {fam} | {m['weight']} | {m['glyphs']} | {m['size_kb']} KB | {url_map.get(fam, '')} | SIL OFL 1.1 |"
        )
    lines.append("")
    for key, txt in ofl_texts.items():
        fam = SOURCES[key]["family"]
        lines.append(f"---\n\n## {fam} — SIL Open Font License 1.1\n")
        lines.append("```text")
        lines.append(txt.strip())
        lines.append("```\n")
    (OUT_DIR / "LICENSES.md").write_text("\n".join(lines), encoding="utf-8")
    print(f"  wrote LICENSES.md ({len(ofl_texts)} upstream OFL texts)")


def main() -> int:
    print("=== ELEMENT WARS v5 — Building SIL OFL 1.1 Static Font Suite ===")
    unicodes = collect_project_chars()
    print(f"Collected {len(unicodes)} unique target codepoints from project + safety bank.")

    with tempfile.TemporaryDirectory(prefix="ew5_fonts_") as tmp_s:
        tmp = Path(tmp_s)
        src_paths: dict[str, Path] = {}
        ofl_texts: dict[str, str] = {}
        for key, spec in SOURCES.items():
            src_paths[key] = download(spec["ttf"], tmp / f"{key}.ttf")
            ofl_p = download(spec["ofl"], tmp / f"{key}_OFL.txt")
            ofl_txt = ofl_p.read_text(encoding="utf-8")
            if "Reserved Font Name" in ofl_txt and "with Reserved Font Name" in ofl_txt:
                print(f"  [WARN] {key} declares a Reserved Font Name — check OFL text!", file=sys.stderr)
            ofl_texts[key] = ofl_txt

        # Verify Cinzel covers pure Latin + punctuation + digits cleanly
        latin_cps = set(range(0x20, 0x100)) | {ord(c) for c in "—–‘’“”•…·×÷±✦"}
        targets = [
            ("cinzel", OUT_DIR / "Cinzel_SemiBold.ttf", 600, latin_cps),
            ("cinzel", OUT_DIR / "Cinzel_Bold.ttf", 700, latin_cps),
            ("noto_sans_tc", OUT_DIR / "NotoSansTC_Medium.ttf", 500, unicodes),
            ("noto_sans_tc", OUT_DIR / "NotoSansTC_Bold.ttf", 700, unicodes),
            ("noto_serif_tc", OUT_DIR / "NotoSerifTC_SemiBold.ttf", 600, unicodes),
        ]
        meta = []
        for src_k, out_p, wght, cps in targets:
            meta.append(build_static_subset(src_paths[src_k], out_p, wght, cps))

        # Check coverage report on NotoSansTC_Medium against all CJK in godot/
        ns = TTFont(str(OUT_DIR / "NotoSansTC_Medium.ttf")).getBestCmap() or {}
        miss_cjk = []
        for p in ROOT.glob("godot/**/*"):
            if p.suffix in {".gd", ".json"} and p.is_file():
                for ch in p.read_text(encoding="utf-8", errors="ignore"):
                    if "\u4e00" <= ch <= "\u9fff" and ord(ch) not in ns:
                        miss_cjk.append(ch)
        miss_cjk = sorted(set(miss_cjk))
        print(f"  CJK coverage check (godot/**/*.gd,json): missing = {len(miss_cjk)} {''.join(miss_cjk)}")
        if miss_cjk:
            return 1

        write_licenses(ofl_texts, meta)
        (tmp / "meta.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")

    print("DONE! Remember to check file sizes <= 2MB and regenerate Godot .import files.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
