#include "mesh.h"
#include <QDir>
#include <QPainterPath>
#include <map>
#include <iostream>

using namespace naomi;

namespace {
using Plates = std::map<QString, QImage>;

void store(const QString &dir, const Plates &layers) {
    QDir().mkpath(dir);
    for (auto &[key, im] : layers)
        if (!im.save(dir + "/" + key + ".png"))
            throw std::runtime_error("Ошибка сохранения слоя");
}

Plates sections(const QImage &front) {
    Plates result;
    for (QString name : {"neck", "chest", "hips", "upper_l", "lower_l", "hand_l", "upper_r", "lower_r",
                         "hand_r", "thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r"})
        result.emplace(name, clearImage(front.size()));

    for (int y = 173; y < front.height(); ++y)
        for (int x = 0; x < front.width(); ++x) {
            bool left = x < 319;
            QRgb c = front.pixel(x, y);
            // Extend the neck under the jaw. Discard the side locks over its edges.
            if (y < 219) {
                const int low[]{298, 298, 298, 297, 297, 296, 295, 295, 292, 290};
                const int high[]{341, 341, 342, 342, 342, 344, 346, 347, 348, 349};
                int lo = y < 209 ? 299 : low[y - 209], hi = y < 209 ? 340 : high[y - 209];
                if (x < lo || x > hi)
                    continue;
                if (y < 201) {
                    auto sample = front.pixel(std::clamp(x, 301, 338), 201);
                    double shade = .92 + .08 * smooth(179, 201, y);
                    if (x == lo || x == hi)
                        sample = qRgb(102, 55, 57);
                    c = qRgb(int(qRed(sample) * shade), int(qGreen(sample) * shade),
                             int(qBlue(sample) * shade));
                }
            }
            if (!qAlpha(c))
                continue;
            auto put = [&](const char *name) { result.at(QLatin1String(name)).setPixel(x, y, c); };
            if (y < 229) {
                put("neck");
                continue;
            }
            double u = left ? x : 638. - x;
            double edge =
                256. - 13 * smooth(244, 303, y) - 22 * smooth(300, 358, y) - 46 * smooth(358, 486, y);
            if (y >= 302 && y <= 320)
                edge = left ? 242. : 242.5;
            if (y < 570 && u < edge + (y < 301 ? 6 : 0)) {
                double a = (left ? 184. - x : x - 453.) * .55 + (y - 360.) * .835;
                double w = (left ? 105. - x : x - 531.) * .59 + (y - 476.) * .807;
                // The distal forearm crosses in front of the coat. Keep
                // the elbow behind it, with a shared strip for filtering.
                if (a < 93.5)
                    put(left ? "upper_l" : "upper_r");
                if (a >= 91)
                    put(w < 0 ? (left ? "lower_l" : "lower_r") : (left ? "hand_l" : "hand_r"));
                if (u < edge)
                    continue;
            }
            if (y < 399)
                put("chest");
            else if (y < 509)
                put("hips");
            else if (y < 716)
                put(left ? "thigh_l" : "thigh_r");
            else if (y < 934)
                put(left ? "calf_l" : "calf_r");
            else
                put(left ? "foot_l" : "foot_r");
        }
    // Small profile highlight and a taper under the tip. This independent
    // detail is driven by the portrait projection, leaving the base intact.
    QImage nose = clearImage(front.size());
    for (int y = 153; y < 172; y++)
        for (int x = 311; x < 330; x++) {
            auto bell = [](double u, double v) { return std::exp(-.5 * (u * u + v * v)); };
            double sx = x - 319.7, sy = y - 164.6;
            double tone = .19 * bell((sx - .9) / 2.55, (sy + .2) / 1.45) +
                          .34 * bell((sx - 1.0) / 1.40, (sy + .08 - sx * .23) / .51) +
                          .12 * bell((sx - 1.5) / .85, (sy + 2.45) / 2.3);
            double light = .66 * bell((sx + .6) / .94, (sy + 3.6) / 1.5);
            const double a = light + tone;
            if (a > .002) {
                auto channel = [&](double c, double b) { return qRound((c * light + b * tone) / a); };
                nose.setPixel(x, y,
                              qPremultiply(qRgba(channel(255, 159), channel(248, 63), channel(230, 61),
                                                 qRound(255 * a))));
            }
        }
    result.emplace("nose", nose);
    return result;
}

// The boot and bracelet UVs are fitted to the ankle and the right wrist
// of the neutral front, not the pose of the outfit drawing.
Plates accessories(const QImage &ref) {
    Plates out;
    for (QString key : {"shoe_l", "shoe_r", "bracelet"}) {
        QImage art = clearImage({640, 1080}), mask = clearImage({640, 1080});
        if (key == "bracelet") {
            QPainterPath band;
            band.moveTo(271, 474);
            band.cubicTo(276, 472, 288, 467.8, 295, 466);
            band.cubicTo(298, 466, 300, 475, 298, 478);
            band.cubicTo(293, 474, 281, 480, 274, 482);
            band.cubicTo(272, 482, 270, 478, 271, 474);
            QPainter p(&art);
            p.setRenderHints(QPainter::Antialiasing | QPainter::SmoothPixmapTransform);
            p.translate(529, 473);
            p.rotate(-18);
            p.scale(1.42, 1.26);
            p.translate(-285, -474);
            p.setClipPath(band);
            p.drawImage(0, 0, ref);
            p.end();
        } else {
            const bool l = key.endsWith("_l");
            QImage tex = clearImage(ref.size());
            const int s = l ? 106 : 214;
            for (int y = 870; y <= 1010; y++) {
                int left = s + 47, right = s - 47;
                for (int x = s - 47; x < s + 47; x++) {
                    auto px = ref.pixel(x, y);
                    if (qGreen(px) < 100 && qRed(px) < 136) {
                        left = std::min(x, left);
                        right = std::max(x, right);
                    }
                }
                for (int x = s - 47; x < s + 47; x++) {
                    auto c = ref.pixel(x, y);
                    int r = qRed(c), g = qGreen(c), b = qBlue(c);
                    double top = (l ? 876.4 : 878.4) - .018 * (x - s) * (x - s);
                    if (y < top - 1 || (y < 890 && std::abs(x - s) > 19))
                        continue;
                    // The background around the shoes has a very narrow band of
                    // purple. Its distance to the dark outline gives subpixel alpha.
                    double a = std::clamp((139. - g) / 85., 0., 1.);
                    if (x > left && x < right)
                        a = 1;
                    if (y < top + 2 && x >= left && x <= right) {
                        const double fade = std::clamp(y - top + .75, 0., 1.);
                        double blend = smooth(top + .3, top + 2.1, y);
                        auto fill = ref.pixel(x, y + 4);
                        tex.setPixel(x, y,
                                     qPremultiply(qRgba(qRound(33 * (1 - blend) + qRed(fill) * blend),
                                                        qRound(21 * (1 - blend) + qGreen(fill) * blend),
                                                        qRound(41 * (1 - blend) + qBlue(fill) * blend),
                                                        qRound(fade * 255))));
                        continue;
                    }
                    if (a < .09)
                        continue;
                    auto unmix = [a](int v, int bg) {
                        return std::clamp(qRound((v - bg) / a + bg), 0, 255);
                    };
                    tex.setPixel(
                        x, y,
                        qPremultiply(qRgba(unmix(r, 148), unmix(g, 136), unmix(b, 160), qRound(a * 255))));
                }
            }
            const double center = l ? 263.5 : 372.;
            for (int y = 892; y < 1051; ++y)
                for (int x = int(center) - 50; x < center + 50; ++x) {
                    double scale = 1.055 + .16 * smooth(957, 902, y);
                    double sx = s + (x - center) / scale;
                    double sy = 1005 + (y - 1042) / 1.065;
                    art.setPixel(x, y, sample(tex, sx, sy));
                }
        }
        for (int y = 0; y < art.height(); y++)
            for (int x = 0; x < art.width(); x++) {
                QRgb c = qUnpremultiply(art.pixel(x, y));
                if (!qAlpha(c))
                    continue;
                double color = smooth(15, 51, qBlue(c) - qGreen(c)) * smooth(43, 98, qRed(c));
                // Laces and piping, leaving the sole and dark socks untouched.
                if (key != "bracelet")
                    color *= smooth(932, 950, y) * smooth(1033, 1011, y);
                int a = qRound(255 * color);
                mask.setPixel(x, y, qRgba(a, a, a, a));
            }
        out.emplace(key, art);
        out.emplace(key + "-mask", mask);
    }
    return out;
}
} // namespace

int main(int argc, char **argv) {
    if (argc != 4)
        return 1;
    QImage base(argv[1]), cargo(argv[2]);
    if (base.size() != QSize(640, 1080) || cargo.size() != QSize(308, 1019))
        return 2;
    store(QString(argv[3]) + "/body", sections(base.convertToFormat(format)));
    store(QString(argv[3]) + "/suit", accessories(cargo.convertToFormat(format)));
}
