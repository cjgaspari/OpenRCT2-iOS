/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

import SwiftUI

/// Tabular figures plus a hidden prototype string keep live values from
/// resizing the capsule.
struct TabularStatusValue: View {
    let text: String
    let prototype: String
    var numericValue: Double?
    var animateNumeric = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .leading) {
            Text(prototype)
                .hidden()
            Text(text)
        }
        .monospacedDigit()
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
        .contentTransition(transitionStyle)
        .animation(animation, value: numericValue ?? 0)
    }

    private var transitionStyle: ContentTransition {
        guard let numericValue, animateNumeric, !reduceMotion else {
            return .identity
        }
        return .numericText(value: numericValue)
    }

    private var animation: Animation? {
        guard numericValue != nil, animateNumeric, !reduceMotion else {
            return nil
        }
        return .easeOut(duration: 0.18)
    }
}

/// One icon + value of a status capsule: the compact iPhone status bar and
/// the desktop status pills.
struct ChromeStatusItem: View {
    enum SymbolStyle {
        /// Hierarchical rendering in one color.
        case hierarchical(Color)
        /// Palette rendering (the red/white calendar).
        case palette(Color, Color)
    }

    let symbol: String
    let text: String
    var prototype = ""
    var numericValue: Double?
    var animateNumeric = true
    let style: SymbolStyle

    var body: some View {
        HStack(spacing: 4) {
            icon
            TabularStatusValue(
                text: text,
                prototype: prototype,
                numericValue: numericValue,
                animateNumeric: animateNumeric)
        }
    }

    @ViewBuilder
    private var icon: some View {
        switch style {
        case let .hierarchical(color):
            Image(systemName: symbol)
                .foregroundStyle(color)
                .symbolRenderingMode(.hierarchical)
        case let .palette(primary, secondary):
            Image(systemName: symbol)
                .symbolRenderingMode(.palette)
                .foregroundStyle(primary, secondary)
        }
    }

    static func calendar(_ text: String, prototype: String = "May 31") -> ChromeStatusItem {
        ChromeStatusItem(
            symbol: "calendar",
            text: text,
            prototype: prototype,
            numericValue: nil,
            animateNumeric: false,
            style: .palette(.red, .white))
    }
}

/// Status items inside one control-glass capsule, styled like the compact
/// iPhone status bar. Reports its frame as a desktop chrome hit target.
struct ChromeStatusPill<Content: View>: View {
    var scale: CGFloat = 1
    let identifier: String
    @ViewBuilder var content: () -> Content
    @Environment(\.chromeGlass) private var glass

    var body: some View {
        let padding = glass.capsulePadding
        HStack(spacing: 6 * scale) {
            content()
        }
        .font(.system(size: 12 * scale, weight: .semibold))
        .padding(EdgeInsets(
            top: padding.top * scale,
            leading: padding.leading * scale,
            bottom: padding.bottom * scale,
            trailing: padding.trailing * scale))
        .frame(minHeight: glass.minimumHitTarget)
        .glassEffect(glass.controlGlass, in: .capsule)
        .fixedSize()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
        .desktopHitFrame()
    }
}

/// Bottom-left desktop pill: guests, park rating, cash.
struct ChromeParkStatusPill: View {
    let cash: String
    let guests: String
    let rating: String
    var scale: CGFloat = 1
    var identifier = "openrct2.mac.status"

    var body: some View {
        ChromeStatusPill(scale: scale, identifier: identifier) {
            ChromeStatusItem(
                symbol: "person.3.fill",
                text: guests,
                prototype: "9999",
                numericValue: statusInteger(from: guests).map(Double.init),
                style: .hierarchical(.purple))
            ChromeStatusItem(
                symbol: "star.fill",
                text: rating,
                prototype: "9999",
                numericValue: statusInteger(from: rating).map(Double.init),
                style: .hierarchical(.yellow))
            ChromeStatusItem(
                symbol: "banknote",
                text: cash,
                prototype: "$9,999,999.99",
                numericValue: statusDecimal(from: cash),
                style: .hierarchical(.green))
        }
    }
}

/// Bottom-right desktop pill: date, temperature, weather.
struct ChromeDateWeatherPill: View {
    let date: String
    let temperature: String
    let weather: String
    var scale: CGFloat = 1
    var identifier = "openrct2.mac.date"

    var body: some View {
        ChromeStatusPill(scale: scale, identifier: identifier) {
            ChromeStatusItem.calendar(date)
            ChromeStatusItem(
                symbol: "thermometer.medium",
                text: temperature,
                prototype: "-99°C",
                numericValue: statusInteger(from: temperature).map(Double.init),
                style: .hierarchical(.orange))
            ChromeStatusItem(
                symbol: "sun.max.fill",
                text: weather,
                numericValue: nil,
                animateNumeric: false,
                style: .hierarchical(.yellow))
        }
    }
}

private func statusInteger(from text: String) -> Int? {
    let filtered = text.filter { $0.isNumber || $0 == "-" }
    return Int(filtered)
}

private func statusDecimal(from text: String) -> Double? {
    let filtered = text.filter { $0.isNumber || $0 == "-" || $0 == "." || $0 == "," }
        .replacingOccurrences(of: ",", with: "")
    return Double(filtered)
}
