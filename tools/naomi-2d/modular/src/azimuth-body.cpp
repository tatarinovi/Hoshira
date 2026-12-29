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
    // Одиночная точка фона в просвете между коленями расширяет
    // контур на одну строку. Убираем её до построения узлов сетки.
    if (angle == 1 || angle == 3)
        for (int y = 680; y < 742; ++y)
            for (int x = 184; x < 219; ++x)
                if (!qAlpha(im.pixel(x, y - 1)) && !qAlpha(im.pixel(x, y + 1)))
                    im.setPixel(x, y, 0);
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
                // Под поднятым локтем виден изгиб бокового края.
                // Верхний срез и нижний кант соединяются по дуге.
                double top = x - 292. + .87 * (y - 290.);
                double rim = 341. - y - .011 * (x - 280.) * (x - 280.);
                double arc = 14. - std::hypot(std::min(0., x - 284.), std::max(0., y - 327.));
                double d = std::min({top, rim, arc});
                cloth = mixColor(qRgb(69, 43, 69), cloth, smooth(-.3, 1.8, d));
                skin = mixColor(skin, cloth, smooth(-.8, .9, d));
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
        double src = y - 7 * smooth(300, 492, y) - (far ? 2 * smooth(275, 243, y) : 0.);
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
// Края корпуса на промежуточных ракурсах, без предплечий и кистей.
// Скрытая ближней рукой половина пояса продолжается под ладонью.
std::pair<double, double> outline(int view, double y) {
    switch (view) {
    case 0:
        return {curve(y, {{541, 205},
                          {537, 251},
                          {534, 271},
                          {549, 316},
                          {535, 354},
                          {515, 394},
                          {502, 434},
                          {504, 474}}),
                curve(y, {{635, 205},
                          {649, 235},
                          {658, 256},
                          {650, 279},
                          {638, 288},
                          {635, 322},
                          {646, 361},
                          {656, 394},
                          {666, 438},
                          {664, 474}})};
    case 1:
        return {curve(y, {{1198, 205},
                          {1209, 236},
                          {1215, 280},
                          {1221, 300},
                          {1230, 324},
                          {1218, 350},
                          {1181, 396},
                          {1164, 437},
                          {1172, 474}}),
                curve(y, {{1281, 205},
                          {1288, 218},
                          {1316, 240},
                          {1324, 263},
                          {1317, 282},
                          {1302, 289},
                          {1300, 335},
                          {1308, 380},
                          {1311, 414},
                          {1319, 454},
                          {1316, 474}})};
    case 2:
        return {curve(y, {{505, 205},
                          {501, 238},
                          {509, 267},
                          {525, 319},
                          {520, 347},
                          {493, 395},
                          {479, 436},
                          {492, 474}}),
                curve(y, {{581, 205},
                          {591, 218},
                          {617, 241},
                          {625, 263},
                          {618, 281},
                          {607, 289},
                          {603, 332},
                          {607, 377},
                          {603, 416},
                          {608, 456},
                          {607, 474}})};
    default:
        return {curve(y, {{1160, 205},
                          {1168, 249},
                          {1176, 278},
                          {1188, 318},
                          {1176, 352},
                          {1156, 392},
                          {1144, 427},
                          {1142, 453},
                          {1144, 474}}),
                curve(y, {{1281, 205},
                          {1297, 238},
                          {1308, 260},
                          {1305, 278},
                          {1297, 286},
                          {1299, 327},
                          {1304, 376},
                          {1309, 419},
                          {1309, 475}})};
    }
}

std::pair<int, int> span(const QImage &im, int y) {
    int l = 0, r = im.width() - 1;
    while (l < r && qAlpha(im.pixel(l, y)) < 128)
        ++l;
    while (l < r && qAlpha(im.pixel(r, y)) < 128)
        --r;
    if (r <= l)
        throw std::runtime_error("Пропуск контура корпуса");
    return {l, r};
}

