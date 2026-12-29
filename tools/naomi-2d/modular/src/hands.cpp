// Боковые проекции кистей с фронтального рисунка cargo.png.
// Координаты исходного листа и координаты рига разделены в hand().
#include "mesh.h"
#include <QPainterPath>
#include <QDir>

namespace {
using namespace naomi;
constexpr int aa = 4;

QPainterPath contour(bool right) {
    QPainterPath p;
    if (!right) {
        p.moveTo(22.7, 479);
        p.cubicTo(22.5, 487, 18.7, 503, 17.9, 512.5);
        p.cubicTo(17.6, 515.5, 15.1, 521.2, 16.9, 526.7);
        p.lineTo(23.9, 549.2);
        p.quadTo(24.6, 551, 27.5, 553.1);
        p.quadTo(37.9, 562.9, 41, 565);
        p.quadTo(45.9, 568.4, 44.9, 561.6);
        p.quadTo(48.4, 558.3, 43.8, 553.6);
        p.quadTo(45.1, 551.7, 41.1, 548.2);
        p.quadTo(35, 543.6, 31.7, 532.9);
        p.cubicTo(31.2, 526, 33.3, 523, 35.1, 519.5);
        p.cubicTo(37.4, 521.3, 35.8, 539.7, 39.5, 543.4);
        p.quadTo(43.5, 546.3, 44.8, 541.4);
        p.cubicTo(46.7, 532.8, 44.1, 528.3, 46.5, 516.4);
        p.cubicTo(49.1, 503.4, 43.1, 491.6, 42.7, 485);
        p.lineTo(43.4, 479);
    } else {
        p.moveTo(277, 483.6);
        p.cubicTo(277.8, 489.8, 271.7, 498.3, 274.4, 514.5);
        p.cubicTo(276, 522.3, 275.1, 534.2, 277.8, 541.8);
        p.quadTo(280.3, 547.3, 284, 541.5);
        p.cubicTo(286.1, 536.4, 284.2, 522.3, 286.7, 519.9);
        p.cubicTo(291.4, 527.3, 290.2, 539.8, 280.6, 548.2);
        p.quadTo(276.2, 551.9, 277.8, 553.9);
        p.quadTo(273.2, 559, 276.1, 561.5);
        p.quadTo(275.3, 568.3, 280.1, 565.3);
        p.quadTo(290.3, 557.7, 296.6, 550.8);
        p.quadTo(298, 549.4, 299, 545.1);
        p.lineTo(305.1, 526.5);
        p.cubicTo(307, 519, 299.7, 495.7, 298.2, 483.6);
    }
    p.closeSubpath();
    return p;
}

QImage stencil(bool right) {
    QImage mask = clearImage({308 * aa, 570 * aa});
    QPainter p(&mask);
    p.scale(aa, aa);
    p.setPen(QPen(Qt::black, .79, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
    p.setBrush(Qt::white);
    p.drawPath(contour(right));
    return mask;
}

QImage hand(const QImage &ref, bool right) {
    QImage result = clearImage({640, 1080});
    auto mask = stencil(right);
    const int side = right ? 1 : -1;
    const int wrist = right ? 531 : 105;
    for (int y = 455; y < 579; y++)
        for (int x = wrist - 87; x < wrist + 88; x++) {
            double r = 0, g = 0, b = 0;
            int count = 0;
            for (int j = 0; j < aa; ++j)
                for (int i = 0; i < aa; ++i) {
                    // Оси среза предплечья в body.cpp. Под срезом оставлено 7 пикселей.
                    double dx = side * (x - wrist + (i + .5) / aa - .5), dy = y - 476 + (j + .5) / aa - .5;
                    double v = .59 * dx + .807 * dy, u = .807 * dx - .59 * dy;
                    if (v < -7 || v > 96 || std::abs(u) > 35)
                        continue;
                    double w = smooth(0, 31, v);
                    double shift = std::lerp(right ? -.02 : .65, right ? 7.8 : 6., w);
                    double sx = (right ? 287.8 : 32.75) + side * (u - shift) / std::lerp(1.375, 1.12, w);
                    double sy = 485.6 + v / 1.13;
                    // Ширину стыка задаёт существующий контур предплечья.
                    // Мягко сводим его с видимым контуром кисти за 19 пикселей.
                    if (v < 19) {
                        const double blend = smooth(0, 19, v);
                        const double center = right ? 287.8 : 32.75;
                        const double axial = std::max(0., v);
                        const double middle = (right ? -.02 : .65) + .15 * axial;
                        const double radius = 14.35 + .055 * axial + .003 * axial * axial;
                        sy = std::lerp(486., sy, blend);
                        sx = std::lerp(center + side * (u - middle) * (right ? 10.85 : 10.75) / radius, sx,
                                       blend);
                    }
                    if (!mask.valid(int(sx * aa), int(sy * aa)))
                        continue;
                    auto mark = mask.pixel(int(sx * aa), int(sy * aa));
                    double edge = std::abs(u - shift);
                    if (!qAlpha(mark))
                        continue;
                    QRgb c = ref.pixel(int(sx), int(std::max(486., sy)));
                    auto border = qRgb(103, 58, 51);
                    if (!qRed(mark))
                        c = border;
                    else {
                        double light = smooth(102, 236, qRed(c));
                        c = qRgb(qRed(c), std::min(255, qGreen(c) + qRound(9 * light)),
                                 std::min(255, qBlue(c) + qRound(9 * light)));
                        if (qBlue(c) > qRed(c))
                            c = border;
                        // Свести исходный тон запястья с предплечьем, исключить браслет.
                        double k = smooth(0, 13, v);
                        double shade = smooth(7, 14, edge) * (u > 0 ? .6 : 1.);
                        QRgb skin = qRgb(254 - qRound(12 * shade), 212 - qRound(26 * shade),
                                         194 - qRound(28 * shade));
                        c = interpolate(skin, c, qRound(256 * k));
                    }
                    r += qRed(c);
                    g += qGreen(c);
                    b += qBlue(c);
                    ++count;
                }
            if (count) {
                double scale = 1. / (aa * aa);
                result.setPixel(x, y,
                                qRgba(qRound(scale * r), qRound(scale * g), qRound(scale * b),
                                      qRound(255. * scale * count)));
            }
        }
    return result;
}
} // namespace

int main(int argc, char **argv) {
    if (argc != 3)
        return 1;
    QImage art(argv[1]);
    QDir folder(argv[2]);
    if (art.size() != QSize(308, 1019) || !folder.mkpath("."))
        return 2;
    if (!hand(art, false).save(folder.filePath("hand_rest_l.png")) ||
        !hand(art, true).save(folder.filePath("hand_rest_r.png")))
        return 3;
}
