import SwiftUI
import UIKit

struct WordBankView: View {
    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService

    @State private var selectedCategory = "全部"
    @State private var searchText = ""
    @State private var showAddWordSheet = false
    @State private var showBatchImportSheet = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var showAlert = false

    private var displayedWords: [VocabWord] {
        let base = selectedCategory == "全部"
            ? store.allWords
            : store.allWords.filter { $0.category == selectedCategory }

        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return base }
        return base.filter {
            $0.korean.lowercased().contains(q) ||
            $0.meaning.lowercased().contains(q) ||
            $0.romanization.lowercased().contains(q)
        }
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(store.categories, id: \.self) { cat in
                            Button {
                                selectedCategory = cat
                            } label: {
                                Text(cat)
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(selectedCategory == cat ? Color.accentColor : Color(.secondarySystemBackground))
                                    .foregroundColor(selectedCategory == cat ? .white : .primary)
                                    .cornerRadius(16)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                }

                List {
                    ForEach(displayedWords) { word in
                        wordRow(for: word)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                if word.isCustom {
                                    Button(role: .destructive) {
                                        store.deleteCustomWord(word)
                                    } label: {
                                        Label("刪除", systemImage: "trash")
                                    }
                                }
                            }
                    }
                }
                .listStyle(.plain)
                .searchable(text: $searchText, prompt: "搜尋韓文、中文或羅馬拼音")
            }
            .navigationTitle("單字庫 (\(displayedWords.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button {
                            showAddWordSheet = true
                        } label: {
                            Label("新增單筆單字", systemImage: "plus")
                        }

                        Button {
                            showBatchImportSheet = true
                        } label: {
                            Label("批次複製貼上匯入", systemImage: "doc.on.clipboard")
                        }

                        Button {
                            let exported = store.exportCustomWordsText()
                            if exported.isEmpty {
                                alertTitle = "尚無自訂單字"
                                alertMessage = "您目前還沒有新增或匯入自訂單字。"
                            } else {
                                UIPasteboard.general.string = exported
                                alertTitle = "已複製自訂單字"
                                alertMessage = "已將 \(store.customWords.count) 筆自訂單字複製到剪貼簿。"
                            }
                            showAlert = true
                        } label: {
                            Label("複製匯出自訂單字", systemImage: "square.and.arrow.up")
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                    }
                }
            }
            .sheet(isPresented: $showAddWordSheet) {
                AddWordSheet()
                    .environmentObject(store)
            }
            .sheet(isPresented: $showBatchImportSheet) {
                BatchImportSheet()
                    .environmentObject(store)
            }
            .alert(alertTitle, isPresented: $showAlert) {
                Button("好", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
        }
        .navigationViewStyle(.stack)
    }

    private func wordRow(for word: VocabWord) -> some View {
        let prog = store.progress(for: word)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(word.korean)
                        .font(.headline)
                    if !word.romanization.isEmpty {
                        Text("[\(word.romanization)]")
                            .font(.caption.monospaced())
                            .foregroundColor(.secondary)
                    }
                    if word.isCustom {
                        Text("自訂")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.purple.opacity(0.16))
                            .foregroundColor(.purple)
                            .cornerRadius(4)
                    }
                }

                Text(word.meaning)
                    .font(.subheadline)
                    .foregroundColor(.primary)

                HStack(spacing: 8) {
                    Text(word.category)
                        .foregroundColor(.accentColor)
                    Text("·")
                    Text(prog.masteryLabel)
                    if let acc = prog.bestSpeakingAccuracy {
                        Text("· 最佳發音 \(acc)%")
                            .foregroundColor(.green)
                    }
                }
                .font(.caption2)
                .foregroundColor(.secondary)
            }

            Spacer()

            Button {
                speech.speak(word.korean, rate: store.settings.ttsRate)
            } label: {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.body)
                    .padding(8)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }
}

private struct AddWordSheet: View {
    @EnvironmentObject private var store: LearningStore
    @Environment(\.dismiss) private var dismiss

    @State private var korean = ""
    @State private var meaning = ""
    @State private var romanization = ""
    @State private var pronunciationNote = ""
    @State private var exampleKorean = ""
    @State private var exampleMeaning = ""
    @State private var category = "自訂單字"

    var body: some View {
        NavigationView {
            Form {
                Section("必填") {
                    TextField("韓文單字（例如：떡볶이）", text: $korean)
                    TextField("中文意思（例如：辣炒年糕）", text: $meaning)
                }

                Section("選填輔助") {
                    TextField("羅馬拼音（例如：tteok-bokk-i）", text: $romanization)
                    TextField("實際發音提醒（例如：實際讀音：떡뽀끼）", text: $pronunciationNote)
                    TextField("分類（例如：韓國美食）", text: $category)
                    TextField("韓文例句", text: $exampleKorean)
                    TextField("例句中文翻譯", text: $exampleMeaning)
                }
            }
            .navigationTitle("新增單字")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("儲存") {
                        store.addCustomWord(
                            korean: korean,
                            meaning: meaning,
                            romanization: romanization,
                            pronunciationNote: pronunciationNote,
                            exampleKorean: exampleKorean,
                            exampleMeaning: exampleMeaning,
                            category: category
                        )
                        dismiss()
                    }
                    .disabled(korean.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                              meaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

private struct BatchImportSheet: View {
    @EnvironmentObject private var store: LearningStore
    @Environment(\.dismiss) private var dismiss

    @State private var rawText = ""
    @State private var importedCountMessage: String?

    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 12) {
                Text("每行一個單字，用逗號「,」或 Tab 分隔：")
                    .font(.subheadline.weight(.semibold))
                Text("格式：韓文,中文,羅馬拼音(可省),分類(可省)")
                    .font(.caption.monospaced())
                    .foregroundColor(.secondary)

                Button("填入範例格式") {
                    rawText = "떡볶이,辣炒年糕,tteok-bokk-i,韓國美食\n삼겹살,五花肉,sam-gyeop-sal,韓國美食\n화이팅,加油,hwa-i-ting,日常用語"
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.bordered)

                TextEditor(text: $rawText)
                    .padding(6)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                    )

                if let msg = importedCountMessage {
                    Text(msg)
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.green)
                }

                Button {
                    let count = store.importWords(fromText: rawText)
                    if count > 0 {
                        importedCountMessage = "成功匯入 \(count) 個單字！"
                        rawText = ""
                    } else {
                        importedCountMessage = "沒有讀到有效單字，請檢查「韓文,中文」格式。"
                    }
                } label: {
                    Text("開始匯入")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .disabled(rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding()
            .navigationTitle("批次匯入單字")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
