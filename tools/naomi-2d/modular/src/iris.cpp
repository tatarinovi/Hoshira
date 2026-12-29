// Передний ракурс iris.png. Все контуры и точки выборки, кроме UV, заданы
// в пикселях этого листа. Основные секции используют общие реперы с рукавами.
#include "mesh.h"
#include <QDir>
#include <QPainterPath>
using namespace naomi;
namespace {
using Path = QPainterPath;
constexpr int aa = 4;

double curve(double t, std::initializer_list<Point> points) {
    Point a = *points.begin();
    if (t <= a.x)
        return a.y;
    for (auto b : points) {
        if (t < b.x)
            return std::lerp(a.y, b.y, (t - a.x) / (b.x - a.x));
        a = b;
    }
    return a.y;
}
Point uv(double x, double y, int boot) {
    if (!boot)
        return {222 + (x - 319) / 1.29, curve(y, {{180, 126},
                                                  {211, 151},
                                                  {229, 165},
                                                  {303, 223},
                                                  {345, 252},
                                                  {416, 308},
                                                  {568, 425},
                                                  {589, 441},
                                                  {640, 480},
                                                  {650, 488}})};
    double sy = 642 + (y - 837) * 158 / 205.;
    double scale = curve(
        sy, {{641, 1.67}, {655, 1.53}, {675, 1.39}, {700, 1.29}, {735, 1.27}, {770, 1.31}, {800, 1.35}});
    double center = 182.45 + 2.4 * smooth(683, 775, sy);
    return {center + (x - (boot < 0 ? 263.8 : 372.)) / scale, sy};
}
QRgb tone(QRgb color, double factor) {
    auto f = [&](int c) { return std::clamp(qRound(c * factor), 0, 255); };
    return qRgb(f(qRed(color)), f(qGreen(color)), f(qBlue(color)));
}

// Тень остаётся частью верхнего слоя. На открытых участках подола она
// ограничена зоной бёдер, чтобы у прозрачного силуэта не было ореола.
void contacts(QImage &image, const QString &name) {
    QImage opacity = image;
    QPainter q(&image);
    q.setCompositionMode(QPainter::CompositionMode_DestinationOver);
    if (name == "skirt") {
        for (int x = 246; x < 396; x++) {
            double safe = smooth(246, 256, x) * smooth(396, 386, x) * smooth(4, 11, std::abs(x - 318.5));
            int row = 574;
            while (row > 553 && qAlpha(opacity.pixel(x, row)) < 200)
                row--;
            for (int dy = 1; dy <= 15; dy++) {
                q.setPen(QColor(113, 34, 36, qRound(97 * safe * smooth(15, 1, dy))));
                q.drawPoint(x, row + dy);
            }
        }
    } else if (name == "bow" || name.startsWith("tail_")) {
        int offset = name == "bow" ? 5 : 3;
        const auto rect = name == "bow" ? QRect(300, 352, 107, 68) : QRect(332, 366, 77, 186);
        for (int y = rect.top(); y <= rect.bottom(); y++)
            for (int x = rect.left(); x <= rect.right(); x++) {
                if (qAlpha(opacity.pixel(x, y)) == 255)
                    continue;
                int weight = 0;
                for (int v = -2; v <= 2; v++)
                    for (int u = -2; u <= 2; u++)
                        weight += qAlpha(opacity.pixel(x + u, y - offset + v));
                q.setPen(QColor(32, 8, 40, qRound(weight / 60. * smooth(550, 528, y))));
                q.drawPoint(x, y);
            }
    }
}
struct Cut {
    QImage ref;
    QDir out;
    QRgb pixel(double x, double y) const { return ref.pixel(int(x), int(y)); }
    template <class F>
    void paint(const QString &name, const Path &path, F tex, int boot = 0, double pen = .78) {
        QRect span = path.boundingRect().adjusted(-2, -2, 2, 2).toAlignedRect();
        QImage mask = clearImage(span.size() * aa);
        {
            QPainter p(&mask);
            p.scale(aa, aa);
            p.translate(-span.x(), -span.y());
            p.setBrush(Qt::white);
            p.setPen(QPen(Qt::black, pen, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
            p.drawPath(path);
        }
        QImage image = clearImage({640, 1080});
        for (int y = boot ? 828 : 180; y < (boot ? 1050 : 650); y++) {
            double sy = uv(319, y, boot).y;
            if (sy < span.top() - 1 || sy > span.bottom() + 1)
                continue;
            for (int x = 116; x < 524; x++) {
                double sx = uv(x, y, boot).x;
                if (sx < span.left() - 1 || sx > span.right() + 1)
                    continue;
                int r = 0, g = 0, b = 0, n = 0;
                for (int j = 0; j < aa; ++j)
                    for (int i = 0; i < aa; ++i) {
                        Point p = uv(x + (i + .5) / aa, y + (j + .5) / aa, boot);
                        int mx = int((p.x - span.x()) * aa), my = int((p.y - span.y()) * aa);
                        if (!mask.valid(mx, my))
                            continue;
                        auto m = mask.pixel(mx, my);
                        if (!qAlpha(m))
                            continue;
                        auto c = qRed(m) ? tex(p.x, p.y) : qRgb(28, 14, 36);
                        r += qRed(c);
                        g += qGreen(c);
                        b += qBlue(c);
                        n++;
                    }
                if (n) {
                    auto avg = [](int v) { return (v + aa * aa / 2) / (aa * aa); };
                    image.setPixel(x, y, qRgba(avg(r), avg(g), avg(b), avg(n * 255)));
                }
            }
        }
        contacts(image, name);
        if (!image.save(out.filePath(name + ".png")))
            throw std::runtime_error("Ошибка сохранения слоя");
    }

    void boots() {
        Path p;
        p.moveTo(161.6, 643.3);
        p.quadTo(163.1, 641.6, 166.4, 641.6);
        p.lineTo(167.1, 643.6);
        p.lineTo(173.7, 644);
        p.quadTo(174.3, 640.4, 182.8, 641.2);
        p.quadTo(190, 640.6, 192.5, 644);
        p.lineTo(198.1, 643.6);
        p.lineTo(198.7, 641.4);
        p.quadTo(203, 641, 203.4, 643.9);
        p.cubicTo(202, 664.9, 198.6, 688.3, 198.9, 710.9);
        p.quadTo(200.7, 719, 199.4, 725);
        p.quadTo(201, 742, 203.9, 755);
        p.quadTo(207.9, 764, 207.3, 771.7);
        p.lineTo(209.8, 774);
        p.lineTo(210.1, 791.5);
        p.cubicTo(206.2, 802.9, 164, 802.7, 159.8, 792.4);
        p.lineTo(160.1, 774);
        p.lineTo(162, 771.5);
        p.quadTo(161.4, 764, 164.9, 756.5);
        p.quadTo(166.7, 741.7, 167.9, 728);
        p.quadTo(166.8, 720.1, 168.4, 712);
        p.cubicTo(168.3, 694, 161.5, 658, 161.6, 643.3);
        p.closeSubpath();
        for (int side : {-1, 1})
            paint(
                side < 0 ? "boot_l" : "boot_r", p,
                [&](double x, double y) {
                    if (side > 0)
                        x += 79. - 2. * smooth(690, 772, y);
                    auto c = pixel(x, y);
                    if (qRed(c) > qBlue(c) + 5)
                        return qRgb(32, 17, 38);
                    if (qGreen(c) > 94 &&
                        (y < 650 || y > 753 || x < (side > 0 ? 242 : 164) || x > (side > 0 ? 282 : 202)))
                        return qRgb(31, 18, 39);
                    return c;
                },
                side);
    }

    void torso() {
        Path kimono;
        kimono.moveTo(192.4, 159.3);
        kimono.lineTo(194.3, 159.8);
        kimono.cubicTo(201, 174.6, 212.8, 189.1, 224, 201.8);
        kimono.quadTo(239.2, 181.1, 248.4, 160.9);
        kimono.lineTo(250.1, 161.4);
        kimono.lineTo(278, 211);
        kimono.lineTo(267.4, 260);
        kimono.lineTo(173, 260);
        kimono.lineTo(166.4, 213);
        kimono.closeSubpath();
        paint("kimono", kimono, [&](double x, double y) {
            double xl = curve(y, {{160, 195}, {188, 191.5}, {223, 187.8}, {250, 186.5}});
            double xr = curve(y, {{160, 247}, {188, 253}, {223, 259}, {250, 261}});
            double dist = std::max(xl - x, x - xr);
            auto c = pixel(std::clamp(x, xl, xr), std::min(251., y));
            if (dist >= -1.25) {
                auto flat = tone(qRgb(199, 154, 210),
                                 (1. - .13 * smooth(219, 251, y)) * (1. - .21 * smooth(0, 24, dist)));
                c = interpolate(c, flat, qRound(256 * smooth(-1.25, .35, dist)));
            }
            return qRed(c) > qBlue(c) + 2 ? qRgb(84, 43, 92) : c;
        });
        Path belt;
        belt.moveTo(173, 253.5);
        belt.quadTo(225, 250.3, 270, 253.4);
        belt.lineTo(272, 306);
        belt.quadTo(222, 310.4, 171, 305);
        belt.closeSubpath();
        paint("obi", belt, [&](double x, double y) {
            double sx = x;
            if (x > 228 && y > 264) {
                // Изнанка узла и декоративный шнур за лентами.
                if (y >= 274 && y < 281)
                    sx = std::clamp(219. - (x - 228) * .61, 188., 219.);
                else
                    sx = std::clamp(215. - (x - 228) * .69, 187., 215.);
            } else if (y > 280 && x > 219)
                sx = 438 - x;
            auto c = pixel(std::clamp(sx, 187., 261.), y);
            return tone(c, 1. - .2 * smooth(233, 257, x) * smooth(266, 279, y));
        });
    }

    void skirt() {
        Path p;
        p.moveTo(172, 301.8);
        p.lineTo(269, 301.8);
        p.lineTo(305, 420.1);
        p.lineTo(267, 422.3);
        p.lineTo(240, 425.3);
        p.lineTo(237.6, 424);
        p.lineTo(236.3, 425.6);
        p.quadTo(223.4, 427.8, 211, 425.3);
        p.lineTo(209.5, 424.3);
        p.lineTo(208, 425.6);
        p.lineTo(183, 423.6);
        p.lineTo(181.8, 422.3);
        p.lineTo(145, 420.1);
        p.closeSubpath();
        paint("skirt", p, [&](double x, double y) {
            double sx = x;
            double k = std::clamp((y - 305.) / 119, 0., 1.);
            if (x < 186.5 - 3.3 * k || x > 240) {
                double fold = x < 200 ? 176. - 20 * k : 248. + 13 * k;
                double distance = std::abs(std::remainder(x - fold, 18. + 9 * k));
                sx = 222. + .19 * (x - fold);
                double crease = 1. - .61 * smooth(2.7, .15, distance);
                return tone(pixel(sx, std::clamp(y, 308., 421.25)),
                            crease * (1. - .18 * smooth(29, 58, std::abs(x - 222))));
            }
            auto c = pixel(sx, std::clamp(y, 308., 421.25));
            if (qRed(c) > 100 || qRed(c) > qBlue(c))
                return qRgb(56, 37, 68);
            return tone(c, (1. - .19 * smooth(239, 276, x)) * (1. - .22 * smooth(187, 159, x)));
        });
        Path lining;
        lining.moveTo(150, 372);
        lining.lineTo(295, 372);
        lining.lineTo(305, 425);
        lining.quadTo(221, 456, 137, 425);
        lining.closeSubpath();
        paint("haori_back", lining,
              [&](double, double y) { return pixel(221.5, std::clamp(y, 426., 439.)); });
    }
    void sleeves() {
        // Подкладка за рукой, кант и вышивка перед ней. Продолжаем
        // внутреннюю тень по всей ширине раскрытой манжеты.
        for (bool right : {false, true}) {
            Path lining, p;
            if (!right) {
                lining.moveTo(77.5, 351.8);
                lining.cubicTo(82, 366, 135.5, 412, 151.3, 384.8);
                lining.quadTo(145, 340, 84, 343);
                p.moveTo(165, 164.5);
                p.cubicTo(145.2, 167.2, 144.8, 180.2, 136.2, 204);
                p.cubicTo(120, 248.4, 91, 315, 77.4, 350.7);
                p.lineTo(77.6, 353.5);
                p.cubicTo(83.2, 345.8, 140.5, 369.5, 151.4, 385);
                p.cubicTo(157.8, 335.8, 161.1, 271, 159.6, 239);
                p.quadTo(154, 182, 165, 164.5);
            } else {
                lining.moveTo(367.4, 349);
                lining.cubicTo(360, 366.5, 313, 409.2, 299.8, 382.5);
                lining.quadTo(305, 339, 361, 341);
                p.moveTo(280.3, 165.1);
                p.cubicTo(300.5, 168.5, 298, 179.6, 309.5, 208);
                p.cubicTo(323, 246, 354, 312.5, 367.3, 347);
                p.lineTo(367.5, 350);
                p.cubicTo(358.4, 342.3, 311.1, 366.3, 299.7, 382.4);
                p.cubicTo(289.3, 330.6, 285.1, 271, 286, 239);
                p.quadTo(291, 180, 280.3, 165.1);
            }
            lining.closeSubpath();
            p.closeSubpath();
            paint(right ? "sleeve_back_r" : "sleeve_back_l", lining, [&](double x, double y) {
                double u = right ? 367.5 - x : x - 77.5;
                double depth = smooth(0, 25, y - 349 - .39 * u);
                return interpolate(qRgb(79, 49, 99), qRgb(132, 86, 152), qRound(depth * 256));
            });
            paint(right ? "sleeve_r" : "sleeve_l", p, [&](double x, double y) {
                // Наружный шов рисунка уже припуска рига вплоть до канта.
                // На правой стороне расхождение держится дольше, иначе
                // при сгибе между контурами проступает светлый фон листа.
                double inset = right ? curve(y, {{191, 5.4}, {245, 5.5}, {283, 3.6}, {347, 0}})
                                     : curve(y, {{191, 5.4}, {230, 4.2}, {307, 1.6}, {350, 0}});
                double sx = x + (right ? -1 : 1) * inset * smooth(161, 178, y) * smooth(63, 80, std::abs(x - 222));
                auto c = pixel(sx, y);
                if (y < 222 && qRed(c) > 90)
                    return pixel(right ? 281 : 164, std::max(y, 168.));
                // Убираем матовый фон листа и кожу за кромкой.
                if (qRed(c) > qBlue(c) || (qGreen(c) > 82 && qBlue(c) - qGreen(c) < 28 && std::abs(x - 222) > 112))
                    return qRgb(41, 23, 53);
                return c;
            });
        }
    }
    void panels() {
        for (bool right : {false, true}) {
            Path p;
            if (!right) {
                p.moveTo(208.1, 149.1);
                p.quadTo(197, 149, 190, 155);
                p.cubicTo(177, 163, 162, 161.9, 153, 172.3);
                p.quadTo(148, 203, 151.4, 247.8);
                p.cubicTo(152, 300, 118, 360, 113, 421.1);
                p.quadTo(141, 439.7, 175.8, 441.2);
                p.cubicTo(179.5, 375.2, 183.5, 309.4, 185.7, 250.4);
                p.quadTo(187.4, 192, 195.2, 160.2);
                p.quadTo(207.1, 155.4, 208.1, 149.1);
            } else {
                p.moveTo(237, 148);
                p.quadTo(242, 148, 251, 154.7);
                p.cubicTo(267, 164.1, 278.4, 161, 291.5, 172.4);
                p.quadTo(297, 200, 294, 249);
                p.cubicTo(298.7, 301, 327.7, 365, 331, 423.1);
                p.quadTo(308.5, 438.8, 277.3, 441.1);
                p.cubicTo(271.3, 375, 266.8, 304.3, 262.4, 247);
                p.quadTo(259.5, 195, 248.1, 158.9);
                p.quadTo(243, 153.5, 237, 148);
            }
            p.closeSubpath();
            paint(right ? "haori_r" : "haori_l", p, [&](double x, double y) {
                // Под рукавом и кистью продолжаем ткань соседней полы.
                double edge = right ? curve(y, {{167, 282},
                                                {186, 284},
                                                {246, 282},
                                                {313, 286},
                                                {390, 295},
                                                {402, 312},
                                                {428, 316}})
                                    : curve(y, {{167, 164},
                                                {186, 158},
                                                {246, 162},
                                                {313, 160},
                                                {390, 154},
                                                {402, 134},
                                                {428, 130}});
                double under = (x - edge) * (right ? 1 : -1);
                const double hem =
                    right ? 441. - .006 * (x - 277) * (x - 277) : 441. - .005 * (x - 176) * (x - 176);
                if (under > 0 && y > hem - 5) {
                    return pixel(right ? 299 : 148, 438. - (hem - y));
                }
                double sx = x;
                if (under > 0 && y >= 169)
                    sx = edge + (right ? -1 : 1) * std::min(under * .28, 9.);
                if (right && y >= 265 && y < 421 && sx < 285) {
                    const double l = curve(y, {{265, 185.3}, {307, 183.4}, {363, 180.4}, {420, 177.4}});
                    const double r = curve(y, {{265, 263.5}, {307, 266.6}, {363, 270.5}, {420, 275.5}});
                    sx = l - (sx - r);
                }
                auto c = pixel(sx, y);
                if (qRed(c) > qBlue(c) + 3 || (qGreen(c) > 123 && y < 163))
                    return qRgb(49, 30, 58);
                return tone(c, 1. - .19 * smooth(2, 16, under));
            });
        }
    }

    void ribbons() {
        auto silk = [&](double x, double y) {
            auto c = pixel(x, y);
            return qRed(c) > qBlue(c) + 5 ? qRgb(53, 30, 65) : c;
        };
        Path back;
        back.moveTo(244.7, 278);
        back.lineTo(253, 278);
        back.cubicTo(261, 323, 273.4, 403.4, 274.5, 459.2);
        back.lineTo(251.8, 479.8);
        back.quadTo(255.5, 417.3, 256.9, 372.2);
        back.lineTo(241, 361.2);
        back.quadTo(241, 315, 244.7, 278);
        back.closeSubpath();
        paint("tail_back", back, [&](double x, double y) {
            if (y < 285)
                return pixel(248, 288);
            if (y < 370) {
                double edge = 249. + .127 * (y - 282);
                if (x >= edge)
                    x = edge - 1 - std::fmod(x - edge, 6.);
            } else if (y < 438 && x > 260.5) {
                double t = smooth(421, 438, y);
                double sy = std::lerp(442. - .11 * (y - 370), y, t);
                return tone(pixel(x, sy), .84 + .16 * smooth(385, 432, y));
            }
            return silk(x, y);
        });
        Path front;
        front.moveTo(248.9, 277);
        front.lineTo(253.9, 278);
        front.cubicTo(267.7, 314.5, 280.2, 366, 283.8, 401.3);
        front.lineTo(264.6, 420.3);
        front.cubicTo(261.2, 357.5, 255.6, 321.4, 248.9, 277);
        front.closeSubpath();
        paint("tail_front", front, [&](double x, double y) {
            if (y < 297 && x > 253 + .45 * (y - 281))
                x = 252 + .25 * (y - 281);
            return silk(x, y);
        });
        Path bow;
        bow.moveTo(230.6, 276.2);
        bow.quadTo(228.8, 267.7, 237.6, 267.2);
        bow.quadTo(240.7, 267.4, 243.5, 270.4);
        bow.lineTo(250.5, 270.4);
        bow.quadTo(263.4, 259, 263.9, 273.2);
        bow.cubicTo(270.7, 275, 281.2, 281.9, 276.5, 288.3);
        bow.lineTo(271.1, 297.2);
        bow.quadTo(267.9, 301.1, 253.1, 282.1);
        bow.lineTo(245.8, 283.3);
        bow.quadTo(236.7, 303.6, 232, 300.7);
        bow.lineTo(221.5, 290.9);
        bow.quadTo(219.9, 285.1, 230.6, 276.2);
        bow.closeSubpath();
        paint("bow", bow, silk);
    }
};
} // namespace
int main(int argc, char **argv) {
    if (argc != 3)
        return 1;
    Cut art{QImage(argv[1]), QDir(argv[2])};
    if (art.ref.size() != QSize(1774, 887) || !art.out.mkpath("."))
        return 2;
    art.boots();
    art.torso();
    art.skirt();
    art.panels();
    art.sleeves();
    art.ribbons();
}
