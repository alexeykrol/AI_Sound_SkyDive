import Foundation
import MLX
import MLXNN

/// Serializes access to the decoder's mutable streaming state.
actor NativeQwen {
    enum Failure: Error {
        case invalidModel, unsupportedSpeaker, unsupportedLanguage, emptyAudio, invalidAudio
    }

    static let sampleRate = 24_000
    let config: Qwen3TTSModelConfig
    let talker: Qwen3TTSTalkerForConditionalGeneration
    let speechTokenizer: Qwen3TTSSpeechTokenizer
    let tokenizer: QwenTokenizer

    init(directory: URL) async throws {
        let config = try Self.read(Qwen3TTSModelConfig.self, directory)
        guard let talkerConfig = config.talkerConfig, config.ttsModelType == "custom_voice",
              config.sampleRate == Self.sampleRate else { throw Failure.invalidModel }
        self.config = config
        tokenizer = try QwenTokenizer(directory: directory)
        let decoderDir = directory.appendingPathComponent("speech_tokenizer")
        let codecConfig = try Self.read(Qwen3TTSTokenizerConfig.self, decoderDir)
        guard codecConfig.decodeUpsampleRate == 1920 else { throw Failure.invalidModel }
        let decoder = Qwen3TTSSpeechTokenizer(config: codecConfig)
        let talker = Qwen3TTSTalkerForConditionalGeneration(config: talkerConfig)
        try Self.loadTalker(talker, config: config, modelDir: directory)
        let weights = Qwen3TTSSpeechTokenizer.sanitize(weights: try Self.weights(decoderDir))
        try decoder.update(parameters: ModuleParameters.unflattened(weights), verify: .all)
        eval(decoder.parameters())
        self.talker = talker
        self.speechTokenizer = decoder
    }

    private static func read<T: Decodable>(_ type: T.Type, _ dir: URL) throws -> T {
        let data = try Data(contentsOf: dir.appendingPathComponent("config.json"))
        return try JSONDecoder().decode(type, from: data)
    }

    static func weights(_ dir: URL) throws -> [String: MLXArray] {
        // Only these two model.safetensors paths are covered by model-manifest.json.
        try MLX.loadArrays(url: dir.appendingPathComponent("model.safetensors"))
    }

    func generate(text: String, language: String, speaker: String,
                  onChunk: @escaping @Sendable ([Float]) -> Void) async throws {
        guard config.talkerConfig?.spkId?[speaker.lowercased()] != nil else {
            throw Failure.unsupportedSpeaker
        }
        guard config.talkerConfig?.codecLanguageId?[language.lowercased()] != nil else {
            throw Failure.unsupportedLanguage
        }
        try stream(text: text, language: language, speaker: speaker, temperature: 0.4,
                   topK: 50, topP: 1, repetitionPenalty: 1.05, minP: 0,
                   maxTokens: min(1500, 60 + text.unicodeScalars.count * 3),
                   streamingInterval: 0.32, onChunk: onChunk)
    }
}
