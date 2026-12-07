import SwiftUI

struct EqualizerSheetView: View {
    @ObservedObject var vm: AetherViewModel
    let onDismiss: () -> Void

    private let bandLabels = ["60 Hz", "230 Hz", "910 Hz", "3.6 kHz", "12 kHz"]
    private var accent: Color { vm.appearance.accentColor }

    private var preampDb: Double {
        AudioHeadroomEngine.computePreampDb(
            bandsDb: vm.settings.eqBandsDb,
            eqEnabled: vm.settings.eqEnabled,
            normalizeVolume: vm.settings.normalizeVolume
        )
    }

    private var limiterDb: Double {
        vm.settings.normalizeVolume
            ? AudioHeadroomEngine.limiterThresholdNormalizedDb
            : AudioHeadroomEngine.limiterThresholdStandardDb
    }

    var body: some View {
        ZStack {
            Color(argbHex: 0xFF0A0B0D).ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(accent)
                    Text("Bộ chỉnh âm EQ & DSP 64-bit")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Button("Xong", action: onDismiss)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(accent)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        // Live Anti-Clipping 64-bit DSP Protection Banner
                        HStack(spacing: 12) {
                            Image(systemName: "checkmark.shield.fill")
                                .font(.system(size: 20))
                                .foregroundColor(accent)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Chống rè & Giữ trần âm lượng tự động (DSP 64-bit)")
                                    .font(.system(size: 13.5, weight: .bold))
                                    .foregroundColor(.white)
                                Text(String(format: "Preamp %.1f dB • Limiter %.1f dBFS • Phạm vi an toàn -8..+6 dB", preampDb, limiterDb))
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(OledGlass.textSecondary)
                            }
                            Spacer()
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 16, fillOpacity: 0.08, borderOpacity: 0.16, tint: accent)

                        // EQ Master Toggle
                        Toggle(isOn: Binding(
                            get: { vm.settings.eqEnabled },
                            set: { v in vm.updateSettings { $0.eqEnabled = v } }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Bật Equalizer 5 băng tần")
                                    .font(.system(size: 14.5, weight: .semibold))
                                    .foregroundColor(.white)
                                Text("Bộ lọc RBJ Biquad 64-bit mượt, không vỡ tiếng")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(OledGlass.textSecondary)
                            }
                        }
                        .tint(accent)
                        .padding(14)
                        .liquidGlass(cornerRadius: 16)

                        // 8 Mastering-Safe Presets
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Preset âm thanh")
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundColor(.white)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(vm.eqPresets) { preset in
                                        let active = vm.settings.eqPresetName == preset.name
                                        Button {
                                            vm.applyEqPreset(preset)
                                        } label: {
                                            Text(preset.name)
                                                .font(.system(size: 12.5, weight: .semibold))
                                                .foregroundColor(active ? .black : .white)
                                                .padding(.horizontal, 14)
                                                .padding(.vertical, 8)
                                                .background(
                                                    Capsule()
                                                        .fill(active ? accent : Color.white.opacity(0.08))
                                                        .overlay(Capsule().strokeBorder(active ? Color.clear : Color.white.opacity(0.14), lineWidth: 1))
                                                )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }

                        // 5 Center-Zero Band Sliders
                        VStack(spacing: 14) {
                            ForEach(0..<5, id: \.self) { idx in
                                let val = vm.settings.eqBandsDb.indices.contains(idx) ? vm.settings.eqBandsDb[idx] : 0
                                VStack(spacing: 4) {
                                    HStack {
                                        Text(bandLabels[idx])
                                            .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                                            .foregroundColor(.white)
                                        Spacer()
                                        Text(val > 0 ? "+\(val) dB" : "\(val) dB")
                                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                                            .foregroundColor(val == 0 ? OledGlass.textSecondary : accent)
                                    }
                                    SleekEqBandSlider(
                                        valueDb: val,
                                        minDb: AudioHeadroomEngine.minBandDb,
                                        maxDb: AudioHeadroomEngine.maxBandDb,
                                        accent: accent
                                    ) { newVal in
                                        vm.updateSettings { s in
                                            var bands = AudioHeadroomEngine.sanitizeBandsDb(s.eqBandsDb)
                                            bands[idx] = newVal
                                            s.eqBandsDb = bands
                                            s.eqPresetName = "Tùy chỉnh"
                                            s.eqEnabled = true
                                        }
                                    }
                                }
                            }
                        }
                        .padding(16)
                        .liquidGlass(cornerRadius: 18)
                        .opacity(vm.settings.eqEnabled ? 1.0 : 0.45)

                        // Volume Normalization (Attenuation-Only RMS Auto-Leveler)
                        Toggle(isOn: Binding(
                            get: { vm.settings.normalizeVolume },
                            set: { v in vm.updateSettings { $0.normalizeVolume = v } }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Chuẩn hóa âm lượng")
                                    .font(.system(size: 14.5, weight: .semibold))
                                    .foregroundColor(.white)
                                Text("DSP 64-bit tự hạ bài quá to & chống rè tuyệt đối")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(OledGlass.textSecondary)
                            }
                        }
                        .tint(accent)
                        .padding(14)
                        .liquidGlass(cornerRadius: 16)

                        // Crossfade & Quality
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Crossfade chuyển bài")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(.white)
                                Spacer()
                                Text("\(vm.settings.crossfadeSec) giây")
                                    .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(accent)
                            }
                            Slider(
                                value: Binding(
                                    get: { Double(vm.settings.crossfadeSec) },
                                    set: { v in vm.updateSettings { $0.crossfadeSec = Int(v.rounded()) } }
                                ),
                                in: 0...12,
                                step: 1
                            )
                            .tint(accent)
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 16)

                        VStack(alignment: .leading, spacing: 10) {
                            Text("Chất lượng luồng phát")
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundColor(.white)
                            ForEach(AudioQuality.allCases) { q in
                                let active = vm.settings.audioQuality == q
                                Button {
                                    vm.updateSettings { $0.audioQuality = q }
                                } label: {
                                    HStack {
                                        Text(q.label)
                                            .font(.system(size: 13.5, weight: active ? .bold : .medium))
                                            .foregroundColor(.white)
                                        Spacer()
                                        if active {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundColor(accent)
                                        }
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(active ? accent.opacity(0.16) : Color.white.opacity(0.05))
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 16)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 32)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
