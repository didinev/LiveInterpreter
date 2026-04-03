//
//  ContentView.swift
//  LiveInterpreter
//
//  Created by Dimitar on 1.04.26.
//

import SwiftUI
import Translation

struct ContentView: View {
    @State private var coordinator = InterpreterCoordinator(chunkEmitter: ChunkEmitter(),
                                                            playbackQueue: PlaybackQueue(),
                                                            recognitionHandler: SpeechRecognitionHandler(locale: InterpreterLanguage.english.locale),
                                                            translationService: TranslationService())
    
    var body: some View {
        VStack(spacing: 16) {
            languageDirectionPicker
            
            transcriptSection(title: "\(coordinator.sourceLanguage.displayName) (Source)",
                              text: coordinator.sourceTranscript,
                              color: .blue)
            
            transcriptSection(title: "\(coordinator.targetLanguage.displayName) (Translation)",
                              text: coordinator.translatedTranscript,
                              color: .green)
            
            Text(coordinator.statusMessage)
                .font(.caption)
                .foregroundStyle(.secondary)
            
            controlBar
        }
        .padding()
        .translationTask(source: coordinator.sourceLanguage.localeLanguage,
                         target: coordinator.targetLanguage.localeLanguage) { session in
            await coordinator.maintainTranslationSession(session)
        }
    }
}

extension ContentView {
    
    private var languageDirectionPicker: some View {
        HStack {
            Text(coordinator.sourceLanguage.displayName)
                .fontWeight(.semibold)
            
            Button {
                coordinator.swapLanguages()
            } label: {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.title2)
            }
            .disabled(coordinator.isRunning)
            
            Text(coordinator.targetLanguage.displayName)
                .fontWeight(.semibold)
        }
        .padding(.vertical, 8)
    }
    
    private func transcriptSection(title: String,
                                   text: String,
                                   color: Color) -> some View {
        VStack(alignment: .leading,
               spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            
            ScrollViewReader { proxy in
                ScrollView {
                    Text(text.isEmpty ? " " : text)
                        .frame(maxWidth: .infinity,
                               alignment: .leading)
                        .id("bottom")
                }
                .onChange(of: text) {
                    withAnimation {
                        proxy.scrollTo("bottom",
                                       anchor: .bottom)
                    }
                }
            }
            .frame(maxHeight: .infinity)
            .padding(8)
            .background(color.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8)
                .stroke(color.opacity(0.2)))
        }
    }
    
    private var controlBar: some View {
        HStack(spacing: 20) {
            Button {
                coordinator.isMuted.toggle()
            } label: {
                Image(systemName: coordinator.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.title2)
                    .foregroundStyle(coordinator.isMuted ? .red : .primary)
            }
            
            Spacer()
            
            Button {
                if coordinator.isRunning {
                    coordinator.stop()
                } else {
                    Task {
                        await coordinator.start()
                    }
                }
            } label: {
                Image(systemName: coordinator.isRunning ? "stop.circle.fill" : "mic.circle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(coordinator.isRunning ? .red : .blue)
            }
            
            Spacer()
            
            Color.clear
                .frame(width: 28,
                       height: 28)
        }
        .padding(.horizontal)
    }
}

#Preview {
    ContentView()
}