// Переносим на отдельную поверхность только материал между плечом и бедром.
// Опускаем исходные руки, голову и ноги. Контур в месте стыка с ними берём
// из того же циклического сплайна, которым движутся суставы в turn.vert.
QImage intermediate(const QImage &raw, const std::array<QImage, 5> &views, int k) {
    auto out = clearImage(size);
    for (int y = 177; y < 580; ++y) {
        auto a = span(views[k == 0 ? 1 : k - 1], y), b = span(views[k], y);
        auto c = span(views[k + 1], y), d = span(views[k == 3 ? 3 : k + 2], y);
        auto half = [](int a, int b, int c, int d) { return (9. * (b + c) - a - d) / 16.; };
        double l = half(a.first, b.first, c.first, d.first);
        double r = half(a.second, b.second, c.second, d.second);
        // За плечевым суставом нужен запас кожи с обеих сторон.
        if (k == 0 || k == 3) {
            double shoulder = smooth(211, 220, y) * smooth(243, 229, y);
            l -= 8. * shoulder;
            r += 12. * shoulder;
        }
        double sy = std::lerp(236., k < 2 ? 448. : 456., (y - 276.) / (k < 2 ? 258. : 262.));
        auto [left, right] = outline(k, sy);
        // Не переносим тени дальнего локтя и пальцы на пояс.
        const double start =
            k == 1 ? curve(sy, {{1236, 206}, {1223, 288}, {1219, 322}, {1213, 373}, {1211, 399}, {1221, 453}})
                   : left;
        const double end =
            k == 3 ? curve(sy, {{1256, 221}, {1265, 282}, {1273, 323}, {1283, 370}, {1295, 399}, {1306, 436}})
                   : right;
        const double first =
            curve(sy, {{524, 212}, {544, 284}, {548, 338}, {560, 388}, {563, 412}, {563, 465}});
        const double last =
            curve(sy, {{586, 212}, {586, 259}, {581, 323}, {588, 370}, {591, 401}, {604, 467}});
        for (int x = int(l) - 2; x <= int(r) + 2; ++x) {
            double u = (x - l) / (r - l);
            auto at = [&](int i, std::pair<int, int> bounds) {
                return sample(views[i], std::lerp(bounds.first, bounds.second, u), y);
            };
            auto base = mixColor(at(k, b), at(k + 1, c), .5);
            if ((k == 0 || k == 3) && (x > 234 || x < 186))
                base = mixColor(base, qRgb(254, 212, 193), smooth(215, 221, y) * smooth(239, 231, y));
            // Ниже пояса у двух соседних проекций разные границы
            // ближней ноги. Продлеваем единственную линию с рисунка
            // в три четверти и совмещаем её с серединой выреза.
            constexpr double joint[]{.545, .70, .31, .46};
            auto align = [&](double seam) {
                double t = joint[k];
                return u < t ? u * seam / t : std::lerp(seam, 1., (u - t) / (1. - t));
            };
            if (y >= 541) {
                int view = k < 2 ? 1 : 3;
                auto bounds = k == view ? b : c;
                double crease = k < 2 ? 227. - .04 * (y - 541) : 195. - .05 * (y - 541);
                double v = align((crease - bounds.first) / (bounds.second - bounds.first));
                base = sample(views[view], std::lerp(bounds.first, bounds.second, v), y);
            }
            double sx = std::lerp(left, right, u);
            if (k == 2)
                sx = std::lerp(sx, std::lerp(left, right, align((504. - left) / (right - left))),
                               smooth(455, 514, y));
            double edge = std::min(x - l, r - x);
            double weight = smooth(226, 264, y) * smooth(568, 541, y);
            double backFill = k == 3 ? smooth(end - 17., end - 10., sx) * smooth(377, 346, sy) : 0.;
            if (k == 3)
                sx = std::min(sx, end - 13.);
            if (k == 1 && sy < 235)
                sx = std::min(sx, right - 5.);
            if (k == 1)
                sx = std::max(sx, start + 7.);
            if (k == 0 && y < 285) {
                // Вырез под дальней рукой не должен оставлять на ключице второй контур.
                sx = std::min(sx, right - 4. - 10. * smooth(282, 267, y));
                sx = std::max(sx, left + 6.);
            }
            auto color = sample(raw, std::clamp(sx, left + 2., right - 2.), sy);
            if (k == 2) {
                // На задней четверти рука перекрывает талию и пересекает пояс.
                // Продлеваем пояс по касательной, не оставляя на бедре контура кисти.
                double mask = smooth(first - 10, first - 4, sx) * smooth(last + 8, last + 2, sx);
                double z = sx - 550.;
                auto skin = mixColor(qRgb(255, 217, 198), qRgb(239, 178, 156), .43 * smooth(-14, 56, z));
                double band = std::min(sy - (390. + .0019 * z * z), 402. + .006 * z * z - sy);
                auto ink = mixColor(qRgb(66, 43, 71), qRgb(115, 84, 110), smooth(-.35, 1.1, band));
                auto layer = mixColor(skin, ink, smooth(-1., .3, band));
                color = mixColor(color, layer, mask);
                if (sy > 414 && sx > 535)
                    color = mixColor(color, skin, smooth(414, 440, sy) * smooth(535, 559, sx));
            }
            color = mixColor(qRgb(118, 66, 66), color, smooth(-.45, 1.6, edge));
            auto pixel = mixColor(0, color, edge + 1.);
            if (backFill > 0) {
                auto skin = mixColor(qRgb(255, 217, 198), qRgb(239, 178, 156), .33 * smooth(r - 34, r, x));
                pixel = mixColor(pixel, mixColor(0, skin, edge + 1.), smooth(2, 7, edge) * backFill);
            }
            out.setPixel(x, y, mixColor(base, pixel, weight));
        }
    }
    return out;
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
        std::array<QImage, 5> bodies{faceOn.body};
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
            bodies[k] = v.body;
            store(k, v);
            if (k < 4)
                store(8 - k, {v.body.flipped(Qt::Horizontal), v.armR.flipped(Qt::Horizontal),
                              v.armL.flipped(Qt::Horizontal)});
        }
        for (int side = 0; side < 2; ++side) {
            QImage sheet(ref.filePath(side == 0 ? "turn-base-front.png" : "turn-base-back.png"));
            if (sheet.size() != QSize(1774, 887))
                return 2;
            sheet = sheet.convertToFormat(format);
            for (int k = side * 2; k < side * 2 + 2; ++k) {
                auto mid = intermediate(sheet, bodies, k);
                save(mid, out.filePath(QString("half_%1.png").arg(k)));
                save(mid.flipped(Qt::Horizontal), out.filePath(QString("half_%1.png").arg(7 - k)));
            }
        }
    } catch (const std::exception &error) {
        std::cerr << error.what() << '\n';
        return 3;
    }
}
