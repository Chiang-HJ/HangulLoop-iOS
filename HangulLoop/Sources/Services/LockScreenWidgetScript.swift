import Foundation

enum LockScreenWidgetScript {
    static let bookmarkName = "HangulLoop"
    static let fileDisplayPath = "檔案 → 我的 iPhone → 韓語記憶卡 → today_words.json"

    static let scriptableSource: String = #"""
// Variables used by Scriptable.
// These must be at the very top of the file. Do not edit.
// icon-color: deep-brown; icon-glyph: book-open;

const BOOKMARK_NAME = "HangulLoop";
const REFRESH_MINUTES = 15;
const SHOW_ROMANIZATION = true;

function getTodayKey() {
  const now = new Date();
  const y = now.getFullYear();
  const m = String(now.getMonth() + 1).padStart(2, "0");
  const d = String(now.getDate()).padStart(2, "0");
  return `${y}-${m}-${d}`;
}

async function loadPayload() {
  let fm = FileManager.local();
  let hasBookmark = false;
  try {
    hasBookmark = fm.bookmarkExists(BOOKMARK_NAME);
  } catch (e) {
    hasBookmark = false;
  }

  if (!hasBookmark) {
    try {
      const cloudFm = FileManager.iCloud();
      if (cloudFm.bookmarkExists(BOOKMARK_NAME)) {
        fm = cloudFm;
        hasBookmark = true;
      }
    } catch (e) {
      // iCloud Drive disabled on device; ignore safely
    }
  }

  if (!hasBookmark) {
    return { status: "missing_bookmark" };
  }

  try {
    let targetPath = fm.bookmarkedPath(BOOKMARK_NAME);
    if (fm.isDirectory(targetPath)) {
      targetPath = fm.joinPath(targetPath, "today_words.json");
    }
    if (!fm.fileExists(targetPath)) {
      return { status: "missing_file" };
    }
    if (typeof fm.isFileStoredIniCloud === "function" && fm.isFileStoredIniCloud(targetPath)) {
      await fm.downloadFileFromiCloud(targetPath);
    }
    const raw = fm.readString(targetPath);
    const data = JSON.parse(raw);
    const todayKey = getTodayKey();
    const list = Array.isArray(data.words) ? data.words : [];
    if (data.dateKey !== todayKey || list.length === 0) {
      return { status: "empty_today", words: [] };
    }
    return { status: "ok", dateKey: todayKey, words: list };
  } catch (e) {
    return { status: "parse_error" };
  }
}

function nextWordIndex(dateKey, total) {
  if (total <= 1) return 0;
  const localFm = FileManager.local();
  const statePath = localFm.joinPath(localFm.documentsDirectory(), "hangulloop_widget_state.json");
  try {
    let idx = 0;
    if (localFm.fileExists(statePath)) {
      const prev = JSON.parse(localFm.readString(statePath));
      if (prev && prev.dateKey === dateKey && typeof prev.index === "number") {
        idx = (prev.index + 1) % total;
      }
    }
    localFm.writeString(statePath, JSON.stringify({ dateKey, index: idx }));
    return idx;
  } catch (e) {
    return Math.floor(Date.now() / (REFRESH_MINUTES * 60 * 1000)) % total;
  }
}

function shortMeaning(text) {
  if (!text) return "";
  const first = String(text).split(/[、，,;/]/)[0].trim();
  return first || String(text).trim();
}

async function buildWidget() {
  const widget = new ListWidget();
  widget.refreshAfterDate = new Date(Date.now() + REFRESH_MINUTES * 60 * 1000);
  const family = config.widgetFamily || "accessoryRectangular";
  const isHomeScreen = family !== "accessoryRectangular" && family !== "accessoryCircular" && family !== "accessoryInline";
  const result = await loadPayload();

  if (family === "accessoryRectangular" || family === "accessoryCircular") {
    widget.addAccessoryWidgetBackground = true;
  } else if (isHomeScreen) {
    widget.backgroundColor = new Color("#1F1B18");
  }

  const applyHomeTextColor = (el, hex) => {
    if (isHomeScreen) {
      el.textColor = new Color(hex);
    }
  };

  if (result.status !== "ok") {
    let title = "今日尚未記住單字";
    let sub = "回韓語記憶卡按記住了";
    if (result.status === "missing_bookmark") {
      title = "尚未設定書籤";
      sub = "請新增書籤 HangulLoop";
    } else if (result.status === "missing_file") {
      title = "找不到同步檔";
      sub = "請先開啟韓語記憶卡";
    } else if (result.status === "parse_error") {
      title = "同步檔讀取失敗";
      sub = "請回設定頁重整同步檔";
    }

    if (family === "accessoryInline") {
      const t = widget.addText(title);
      t.lineLimit = 1;
      return widget;
    }
    if (family === "accessoryCircular") {
      const t = widget.addText("韓語");
      t.font = Font.boldSystemFont(15);
      t.centerAlignText();
      return widget;
    }

    widget.setPadding(4, 8, 4, 8);
    widget.addSpacer();
    const t1 = widget.addText(title);
    t1.font = Font.boldSystemFont(16);
    t1.centerAlignText();
    t1.lineLimit = 1;
    t1.minimumScaleFactor = 0.7;
    applyHomeTextColor(t1, "#FBF8F2");
    widget.addSpacer(2);
    const t2 = widget.addText(sub);
    t2.font = Font.regularSystemFont(12);
    t2.textOpacity = 0.85;
    t2.centerAlignText();
    t2.lineLimit = 1;
    t2.minimumScaleFactor = 0.75;
    applyHomeTextColor(t2, "#D6CFC5");
    widget.addSpacer();
    return widget;
  }

  const idx = nextWordIndex(result.dateKey, result.words.length);
  const word = result.words[idx];
  const korean = String(word.korean || "");
  const roman = String(word.romanization || "").trim();
  const meaning = String(word.meaning || "").trim();

  if (family === "accessoryInline") {
    const line = widget.addText(`${korean} ${shortMeaning(meaning)}`);
    line.lineLimit = 1;
    return widget;
  }

  if (family === "accessoryCircular") {
    const k = widget.addText(korean);
    k.font = Font.boldSystemFont(15);
    k.lineLimit = 1;
    k.minimumScaleFactor = 0.5;
    k.centerAlignText();
    const m = widget.addText(shortMeaning(meaning));
    m.font = Font.semiboldSystemFont(10);
    m.textOpacity = 0.88;
    m.lineLimit = 1;
    m.minimumScaleFactor = 0.6;
    m.centerAlignText();
    return widget;
  }

  widget.setPadding(1, 6, 1, 6);
  widget.addSpacer();

  const kText = widget.addText(korean);
  kText.font = Font.boldSystemFont(SHOW_ROMANIZATION && roman.length > 0 ? 24 : 28);
  kText.centerAlignText();
  kText.lineLimit = 1;
  kText.minimumScaleFactor = 0.55;
  applyHomeTextColor(kText, "#FBF8F2");

  if (SHOW_ROMANIZATION && roman.length > 0) {
    const rText = widget.addText(`[${roman}]`);
    rText.font = Font.mediumSystemFont(13);
    rText.textOpacity = 0.88;
    rText.centerAlignText();
    rText.lineLimit = 1;
    rText.minimumScaleFactor = 0.65;
    applyHomeTextColor(rText, "#E5A38C");
  } else {
    widget.addSpacer(2);
  }

  const mText = widget.addText(meaning);
  mText.font = Font.semiboldSystemFont(SHOW_ROMANIZATION && roman.length > 0 ? 15 : 17);
  mText.textOpacity = 0.96;
  mText.centerAlignText();
  mText.lineLimit = 1;
  mText.minimumScaleFactor = 0.65;
  applyHomeTextColor(mText, "#F4EFE6");

  widget.addSpacer();
  return widget;
}

const widget = await buildWidget();
if (config.runsInWidget) {
  Script.setWidget(widget);
} else if (typeof widget.presentAccessoryRectangular === "function") {
  await widget.presentAccessoryRectangular();
} else {
  await widget.presentSmall();
}
Script.complete();
"""#
}
