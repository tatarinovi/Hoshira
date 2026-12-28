#pragma once

#include <QImage>
#include <algorithm>
#include <cmath>
#include <vector>

// Offline only. Mix registered details in premultiplied space, including
// coverage. Source-over would keep the old outline until the very last frame.
namespace ink {
inline QRgb mix(QRgb a, QRgb b, double w) {
    const auto lerp = [w](int x, int y) { return qRound(x + (y - x) * w); };
    return qRgba(lerp(qRed(a), qRed(b)), lerp(qGreen(a), qGreen(b)),
                 lerp(qBlue(a), qBlue(b)), lerp(qAlpha(a), qAlpha(b)));
}

inline QRgb sample(const QImage &image, double x, double y) {
    x = std::clamp(x, 0., image.width() - 1.);
    y = std::clamp(y, 0., image.height() - 1.);
    const int left = int(x), right = std::min(left + 1, image.width() - 1);
    const auto row = [&](int index) {
        const auto *pixels = reinterpret_cast<const QRgb *>(image.constScanLine(index));
        return mix(pixels[left], pixels[right], x - left);
    };
    return mix(row(int(y)), row(std::min(int(y) + 1, image.height() - 1)), y - int(y));
}

// Two chamfer passes measure distance to the inked edge. Negative outside,
// positive inside. A narrow band suffices after the cloth seams are aligned.
inline std::vector<float> contour(const QImage &image) {
    const int width = image.width(), height = image.height();
    std::vector<float> field(width * height);
    for (int y = 0; y < height; ++y) {
        const auto *row = reinterpret_cast<const QRgb *>(image.constScanLine(y));
        for (int x = 0; x < width; ++x) {
            const int a = qAlpha(row[x]);
            field[y * width + x] = a == 0 ? -32.f : a == 255 ? 32.f : a / 255.f - .5f;
        }
    }
    for (int d : {1, -1}) {
        for (int y = d > 0 ? 0 : height - 1; y >= 0 && y < height; y += d) {
            for (int x = d > 0 ? 0 : width - 1; x >= 0 && x < width; x += d) {
                const int i = y * width + x;
                float &v = field[i];
                const auto relax = [&](float neighbor, float step) {
                    const float dist = v * neighbor < 0 ? .5f * step : std::abs(neighbor) + step;
                    if (dist < std::abs(v)) v = std::copysign(dist, v);
                };
                if (x - d >= 0 && x - d < width) relax(field[i - d], 1);
                if (y - d < 0 || y - d >= height) continue;
                relax(field[i - width * d], 1);
                if (x > 0) relax(field[i - width * d - 1], 1.414f);
                if (x + 1 < width) relax(field[i - width * d + 1], 1.414f);
            }
        }
    }
    return field;
}

// The outlines can differ even when the stitching coincides. Interpolate
// coverage at one moving boundary, never two semitransparent silhouettes.
template<class Weight>
inline void blendRows(QImage &first, const QImage &second, Weight weight) {
    const auto from = contour(first), to = contour(second);
    for (int y = 0; y < first.height(); ++y) {
        const double w = weight(y);
        auto *a = reinterpret_cast<QRgb *>(first.scanLine(y));
        const auto *b = reinterpret_cast<const QRgb *>(second.constScanLine(y));
        for (int x = 0; x < first.width(); ++x) {
            const int i = y * first.width() + x;
            if (a[x] == b[x]) continue;
            const auto color = mix(a[x], b[x], w);
            if (qAlpha(color) == 255) {
                a[x] = color;
                continue;
            }
            const double distance = std::lerp(from[i], to[i], w);
            const int coverage = qRound(255 * std::clamp(distance + .5, 0., 1.));
            const auto rgb = qUnpremultiply(color);
            a[x] = qPremultiply(qRgba(qRed(rgb), qGreen(rgb), qBlue(rgb), coverage));
        }
    }
}

inline void blend(QImage &first, const QImage &second, double w) {
    blendRows(first, second, [w](int) { return w; });
}
} // namespace ink
