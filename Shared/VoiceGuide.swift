import AVFoundation
import MotoNavCore

/// Đọc chỉ dẫn bằng giọng nói của hệ thống, hạ nhỏ nhạc đang phát trong lúc đọc.
final class VoiceGuide {
    private let synthesizer = AVSpeechSynthesizer()
    private let delegate = SpeechSessionDelegate()

    init() {
        synthesizer.delegate = delegate
    }

    func speak(_ text: String, language: VoiceLanguage) {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .word) }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: language == .english ? "en-US" : "vi-VN")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 1.05
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
    }
}

/// Đọc xong thì trả lại âm lượng cho app nhạc.
private nonisolated final class SpeechSessionDelegate: NSObject, AVSpeechSynthesizerDelegate {
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }
}
