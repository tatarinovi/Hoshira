#pragma once
#include <QImage>
#include <algorithm>
#include <array>
#include <cmath>

namespace eyelids {
// Координаты в исходном виде 0°. У каждого глаза своя линия ресниц.
// Верх движется к складке, низ чуть приподнимается. Радужка не сжимается.
struct Section {
    double x, upper, lower;
};
struct Eye {
    bool left;
    std::array<Section, 9> marks;
    Section at(double x) const {
        auto a = marks.front();
        for (auto b : marks) {
            if (x <= a.x)
                return a;
            if (x <= b.x) {
                double s = (x - a.x) / (b.x - a.x);
                return {x, std::lerp(a.upper, b.upper, s), std::lerp(a.lower, b.lower, s)};
            }
            a = b;
        }
        return a;
    }
    bool includes(int x, int y) const {
        if (x < marks.front().x || x > marks.back().x)
            return false;
        const auto spot = at(x);
        const double margin = left ? 2.5 : 2.35;
        return y >= spot.upper - margin && y <= spot.lower + 1.2;
    }
};
inline constexpr Eye eyes[] = {{true,
                                {{{280, 139.5, 141.2},
                                  {283, 138.4, 144},
                                  {286, 136.6, 147.6},
                                  {290, 135.3, 149.3},
                                  {295, 135.1, 151.6},
                                  {300, 135.5, 151.6},
                                  {304, 137.2, 149.3},
                                  {307, 140.6, 145.8},
                                  {309, 142.3, 142.6}}}},
                               {false,
                                {{{332, 142.6, 142.8},
                                  {335, 139.1, 146.8},
                                  {338, 136.6, 149.8},
                                  {341, 135.3, 151.5},
                                  {346, 135.0, 151.4},
                                  {350, 135.3, 149.9},
                                  {354, 136.4, 146.8},
                                  {357, 138.0, 143.6},
                                  {359, 139.1, 141.0}}}}};
inline double step(double lo, double hi, double v) {
    double t = std::clamp((v - lo) / (hi - lo), 0., 1.);
    return t * t * (3. - 2. * t);
}
inline QRgb paint(QRgb bg, QRgb ink, double alpha) {
    auto over = [=](int a, int b) { return int(std::lround(std::lerp(double(a), double(b), alpha))); };
    return qRgba(over(qRed(bg), qRed(ink)), over(qGreen(bg), qGreen(ink)), over(qBlue(bg), qBlue(ink)),
                 over(qAlpha(bg), qAlpha(ink)));
}
} // namespace eyelids

inline QImage blinkEyes(const QImage &open, double close) {
    if (!(close > 0))
        return open;
    close = std::min(1., close);
    QImage result = open;
    using namespace eyelids;
    for (const auto &eye : eyes) {
        const double start = eye.marks.front().x, end = eye.marks.back().x;
        for (int x = int(start) - 1; x <= int(end) + 1; ++x) {
            auto [u, top, bottom] = eye.at(x);
            double s = (u - start) / (end - start);
            if (!eye.left)
                s = 1. - s;
            const double fold = std::lerp(141.3, 143.1, s) + 4 * s * (1. - s) * 3.55;
            const double line = std::lerp(top, fold, close);
            const double lower = std::lerp(bottom, fold, close * close);
            const double half = (1.65 - 1.13 * s - .22 * close) * step(1.03, .88, s);
            const double active = step(0., .19, close);
            const double taper = step(start - 1., start + 1., x) * step(end + 1., end - 1., x);
            for (int y = 130; y <= 154; ++y) {
                const auto source = open.pixel(x, y);
                const double visible =
                    step(-.5, .5, y - line) * step(-.7, .7, lower - y) * step(.98, .78, close);
                QRgb pixel = paint(0, source, visible);
                const double shade = step(-5., -.1, y - line) * step(1., -.5, y - line);
                pixel = paint(pixel, qRgb(155, 64, 65), .23 * shade * taper);
                const double ink = step(half + .68, half - .68, std::abs(y - line));
                pixel = paint(pixel, qRgb(48, 17, 30), ink * taper);
                // Свободный внешний кончик ресниц и тонкая складка века.
                const double tip = line - .90 + 6.8 * s;
                const double lash = step(1.15, .1, std::abs(y - tip)) * step(.28, .08, s);
                pixel = paint(pixel, qRgb(54, 20, 30), lash * taper);
                const double crease = step(1., .1, std::abs(y - line + 3.4));
                pixel = paint(pixel, qRgb(172, 72, 69), .17 * crease * taper * close);
                result.setPixel(x, y, paint(source, pixel, active));
            }
        }
    }
    return result;
}
