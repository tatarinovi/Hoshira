// Ортографические карты тела. L/R обозначают исходную сторону экрана на 0°,
// поэтому на спине L уже справа. Дальняя рука остаётся полной даже в профиль.
#include "rig.h"
#include <QPainterPath>

using namespace naomi;

namespace {
constexpr QSize size{420, 1044};
struct View {
    QImage body, armL, armR;
};

QRgb mixColor(QRgb a, QRgb b, double fraction) {
    return interpolate(a, b, qRound(std::clamp(fraction, 0., 1.) * 256));
}

View front(const QString &root) {
    Rig rig(root, "");
    auto plate = [&](Skin skin) {
        auto r = rig;
        std::erase_if(r.layers, [&](const auto &layer) { return layer.binding != skin; });
        return r.draw(.63, {}).copy(QRect(190, 26, size.width(), size.height()));
    };
    View v{plate(Skin::Body), plate(Skin::ArmL), plate(Skin::ArmR)};
    for (int y = 0; y < 177; ++y)
        std::fill_n(reinterpret_cast<QRgb *>(v.body.scanLine(y)), size.width(), 0);
    return v;
}

// При развороте рука уходит из-за спины на ближний план.
// В перекрытии с плечевым суставом цвет совпадает при обоих порядках.
void socket(View &v) {
    for (auto arm : {&v.armL, &v.armR})
        for (int y = 210; y < 327; ++y)
            for (int x = 90; x < 331; ++x) {
                auto c = arm->pixel(x, y), b = v.body.pixel(x, y);
                if (!qAlpha(c) || !qAlpha(b))
                    continue;
                double weight = qAlpha(b) / 255.;
                if (qBlue(b) > qGreen(b) || qBlue(c) > qGreen(c))
                    arm->setPixel(x, y, mixColor(c, 0, smooth(.65, 1., weight)));
                else if (qAlpha(b) > 248) {
                    QRgb color = qUnpremultiply(b);
                    arm->setPixel(x, y,
                                  qPremultiply(qRgba(qRed(color), qGreen(color), qBlue(color), qAlpha(c))));
                }
            }
}

// Границы видимости по поперечным срезам. Между опорами — сплайн Эрмита.
double curve(double y, std::initializer_list<Point> line) {
    auto first = line.begin(), last = line.end() - 1;
    if (y <= first->y)
        return first->x;
    if (y >= last->y)
        return last->x;
    auto a = first;
    while ((a + 1)->y < y)
        ++a;
    auto b = a + 1;
    auto tangent = [&](const Point *p) {
        auto before = p == first ? p : p - 1, after = p == last ? p : p + 1;
        return (after->x - before->x) / (after->y - before->y);
    };
    double h = b->y - a->y, t = (y - a->y) / h;
    return std::lerp(a->x, b->x, t * t * (3 - 2 * t)) +
           h * t * (1 - t) * ((1 - t) * tangent(a) - t * tangent(b));
}

// Удаляем вклад голубого фона из покрытия контуров. Справа на листе
// художник использовал второй, более светлый, оттенок фона.
QImage extract(const QImage &raw, int angle) {
    QImage im = clearImage(size);
    auto empty = [](QRgb c) {
        return qRed(c) > 207 && qGreen(c) > 213 && qBlue(c) > 226 && qBlue(c) >= qRed(c) + 3 &&
               qGreen(c) >= qRed(c) - 2;
    };
    for (int y = 210; y < 1040; ++y)
        for (int x = 89; x < 326; ++x) {
            QRgb c = raw.pixel(x, y);
            if (empty(c))
                continue;
            bool edge = false;
            for (int j = -1; j <= 1; ++j)
                for (int i = -1; i <= 1; ++i)
                    edge |= empty(raw.pixel(x + i, y + j));
            if (edge) {
                int r = qRed(c), g = qGreen(c), b = qBlue(c);
                auto bg = raw.pixel(30, 750);
                auto a =
                    std::clamp(std::max({(qRed(bg) - r) / 139., (qGreen(bg) - g) / 176.,
                                         (qBlue(bg) - b) / 192., (r - b + 20) / 62., (r - qRed(bg)) / 31.}),
                               0., 1.);
                if (a < .09)
                    continue;
                auto unmix = [&](int v, int base) {
                    return std::clamp(qRound((v - base) / a + base), 0, 255);
                };
                c = qPremultiply(
                    qRgba(unmix(r, qRed(bg)), unmix(g, qGreen(bg)), unmix(b, qBlue(bg)), qRound(a * 255)));
            }
            im.setPixel(x, y, c);
        }
    int yEnd = angle == 1 ? 210 : angle == 2 ? 211 : angle == 3 ? 213 : 214;
    const int left[]{0, 174, 186, 179, 182}, right[]{0, 219, 233, 226, 238};
    for (int y = 177; y < yEnd; ++y) {
        double w = smooth(177, yEnd, y);
        double lo = std::lerp(189., double(left[angle]), w), hi = std::lerp(230., double(right[angle]), w);
        for (int x = 149; x < 260; ++x) {
            const double edge = std::min(x - lo, hi - x);
            double u = (x - lo) / (hi - lo);
            QRgb sample =
                raw.pixel(std::clamp(qRound(std::lerp(double(left[angle]), double(right[angle]), u)),
                                     left[angle] + 2, right[angle] - 2),
                          yEnd);
            QRgb c = mixColor(qRgb(197, 124, 103), sample, smooth(176, yEnd, u * 3 + y));
            c = mixColor(qRgb(108, 61, 58), c, smooth(.02, 1.9, edge));
            im.setPixel(x, y, mixColor(0, c, edge + .66));
        }
    }
    // Разный наклон шеи на листе. Привязываем основание черепа
    // к общей оси, плавно сводя поправку к нулю над плечом.
    double dx = angle == 1 ? 12.5 : angle == 3 ? 7. : 0.;
    if (dx != 0.) {
        auto paper = im;
        for (int y = 177; y < 260; y++)
            for (int x = 80; x < 335; x++)
                im.setPixel(x, y, sample(paper, x - dx * smooth(177, 204, y) * smooth(258, 211, y), y));
    }
    // Пятка спереди уже на общей плоскости пола. В профиль и
    // со спины разница в 4–8 px распределяется ниже колена.
    if (angle > 1) {
        auto paper = im;
        double dy = angle == 2 ? 8. : angle == 3 ? 5. : 4.;
        for (int y = 731; y < 1043; y++)
            for (int x = 80; x < 335; x++)
                im.setPixel(x, y, sample(paper, x, y - dy * smooth(730, 974, y)));
    }
    return im;
}

// В профиль за предплечьем скрыты пояс и часть бедра. Продолжаем
// обе границы ткани по касательным и сохраняем рассеянную тень руки.
void side(QImage &im) {
    for (int y = 231; y <= 586; ++y) {
        double back = curve(y, {{179, 231},
                                {174, 246},
                                {171, 265},
                                {175, 292},
                                {187, 336},
                                {197, 386},
                                {194, 414},
                                {186, 436},
                                {178, 445}});
        double l = curve(y, {{177, 231},
                             {173, 257},
                             {180, 317},
                             {182, 361},
                             {180, 390},
                             {187, 440},
                             {191, 490},
                             {186, 515},
                             {190, 557},
                             {209, 586}});
        double r = curve(y, {{225, 231},
                             {234, 252},
                             {229, 281},
                             {226, 310},
                             {220, 363},
                             {223, 390},
                             {219, 455},
                             {222, 488},
                             {236, 520},
                             {237, 543},
                             {227, 570},
                             {217, 586}});
        for (int x = 155; x < 245; x++) {
            double w =
                smooth(l - 7, l - 2, x) * smooth(r + 8, r + 2, x) * smooth(231, 264, y) * smooth(586, 579, y);
            if (!w)
                continue;
            double depth = std::abs(x - 210.);
            auto fill = mixColor(qRgb(252, 207, 187), qRgb(255, 213, 194), smooth(325, 550, y));
            fill = mixColor(fill, qRgb(229, 162, 139), smooth(17, 58, depth) * .42);
            if (y > 442 && y < 508) {
                double u = x - 210.;
                double top = 469.1 + .06 * u + .0021 * u * u;
                double bottom = 479.6 - .025 * u + .005 * u * u;
                double d = std::min(y - top, bottom - y);
                auto cloth = mixColor(qRgb(69, 43, 73), qRgb(109, 79, 108), smooth(-.3, 1.1, d));
                fill = mixColor(fill, cloth, smooth(-1.1, .5, d));
            }
            if (y > 294 && y < 319)
                fill = mixColor(fill, qRgb(194, 142, 123),
                                .4 * smooth(298, 304, y - .22 * (x - 201)) *
                                    smooth(311, 308, y - .22 * (x - 201)));
            if (y < 441) {
                auto d = x - back;
                fill = mixColor(qRgb(104, 60, 57), fill, smooth(.3, 1.8, d));
                fill = mixColor(0, fill, d + .6);
            }
            im.setPixel(x, y, mixColor(im.pixel(x, y), fill, w));
        }
    }
}

// Отделяем плечевой пояс от рук. Под ближней рукой в 135°
// восстанавливаем переход от лопатки к боковой поверхности торса.
void torso(QImage &im, int angle) {
    if (angle == 2) {
        side(im);
        return;
    }
    for (int y = 220; y < 580; ++y) {
        double lo, hi;
        if (angle == 1) {
            lo = curve(y, {{141, 221},
                           {136, 235},
                           {139, 265},
                           {146, 302},
                           {146, 306},
                           {150, 328},
                           {140, 395},
                           {99, 460}});
            hi = curve(y, {{261, 225},
                           {265, 248},
                           {273, 262},
                           {282, 270},
                           {307, 305},
                           {302, 318},
                           {295, 333},
                           {282, 342},
                           {277, 346},
                           {277, 354},
                           {282, 370},
                           {320, 466}});
        } else if (angle == 3) {
            lo =
                curve(y, {{153, 226}, {148, 246}, {148, 287}, {158, 320}, {158, 328}, {150, 375}, {98, 464}});
            hi = curve(y, {{262, 225},
                           {277, 248},
                           {283, 267},
                           {313, 296},
                           {313, 315},
                           {300, 330},
                           {280, 340},
                           {278, 349},
                           {275, 380},
                           {286, 408},
                           {318, 469}});
        } else {
            lo = curve(y, {{135, 225},
                           {130, 239},
                           {132, 262},
                           {140, 293},
                           {140, 302},
                           {133, 335},
                           {117, 380},
                           {95, 460}});
            hi = 419 - lo;
        }
        for (int x = 89; x < 326; ++x) {
            auto c = im.pixel(x, y);
            if (angle == 3 && x > 217 && y > 251 && y < 382) {
                double left = curve(y, {{228, 253}, {235, 282}, {245, 309}, {261, 345}, {276, 379}});
                double right = curve(y, {{275, 253}, {283, 276}, {292, 306}, {303, 339}});
                double w = smooth(left - 10, left - 3, x) * smooth(right + 5, right + 1, x) *
                           smooth(251, 279, y) * smooth(382, 373, y);
                auto skin = mixColor(qRgb(255, 215, 197), qRgb(239, 177, 152), smooth(246, 298, x) * .50);
                auto cloth = mixColor(qRgb(127, 95, 126), qRgb(73, 54, 79), smooth(273, 340, y));
                double d = std::min(x - 292. + .87 * (y - 290.), 342. - y - .011 * (x - 270.) * (x - 270.));
                skin = mixColor(skin, cloth, smooth(-.8, .9, d) * smooth(260, 272, x));
                if (y > 329)
                    skin = mixColor(qRgb(104, 59, 57), skin, smooth(.4, 2., hi - x));
                c = mixColor(c, skin, w);
            }
            double cover = std::min(x - lo, hi - x);
            if (y < 257 && ((angle == 1 && x > 238) || (angle == 3 && x < 179))) {
                double correct = angle == 1 ? smooth(240, 254, x) : smooth(175, 160, x);
                c = mixColor(c, qPremultiply(qRgba(254, 211, 192, qAlpha(c))),
                             correct * smooth(219, 228, y) * smooth(256, 245, y));
            }
            im.setPixel(x, y, mixColor(0, c, cover + .75));
        }
    }
}

QImage sideArm(const QImage &source) {
    // Путь проходит по центру исходного контура запястья и пальцев.
    QPainterPath p;
    p.moveTo(179, 264);
    p.cubicTo(178, 234, 186, 220, 207, 220);
    p.cubicTo(226, 220, 238, 237, 231, 269);
    p.cubicTo(227, 295, 225, 324, 221, 350);
    p.cubicTo(219, 370, 224, 377, 222.6, 399);
    p.cubicTo(221, 429, 217, 453, 221, 484);
    p.cubicTo(222, 496, 232, 499, 233.4, 513);
    p.lineTo(236.2, 536.4);
    p.cubicTo(236, 543, 228, 539, 225, 528);
    p.lineTo(227.4, 564.5);
    p.cubicTo(228, 571, 220, 575, 218, 564);
    p.lineTo(219, 572);
    p.cubicTo(219, 580, 211, 580, 209.7, 570);
    p.lineTo(209, 568);
    p.cubicTo(207, 577, 200, 569, 199, 560);
    p.cubicTo(194, 567, 188, 555, 187.8, 544);
    p.cubicTo(185, 511, 192, 497, 191.5, 484);
    p.cubicTo(191, 451, 187, 449, 184, 425);
    p.cubicTo(175, 382, 186, 377, 182, 341);
    p.cubicTo(181, 317, 178, 287, 179, 264);
    p.closeSubpath();
    QImage im = clearImage(size);
    QPainter painter(&im);
    painter.setRenderHint(QPainter::Antialiasing);
    painter.setClipPath(p);
    painter.drawImage(0, 0, source);
    painter.setClipping(false);
    QLinearGradient ink(0, 225, 0, 290);
    ink.setColorAt(0, QColor(173, 90, 68, 28));
    ink.setColorAt(1, QColor(111, 61, 56));
    painter.setPen(QPen(QBrush(ink), .81, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
    painter.drawPath(p);
    return im;
}

QImage oblique(const QImage &profile, int shoulder, int elbow, int wrist, bool far) {
    auto arm = clearImage(size);
    for (int y = 214; y < 610; ++y) {
        double src = y - 7 * smooth(300, 492, y) - (far ? 5 * smooth(275, 243, y) : 0.);
        double middle = curve(y, {{double(shoulder), 246},
                                  {double(elbow), 366},
                                  {double(wrist), 495},
                                  {wrist + .13 * (wrist - elbow), 570}});
        double u = curve(src, {{205, 245}, {202, 325}, {201, 360}, {201, 391}, {206, 487}});
        double scale = 1. - .20 * smooth(493, 531, y);
        for (int x = int(middle) - 45; x <= int(middle) + 45; ++x) {
            auto c = sample(profile, u + (x - middle) / scale, src);
            if (far && qAlpha(c)) {
                auto shade = qPremultiply(qRgba(179, 100, 87, qAlpha(c)));
                c = mixColor(c, shade, .07 * smooth(550, 245, y));
            }
            arm.setPixel(x, y, c);
        }
    }
    return arm;
}
} // namespace

int main(int argc, char **argv) {
    if (argc != 3)
        return 1;
    try {
        QDir ref(argv[1]), out(argv[2]);
        QImage sheet(ref.filePath("views.png"));
        if (sheet.size() != QSize(2610, 1152) || !out.mkpath("."))
            return 2;
        auto source = [&](int k) {
            constexpr int centers[]{320, 885, 1245, 1714, 2290};
            return sheet.copy(centers[k] - 210, 6, 420, 1044).convertToFormat(format);
        };
        auto original = front(out.absoluteFilePath("../.."));
        auto arm = sideArm(source(2));
        auto store = [&](int k, const View &v) {
            const auto tail = QString::number(k) + ".png";
            save(v.body, out.filePath("base_" + tail));
            save(v.armL, out.filePath("armL_base_" + tail));
            save(v.armR, out.filePath("armR_base_" + tail));
        };
        auto faceOn = original;
        socket(faceOn);
        store(0, faceOn);
        for (int k = 1; k <= 4; k++) {
            View v{extract(source(k), k), {}, {}};
            torso(v.body, k);
            if (k == 1) {
                v.armL = oblique(arm, 139, 126, 111, false);
                v.armR = oblique(arm, 255, 276, 303, true);
            } else if (k == 2) {
                v.armL = arm;
                v.armR = arm;
            } else if (k == 3) {
                v.armL = oblique(arm, 253, 271, 306, false);
                v.armR = oblique(arm, 150, 131, 110, true);
            } else {
                auto rear = [](const QImage &source) {
                    auto arm = source;
                    for (int y = 214; y < 322; ++y)
                        for (int x = 80; x < 340; ++x)
                            arm.setPixel(x, y, sample(source, x, y - 5. * smooth(319, 266, y)));
                    return arm;
                };
                v.armR = rear(original.armL);
                v.armL = rear(original.armR);
                socket(v);
            }
            store(k, v);
            if (k < 4)
                store(8 - k, {v.body.flipped(Qt::Horizontal), v.armR.flipped(Qt::Horizontal),
                              v.armL.flipped(Qt::Horizontal)});
        }
    } catch (const std::exception &error) {
        std::cerr << error.what() << '\n';
        return 3;
    }
}
