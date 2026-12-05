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

function getTodayKey() {
  const now = new Date();
  const y = now.getFullYear();
  const m = String(now.getMonth() + 1).padStart(2, "0");
  const d = String(now.getDate()).padStart(2, "0");
  return `${y}-${m}-${d}`;
}

async function loadPayload() {
  let fm = FileManager.local();
  if (!fm.bookmarkExists(BOOKMARK_NAME)) {
    const cloudFm = FileManager.iCloud();
    if (cloudFm.bookmarkExists(BOOKMARK_NAME)) {
      fm = cloudFm;
    } else {
      return { status: "missing_bookmark" };
    }
  }

  let targetPath = fm.bookmarkedPath(BOOKMARK_NAME);
  if (fm.isDirectory(targetPath)) {
    targetPath = fm.joinPath(targetPath, "today_words.json");
  }
  if (!fm.fileExists(targetPath)) {
    return { status: "missing_file" };
  }

  try {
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
  const result = await loadPayload();

  if (family === "accessoryRectangular" && typeof widget.addAccessoryWidgetBackground === "function") {
    widget.addAccessoryWidgetBackground();
  }

  if (result.status !== "ok") {
    let title = "今日尚未記住單字";
    let sub = "回韓語記憶卡按「記住了」即同步";
    if (result.status === "missing_bookmark") {
      title = "尚未設定檔案書籤";
      sub = "請在 Scriptable 新增書籤 HangulLoop";
    } else if (result.status === "missing_file") {
      title = "找不到 today_words.json";
      sub = "請先開啟一次韓語記憶卡";
    } else if (result.status === "parse_error") {
      title = "同步檔讀取失敗";
      sub = "請回韓語記憶卡設定頁重整";
    }

    if (family === "accessoryInline") {
      const t = widget.addText(title);
      t.lineLimit = 1;
      return widget;
    }
    if (family === "accessoryCircular") {
      const t = widget.addText("韓語");
      t.font = Font.boldSystemFont(13);
      t.centerAlignText();
      return widget;
    }

    widget.setPadding(4, 6, 4, 6);
    const t1 = widget.addText(title);
    t1.font = Font.boldSystemFont(13);
    t1.lineLimit = 1;
    t1.minimumScaleFactor = 0.7;
    widget.addSpacer(2);
    const t2 = widget.addText(sub);
    t2.font = Font.regularSystemFont(11);
    t2.textOpacity = 0.78;
    t2.lineLimit = 2;
    t2.minimumScaleFactor = 0.75;
    return widget;
  }

  const idx = nextWordIndex(result.dateKey, result.words.length);
  const word = result.words[idx];
  const korean = String(word.korean || "");
  const roman = String(word.romanization || "").trim();
  const meaning = String(word.meaning || "").trim();
  const counter = `${idx + 1}/${result.words.length}`;

  if (family === "accessoryInline") {
    const line = widget.addText(`${korean} ${shortMeaning(meaning)}`);
    line.lineLimit = 1;
    return widget;
  }

  if (family === "accessoryCircular") {
    const k = widget.addText(korean);
    k.font = Font.boldSystemFont(13);
    k.lineLimit = 1;
    k.minimumScaleFactor = 0.5;
    k.centerAlignText();
    const m = widget.addText(shortMeaning(meaning));
    m.font = Font.regularSystemFont(9);
    m.textOpacity = 0.8;
    m.lineLimit = 1;
    m.minimumScaleFactor = 0.6;
    m.centerAlignText();
    return widget;
  }

  widget.setPadding(4, 6, 4, 6);

  const topRow = widget.addStack();
  topRow.layoutHorizontally();
  topRow.centerAlignContent();

  const kText = topRow.addText(korean);
  kText.font = Font.boldSystemFont(18);
  kText.lineLimit = 1;
  kText.minimumScaleFactor = 0.65;

  topRow.addSpacer();

  const cText = topRow.addText(counter);
  cText.font = Font.mediumSystemFont(11);
  cText.textOpacity = 0.72;
  cText.lineLimit = 1;

  if (roman.length > 0) {
    const rText = widget.addText(`[${roman}]`);
    rText.font = Font.regularSystemFont(11);
    rText.textOpacity = 0.78;
    rText.lineLimit = 1;
    rText.minimumScaleFactor = 0.75;
  }

  const mText = widget.addText(meaning);
  mText.font = Font.semiboldSystemFont(12);
  mText.lineLimit = 1;
  mText.minimumScaleFactor = 0.72;

  return widget;
}

const widget = await buildWidget();
if (config.runsInWidget) {
  Script.setWidget(widget);
} else {
  await widget.presentAccessoryRectangular();
}
Script.complete();
"""#
}
