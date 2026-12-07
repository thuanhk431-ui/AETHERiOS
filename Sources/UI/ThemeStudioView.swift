import SwiftUI

struct ThemeStudioView: View {
    @ObservedObject var vm: AetherViewModel
    let onDismiss: () -> Void

    private var accent: Color { vm.appearance.accentColor }

    var body: some View {
        ZStack {
            Color(argbHex: 0xFF0A0B0D).ignoresSafeArea()

            VStack(spacing: 0) {
                // Header
                HStack(spacing: 10) {
                    Image(systemName: "paintpalette.fill")
                        .font(.system(size: 20))
                        .foregroundColor(.white)
                    Text("Theme & Trình phát Studio")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Button(action: onDismiss) {
                        Text("Áp dụng")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(Color.white))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 22) {
                        // Section 1: 1-Tap Flagship Theme Bundles
                        VStack(alignment: .leading, spacing: 10) {
                            Text("1. Bộ chủ đề nổi bật (1 chạm)")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(curatedThemeBundles) { bundle in
                                        let selected = vm.appearance.themePreset == bundle.preset &&
                                            vm.appearance.playerVisualStyle == bundle.visualStyle
                                        let bAccent = Color(argbHex: bundle.preset.primaryHex)

                                        Button {
                                            vm.updateAppearance { cfg in
                                                cfg.themePreset = bundle.preset
                                                cfg.playerVisualStyle = bundle.visualStyle
                                                cfg.customAccentHex = nil
                                            }
                                        } label: {
                                            VStack(alignment: .leading, spacing: 10) {
                                                Image(systemName: bundle.symbolName)
                                                    .font(.system(size: 17, weight: .semibold))
                                                    .foregroundColor(bAccent)
                                                    .frame(width: 36, height: 36)
                                                    .background(Circle().fill(bAccent.opacity(0.20)))

                                                VStack(alignment: .leading, spacing: 3) {
                                                    Text(bundle.name)
                                                        .font(.system(size: 14, weight: .bold))
                                                        .foregroundColor(.white)
                                                        .lineLimit(1)
                                                    Text(bundle.subtitle)
                                                        .font(.system(size: 11))
                                                        .foregroundColor(OledGlass.textSecondary)
                                                        .lineLimit(1)
                                                }
                                            }
                                            .padding(14)
                                            .frame(width: 158, alignment: .leading)
                                            .background(
                                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                    .fill(selected ? bAccent.opacity(0.16) : Color.white.opacity(0.06))
                                                    .overlay(
                                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                            .strokeBorder(selected ? bAccent : Color.white.opacity(0.14), lineWidth: selected ? 1.5 : 1)
                                                    )
                                            )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }

                        // Section 2: Now Playing Visual Stage
                        VStack(alignment: .leading, spacing: 10) {
                            Text("2. Kiểu trình phát nhạc (Now Playing)")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)

                            VStack(spacing: 8) {
                                ForEach(PlayerVisualStyle.allCases) { style in
                                    let isSelected = vm.appearance.playerVisualStyle == style
                                    Button {
                                        vm.updateAppearance { $0.playerVisualStyle = style }
                                    } label: {
                                        HStack {
                                            VStack(alignment: .leading, spacing: 3) {
                                                Text(style.label)
                                                    .font(.system(size: 14.5, weight: .semibold))
                                                    .foregroundColor(.white)
                                                Text(style.description)
                                                    .font(.system(size: 11.5))
                                                    .foregroundColor(OledGlass.textSecondary)
                                            }
                                            Spacer()
                                            if isSelected {
                                                Image(systemName: "checkmark")
                                                    .font(.system(size: 14, weight: .bold))
                                                    .foregroundColor(.white)
                                            }
                                        }
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 12)
                                        .background(
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .fill(isSelected ? Color.white.opacity(0.12) : Color.white.opacity(0.05))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                        .strokeBorder(isSelected ? Color.white.opacity(0.75) : Color.white.opacity(0.12), lineWidth: isSelected ? 1.4 : 1)
                                                )
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        // Section 3: 10 Color Palettes
                        VStack(alignment: .leading, spacing: 10) {
                            Text("3. Bảng màu chủ đề (10 màu)")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)

                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                                ForEach(AppThemePreset.allCases) { preset in
                                    let isSelected = vm.appearance.themePreset == preset
                                    let pColor = Color(argbHex: preset.primaryHex)
                                    Button {
                                        vm.updateAppearance {
                                            $0.themePreset = preset
                                            $0.customAccentHex = nil
                                        }
                                    } label: {
                                        HStack(spacing: 10) {
                                            Circle()
                                                .fill(pColor)
                                                .frame(width: 18, height: 18)
                                                .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1))
                                            Text(preset.label)
                                                .font(.system(size: 13, weight: .semibold))
                                                .foregroundColor(.white)
                                                .lineLimit(1)
                                            Spacer()
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 11)
                                        .background(
                                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                                .fill(isSelected ? pColor.opacity(0.18) : Color.white.opacity(0.05))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                                        .strokeBorder(isSelected ? pColor : Color.white.opacity(0.12), lineWidth: isSelected ? 1.4 : 1)
                                                )
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 32)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
