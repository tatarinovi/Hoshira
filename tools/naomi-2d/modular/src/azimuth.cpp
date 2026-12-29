// На каждой широте поверхности сохраняем 13 узлов сетки и полосу материала.
// Восемь направлений занимают восемь колонок. Только корпус базы получает
// ещё восемь промежуточных развёрток под основными полосами, с шага 22,5°.
#include "mesh.h"
#include <QDir>
#include <iostream>
#include <tuple>

using namespace naomi;
namespace {
constexpr int slices = 8, pitch = 256, start = 24, width = 224, segments = 12;
using Section = std::array<double, segments + 1>;
using Limits = std::pair<double, double>;
enum class Part { Body, Arm, Leg, Head, Ear, Pins, Band, Cup, Disk };
struct Strip {
    Part part;
    int offset, y0, height;
};
QImage load(const QDir &root, const QString &name, int k) {
    auto path = root.filePath(name + "_" + QString::number(k) + ".png");
    QImage im = QImage(path).convertToFormat(format);
    if (im.size() != QSize(420, 1044))
        throw std::runtime_error(path.toStdString());
    return im;
}

double line(double y, std::initializer_list<Point> knots) {
    auto a = knots.begin();
    for (auto b = a + 1; b != knots.end(); ++a, ++b)
        if (y <= b->y)
            return std::lerp(a->x, b->x, std::clamp((y - a->y) / (b->y - a->y), 0., 1.));
    return a->x;
}

Limits extent(const QImage &im, int y) {
    if (y < 0 || y >= im.height())
        return {420, -1};
    auto row = reinterpret_cast<const QRgb *>(im.constScanLine(y));
    int l = 0, r = 419;
    while (l < 419 && qAlpha(row[l]) < 76)
        l++;
    while (r > l && qAlpha(row[r]) < 76)
        r--;
    if (r <= l)
        return {420, -1};
    return {l, r + 1};
}

// Граница ближней ноги проходит по внутреннему контуру бедра,
// затем по щиколотке и носку. Дальнюю стопу продолжаем под ближней
// той же колодкой, чтобы в профиль оставались две полные сетки.
void legs(QImage &body, QImage &left, QImage &right, int k, QString id) {
    bool iris = id == "iris", base = id == "base", mirror = k > 4;
    int view = std::min(k, 8 - k);
    for (int y = 540; y < 1044; y++) {
        auto row = reinterpret_cast<QRgb *>(body.scanLine(y));
        int join = base ? 580 : iris ? 591 : 610;
        if (y < (base ? 548 : iris ? 552 : join - 5))
            continue;
        double split = 210;
        if (view == 1) {
            if (iris)
                split = line(y, {{214, 590},
                                 {213, 690},
                                 {206, 765},
                                 {208, 817},
                                 {210, 925},
                                 {209, 960},
                                 {235, 996},
                                 {238, 1025}});
            else if (base)
                split = line(y, {{228, 548}, {228, 576}, {224, 612}, {217, 652}, {213, 677},
                                 {212, 690}, {210, 716}, {209, 732}, {199, 802}, {196, 978},
                                 {220, 1023}});
            else
                split = line(
                    y,
                    {{212, 600}, {210, 708}, {201, 802}, {197, 956}, {210, 994}, {230, 1009}, {236, 1028}});
        }
        if (view == 3) {
            if (iris)
                split = line(
                    y, {{211, 591}, {219, 655}, {212, 722}, {207, 775}, {207, 926}, {203, 986}, {201, 1030}});
            else if (base)
                split = line(y, {{197, 548}, {196, 566}, {196, 588}, {199, 612}, {205, 650},
                                 {206, 676}, {205, 690}, {203, 716}, {199, 732}, {185, 795}, {192, 945},
                                 {205, 1033}});
            else
                split = line(y, {{195, 600},
                                 {211, 652},
                                 {216, 682},
                                 {211, 807},
                                 {207, 960},
                                 {221, 980},
                                 {216, 1000},
                                 {213, 1022}});
        }
        // Пока ноги соприкасаются, весь штрих принадлежит ближней.
        // Выше колена уточняем границу по туши, ниже она идёт в просвете.
        if (base && (view == 1 || view == 3) && y < 683) {
            auto ink = [&](int x) { return qGreen(row[mirror ? 419 - x : x]); };
            int center = qRound(split), edge = center;
            for (int x = center - 2; x <= center + 2; ++x)
                if (ink(x) < ink(edge))
                    edge = x;
            split = edge + (view == 1 ? 1 : 0);
        }
        double stride = iris ? (view == 3 ? 59. : 74.) : 85.;
        for (int x = 0; x < 420; x++) {
            int u = mirror ? 419 - x : x;
            auto c = row[x];
            if (iris && y < join) {
                // Разрез юбки открывает бедро раньше, чем заканчивается
                // боковая пола. Доводим ногу под обе кромки, а цвет кожи
                // оставляем только на её собственной сетке.
                auto skin = [](QRgb p) { return qAlpha(p) > 30 && qRed(p) > qBlue(p) + 19 && qRed(p) > 124; };
                auto under = body.pixel(x, 607);
                if (skin(c)) {
                    row[x] = 0;
                    // Отдельные кончики пальцев на дальнем краю плаща
                    // не входят в силуэт ноги.
                    if ((view == 1 && u > 303) || (view == 3 && u < 154))
                        continue;
                } else if (view == 0 && x >= 242 && x <= 282) {
                    c = body.pixel(239, 607);
                } else if (skin(under)) {
                    c = interpolate(under, qRgb(213, 146, 130), qRound(125 * smooth(595, 558, y)));
                } else
                    continue;
            }
            if (base && y < join) {
                // Внутренний контур ноги выходит из тени постепенно.
                // Снаружи до границы всегда лежит непрозрачная кожа.
                row[x] = interpolate(c, 0, qRound(256 * smooth(550, 580, y)));
            }
            if (y >= join) {
                // Материал ленты остаётся на поясе, а под ним продолжается нога.
                bool strap = !base && y < (iris ? 638 : 625) && view < 3 && qBlue(c) > qRed(c) + 5 &&
                             (iris ? (view == 0   ? x > 238
                                      : view == 1 ? x > 183
                                                  : u > 277)
                                   : (k == 0   ? x > 139 && x < 167
                                      : k == 1 ? x > 180 && x < 207
                                               : k == 7 && x > 136 && x < 162));
                // Тёмный кант конца ленты не всегда синее красного.
                // На просвете рядом с бедром он остаётся частью ткани.
                if (iris && y < 638 && ((k == 1 && x > 282) || (view == 2 && u > 277))) {
                    if (qRed(c) > qBlue(c) + 19)
                        row[x] = 0;
                    continue;
                }
                if (!strap)
                    row[x] = 0;
                else
                    c = qRgb(254, 211, 193);
            }
            if (!qAlpha(c))
                continue;
            if (view == 0 || view == 4) {
                bool isLeft = (x < 210) != (view == 4);
                (isLeft ? left : right).setPixel(x, y, c);
                continue;
            }
            if (view == 2 && iris && y < 641 && u > 278)
                continue;
            bool far = (view == 1 && u >= split) || (view == 3 && u < split);
            if (far) {
                if (y < 936)
                    (mirror ? left : right).setPixel(x, y, c);
                continue;
            }
            (mirror ? right : left).setPixel(x, y, c);
            if (view != 2 && y < 936)
                continue;
            int farX = x + (mirror ? -1 : 1) * (view == 1 ? 1 : view == 3 ? -1 : 0) * qRound(stride);
            // У базы подъём дальней стопы задаёт сетка, а не текстура.
            // Иначе на полпути между ракурсами под пальцами остаётся
            // второй отпечаток подошвы, отстоящий на шесть пикселей.
            int farY = y - qRound((base || view == 2 ? 0. : 6.) * smooth(936, 998, y));
            if (farX >= 0 && farX < 420)
                (mirror ? left : right).setPixel(farX, farY, c);
        }
    }
    // Нижняя часть дальней ноги восстанавливается по ближней. Сводим
    // контуры колена и голени к общей точке под верхним краем сапога.
    if (view == 1 || view == 3) {
        auto &far = mirror ? left : right;
        auto src = far;
        const auto &near = mirror ? right : left;
        int stride = (mirror ? -1 : 1) * (view == 1 ? 1 : -1) * (iris ? (view == 3 ? 59 : 74) : 85);
        for (int y = 856; y < 936; y++) {
            auto [l, r] = extent(src, y);
            auto [a, b] = extent(near, y);
            double t = smooth(856, 936, y);
            double lo = std::lerp(l, a + stride, t), hi = std::lerp(r, b + stride, t);
            for (int x = 70; x < 350; x++) {
                double u = (x - lo) / (hi - lo);
                auto pick = [&](QImage const &image, double low, double high) {
                    return sample(image, std::clamp(std::lerp(low, high, u), 1., 418.), y);
                };
                far.setPixel(x, y, interpolate(pick(src, l, r), pick(near, a, b), qRound(256 * t)));
            }
        }
    }
}

// Носки и подошвы на листах имеют немного разную высоту.
// Широты совпадают с линиями щиколотки, шнуровки и пола.
double latitude(Part part, int k, int y, QString id) {
    int view = std::min(k, 8 - k);
    if (part == Part::Leg) {
        bool front = view == 0;
        constexpr double bottom = 1036.;
        if (id == "base")
            return y;
        double shift = id == "iris" ? (front ? 0. : -4.) : (front ? 0. : view == 2 ? 24. : 28.);
        return y + shift * smooth(715, 895, y) * smooth(bottom, 903, y);
    }
    if (part == Part::Head) {
        if (view == 2)
            return y + 2. * smooth(90, 132, y) * smooth(194, 148, y);
        if (view == 1)
            return y - 1.25 * smooth(109, 126, y) * smooth(193, 173, y);
    }
    return y;
}
// Соответствия в портрете заданы уголками глаз, прядями и носом.
// По мере ухода за висок дальний глаз занимает всё меньшую дугу.
Section portrait(int k, double y, double left, double right) {
    constexpr Section eyes[5] = {{120, 144, 165, 172, 186, 198, 210, 222, 234, 247, 254, 271, 296},
                                 {125, 155, 186, 205, 225, 236, 245, 256, 264, 271, 274, 280, 290},
                                 {128, 157, 193, 232, 254, 262, 267, 270, 271, 272, 273, 274, 279},
                                 {136, 157, 182, 204, 225, 239, 249, 256, 262, 267, 271, 275, 281},
                                 {125, 139, 154, 168, 182, 196, 210, 224, 238, 252, 266, 280, 294}};
    constexpr Section jaw[5] = {{121, 141, 158, 174, 185, 198, 210, 222, 235, 246, 256, 273, 295},
                                {128, 152, 175, 200, 216, 228, 239, 247, 257, 266, 270, 279, 288},
                                {128, 153, 190, 227, 243, 257, 266, 270, 272, 273, 274, 275, 277},
                                {140, 158, 182, 204, 225, 239, 249, 256, 262, 267, 271, 275, 281},
                                {125, 139, 154, 168, 182, 196, 210, 224, 238, 252, 266, 280, 294}};
    int view = std::min(k, 8 - k);
    // На макушке и затылке узлы проходят по пробору и длинным
    // прядям. За подбородком карта плавно переходит к оси шеи.
    constexpr Section crown[5] = {{110, 138, 154, 169, 184, 199, 212, 223, 239, 253, 268, 281, 310},
                                  {110, 142, 159, 178, 198, 219, 233, 245, 258, 270, 279, 286, 310},
                                  {110, 139, 156, 179, 201, 222, 244, 256, 267, 274, 279, 285, 310},
                                  {110, 138, 158, 180, 199, 218, 236, 250, 262, 272, 279, 285, 310},
                                  {110, 130, 148, 170, 186, 198, 210, 222, 234, 250, 272, 290, 310}};
    double weight = smooth(210, 173, y);
    Section s;
    for (int j = 0; j <= segments; j++) {
        int i = k > 4 ? segments - j : j;
        double x = std::lerp(eyes[view][i], jaw[view][i], smooth(143, 170, y));
        x = std::lerp(crown[view][i], x, smooth(65, 115, y));
        if (view == 2) {
            double edge = k > 4 ? 420 - left : right;
            x = std::min(x, edge - 1.45 * (segments - i));
        }
        if (k > 4)
            x = 420 - x;
        if (j == 0 || j == segments)
            x = j ? right : left;
        s[j] = std::lerp(std::lerp(left, right, j / 12.), x, weight);
    }
    return s;
}

Section section(Part part, int k, double y, double l, double r, QString id) {
    Section s{};
    if (part == Part::Head)
        s = portrait(k, y, l, r);
    else {
        double mid = .5, shoulder = .25;
        int v = std::min(k, 8 - k);
        if (part == Part::Body) {
            double angle = v == 1 ? .16 : v == 2 ? .21 : v == 3 ? -.075 : 0.;
            double arc = smooth(204, 274, y) * smooth(413, 330, y);
            double waist = smooth(340, 435, y) * smooth(608, 474, y);
            // Грудь, застёжка и бант огибают корпус по разным дугам.
            if (id == "iris")
                angle = v == 1 ? .15 : v == 2 ? .30 : v == 3 ? -.09 : 0.;
            if (id == "half") {
                constexpr double arcShift[]{.09, .22, .10, -.04};
                angle = arcShift[std::min(k, 7 - k)];
            }
            mid += angle * (arc + .77 * waist);
            if (id == "base" || id == "half") {
                // Ось живота не совпадает с серединой силуэта.
                int pose = 2 * k + (id == "half");
                constexpr double axis[]{.50, .685, .76, .827, .86, .59, .45, .44, .50};
                mid = std::lerp(mid, axis[std::min(pose, 16 - pose)],
                                smooth(354, 401, y) * smooth(464, 419, y));
                // Внизу пояса средний узел следует за складкой бедра.
                // На задней четверти складка резко уходит к дальнему краю.
                constexpr double thigh[]{.50, .545, .60, .70, .59, .31, .405, .46, .50};
                mid = std::lerp(mid, thigh[std::min(pose, 16 - pose)],
                                smooth(420, 458, y) * smooth(590, 556, y));
            }
            shoulder = mid * .5;
        }
        if (part == Part::Leg && id == "iris") {
            mid += (v == 1   ? .20
                    : v == 2 ? .34
                    : v == 3 ? -.26
                             : 0.) *
                   smooth(813, 857, y) * smooth(1004, 942, y);
            shoulder = mid * .5;
        }
        const bool mirror = k > (id == "half" ? 3 : 4);
        for (int j = 0; j <= segments; j++) {
            double t = j / double(segments);
            if (mirror)
                t = 1. - t;
            double u = t <= .25  ? 4 * t * shoulder
                       : t <= .5 ? std::lerp(shoulder, mid, 4 * t - 1)
                                 : std::lerp(mid, 1., 2 * t - 1);
            if (mirror)
                u = 1. - u;
            s[j] = std::lerp(l, r, u);
        }
    }
    if (part == Part::Body && id != "base" && id != "half") {
        // Ремень левого кармана и узел на правом бедре асимметричны.
        // Пары узлов задают именно края подвеса, независимо от положения
        // внешнего контура бёдер и размера складки на боковом шве.
        const bool bow = id == "iris";
        const double center[8] = {153, 196, 253, 169, 219, 230, 152, 151};
        const double ribbon[8] = {260, 264, 288, 302, 262, 127, 130, 199};
        double belt = center[k] + (1. - smooth(462, 566, y)) * (k == 1 ? 7. : k == 0 ? 6. : 3.);
        double axis = bow ? ribbon[k] + smooth(389, 574, y) * (k == 7   ? 14.
                                                               : k == 1 ? 7.
                                                               : k == 0 ? 6.
                                                                        : 0.)
                          : belt;
        double w = bow ? smooth(305, 365, y) : smooth(422, 464, y);
        double extent = bow ? 14. : 10.;
        if (k > 1 && k < 7)
            w *= k == 2 && bow ? 1. : .37;
        int mark = bow ? 9 : 3;
        for (int j = 1; j < segments; j++) {
            double x = j <= mark - 1 ? std::lerp(l, axis - extent, double(j) / (mark - 1))
                       : j >= mark + 1
                           ? std::lerp(axis + extent, r, double(j - mark - 1) / (segments - mark - 1))
                           : axis;
            s[j] = std::lerp(s[j], x, w);
        }
    }
    // Не допускаем разворота треугольников даже у самого контура.
    const double gap = std::min(part == Part::Body ? 4. : .77, (r - l) / (segments + .01));
    for (int j = 1; j < segments; j++)
        s[j] = std::clamp(s[j], s[j - 1] + gap, r - gap * (segments - j));
    return s;
}

// Узлы 13 и 14 указывают на оба края детали в соседних
// развёртках. В синем канале хранится вес локальной привязки.
QRgb seam(const QImage &atlas, int chart, int y, Limits patch, double weight) {
    auto map = [&](double x) {
        auto knot = [&](int i) {
            auto c = atlas.pixel(pitch * chart + i, y - 156);
            return (qRed(c) * 256. + qGreen(c)) / 128.;
        };
        int j = 0;
        while (j < segments - 1 && knot(j + 1) < x)
            ++j;
        double u = (j + (x - knot(j)) / (knot(j + 1) - knot(j))) / segments;
        return qRound(255. * std::clamp(u, .045, .955));
    };
    int l = map(patch.first), r = map(patch.second);
    if (r <= l)
        throw std::runtime_error("Швы за краем развёртки");
    return qRgb(l, r, qRound(255. * weight));
}

// Карман огибает бедро. Координаты в середине кармана общие
// для всей высоты бокового шва от пояса до отворота.
void pocketTracks(QImage &atlas) {
    constexpr Limits patches[] = {{97, 144},  {118, 173}, {175, 260}, {248, 294},
                                  {275, 316}, {126, 172}, {160, 245}, {247, 302}};
    for (int y = 396; y < 611; ++y) {
        auto row = reinterpret_cast<QRgb *>(atlas.scanLine(y - 156));
        const double f = smooth(396, 459, y) * smooth(611, 600, y);
        for (int k = 0; k < slices; ++k) {
            const int next = (k + 1) % slices;
            auto a = k == 4 ? Limits{104, 145} : patches[k];
            auto b = k == 7 ? Limits{271, 323} : patches[next];
            row[pitch * k + 13] = seam(atlas, k, 518, a, f);
            row[pitch * k + 14] = seam(atlas, next, 518, b, f);
        }
    }
}

// Ось асимметричной бретели по высоте. В профиль она уходит
// под плечо. Спереди и сзади у неё разные точки крепления.
void strapTracks(QImage &atlas) {
    constexpr int axis[8][7] = {{169, 185, 224, 262, 260, 241, 230}, {189, 205, 240, 276, 282, 263, 250},
                                {219, 232, 243, 248, 252, 260, 265}, {249, 250, 247, 240, 232, 220, 209},
                                {265, 263, 257, 248, 238, 227, 215}, {260, 261, 259, 254, 248, 237, 226},
                                {172, 170, 169, 172, 178, 185, 190}, {171, 172, 193, 222, 218, 196, 185}};
    for (int y = 216; y < 325; ++y) {
        auto row = reinterpret_cast<QRgb *>(atlas.scanLine(y - 156));
        double index = std::clamp((y - 224.) / 16., 0., 6.);
        int i = std::min(5, int(index));
        for (int k = 0; k < slices; ++k) {
            if (k == 2 || k == 5)
                continue;
            const bool back = k == 3 || k == 4;
            double f = smooth(216, 239, y) * (back ? smooth(325, 306, y) : smooth(288, 265, y));
            auto edge = [&](int chart) {
                double x = std::lerp(axis[chart][i], axis[chart][i + 1], index - i);
                return seam(atlas, chart, y, {x - 9, x + 9}, f);
            };
            row[pitch * k + 13] = edge(k);
            row[pitch * k + 14] = edge((k + 1) % slices);
        }
    }
}

void project(QImage &atlas, const QImage &im, Strip strip, int k, QString id = {}) {
    std::vector<Limits> spans;
    for (int y = 0; y < strip.height; y++)
        spans.push_back(extent(im, qRound(latitude(strip.part, k, y + strip.y0, id))));
    // Конец пряди или край воротника может за один ряд сместить
    // границу на десятки пикселей. Не переносим этот скачок на лицо
    // или вырез. Огибающая расширяет запас, не срезая материал.
    if (strip.part == Part::Head)
        std::fill(spans.begin(), spans.end(), Limits{114, 306});
    // Подошва на последних рядах сужается до одного пальца или
    // пятки. Не даём этому срезу растянуть соседний ракурс под стопой.
    if (strip.part == Part::Arm || (strip.part == Part::Leg && id == "base")) {
        int begin = strip.part == Part::Arm ? 0 : 982 - strip.y0;
        auto extend = [&](int i, int j) {
            constexpr double slope = 1.15;
            spans[i].first = std::min(spans[i].first, spans[j].first + slope);
            spans[i].second = std::max(spans[i].second, spans[j].second - slope);
        };
        for (int i = begin + 1; i < strip.height; ++i)
            extend(i, i - 1);
        if (strip.part == Part::Arm)
            for (int i = strip.height - 2; i >= 0; --i)
                extend(i, i + 1);
    }
    for (int j = 0; j < strip.height; j++) {
        int y = strip.y0 + j;
        double sy = latitude(strip.part, k, y, id);
        auto [lo, hi] = spans[j];
        // За краем материала продолжаем ближайшую непустую широту.
        for (int d = 1; hi < lo && d < strip.height; d++) {
            auto a = spans[std::max(0, j - d)], b = spans[std::min(strip.height - 1, j + d)];
            std::tie(lo, hi) = a.first < a.second ? a : b;
        }
        if (hi < lo) {
            lo = 202;
            hi = 218;
            if (strip.part == Part::Pins) {
                lo = k < 4 ? 270 : 162;
                hi = lo + 2;
            }
            if (strip.part == Part::Cup || strip.part == Part::Band) {
                bool leftSide = strip.offset == 592 || strip.offset == 488;
                int view = std::min(k, 8 - k);
                // The hidden half of the band narrows towards the crown.
                // Keep its base on the same axis as the far cup.
                lo = 201 + (leftSide == (view > 2) ? 1 : -1) * 47 * smooth(34, 92, y);
                hi = lo + 18;
            }
        }
        // Небольшой запас под фильтрацию и сглаживание контура.
        for (int n = std::max(0, j - 2); n <= std::min(strip.height - 1, j + 2); n++) {
            lo = std::min(lo, spans[n].first);
            hi = std::max(hi, spans[n].second);
        }
        if (strip.part == Part::Band) {
            for (int n = 0; n < strip.height; ++n) {
                const double margin = 4. * std::abs(j - n);
                lo = std::min(lo, spans[n].first + margin);
                hi = std::max(hi, spans[n].second - margin);
            }
        }
        if (strip.part == Part::Body && y >= 535) {
            // Край подола и свободная лента имеют разную высоту.
            // Пустоты между ними не должны сдвигать всю сетку к поясу.
            auto bounds = spans[548 - strip.y0];
            lo = std::min(lo, bounds.first);
            hi = std::max(hi, bounds.second);
        }

        if (strip.part == Part::Pins && hi - lo < 22) {
            double center = (lo + hi) / 2.;
            lo = center - 11;
            hi = center + 11;
        }
        if (strip.part == Part::Body && y < 230) {
            // В центре поворота шея остаётся над ключицами.
            const double w = smooth(230, 204, y);
            lo = std::lerp(lo, std::min(lo, 116.), w);
            hi = std::lerp(hi, std::max(hi, 304.), w);
        }
        auto knots = section(strip.part, k, sy, std::max(1., lo - 4), std::min(418., hi + 4), id);
        auto row = reinterpret_cast<QRgb *>(atlas.scanLine(j + strip.offset)) + pitch * k;
        double dy = sy - y;
        if (strip.part == Part::Leg && id == "base" && k % 2 && strip.offset == (k > 4 ? 1376 : 1904))
            dy -= 6. * smooth(936, 998, y);
        for (int i = 0; i <= segments; i++) {
            int x = qRound(knots[i] * 128);
            row[i] = qRgb(x >> 8, x & 255, qRound(128 + 4 * dy));
        }
        if (sy < 0 || sy >= 1043)
            continue;
        for (int i = 0; i < width; i++) {
            double u = (i + .5) * segments / width;
            int a = int(u);
            double x = std::lerp(knots[a], knots[a + 1], u - a);
            row[start + i] = sample(im, x - .5, sy);
        }
    }
}

void store(const QImage &atlas, QDir out, QString name) {
    if (!atlas.save(out.filePath("turn-" + name + ".png")))
        throw std::runtime_error("Ошибка экспорта UV");
}
// За корпусом исходный лист обрезает локоть. Скрытую часть продолжаем
// по форме противоположного плеча с укорочением в глубину.
QImage arm(QDir root, QString id, int k, bool left) {
    int v = std::min(k, 8 - k);
    auto prefix = left ? "armL_" : "armR_";
    if (id == "base" || (v != 1 && v != 3) || left == (k < 4))
        return load(root, prefix + id, k);
    auto im = load(root, prefix + id, 8 - k);
    auto dst = clearImage(im.size());
    for (int y = 200; y < 615; y++) {
        double side = (v == 1 ? 1. : -1.) * (left ? -1. : 1.);
        double amount = id == "iris" ? 40. : 17.;
        double offset = side * (amount * smooth(219, 430, y) + 5.);
        for (int x = 49; x < 371; x++) {
            auto c = sample(im, x + offset, y);
            if (qAlpha(c))
                dst.setPixel(x, y, interpolate(c, qPremultiply(qRgba(120, 76, 88, qAlpha(c))), 17));
        }
    }
    return dst;
}
// В профиль середина бокового шва закрыта плечом. Между опорными
// углами рука уже ушла вперёд, и там видны продолжения полос топа.
// Продлеваем рисунок с открытой стороны шва до кромки спины.
void sideSeam(QImage &body, int k, bool top) {
    const int v = std::min(k, 8 - k);
    if (v != 2 && v != 3)
        return;
    // В профиль передняя застёжка оказывается под локтем.
    // Продлеваем пояс по касательной к переднему шву.
    if (v == 2) {
        auto at = [=](int x) { return k > 4 ? 419 - x : x; };
        auto src = body;
        for (int x = 163; x <= 228; ++x)
            for (int y = 426; y < 480; ++y) {
                auto c = src.pixel(at(x), y);
                if (qAlpha(c) < 244)
                    continue;
                double w =
                    smooth(163, 176, x) * smooth(228, 213, x) * smooth(426, 432, y) * smooth(480, 455, y);
                double sy = y + std::clamp((218 - x) * .048, -1., 3.);
                auto d = sample(src, at(232), sy);
                body.setPixel(at(x), y, interpolate(c, d, qRound(256 * w)));
            }
    }
    // Вырез проймы задаёт границу кожи. В исходных проекциях
    // эти места полностью скрыты рукой и дают широкую полосу
    // усреднённого цвета при открытии бока между двумя ракурсами.
    for (int y = 208; y < 441; ++y) {
        for (int x = v == 2 ? 159 : 233; x < (v == 2 ? 241 : 294); ++x) {
            int u = k > 4 ? 419 - x : x;
            auto orig = body.pixel(u, y);
            if (qAlpha(orig) < 245)
                continue;
            auto mix = [](QRgb a, QRgb b, double t) { return interpolate(a, b, qRound(256 * t)); };
            double w = v == 2 ? smooth(159, 174, x) * smooth(241, 222, x)
                              : smooth(233, 249, x) * smooth(294, 277, x);
            w *= smooth(208, 232, y) * smooth(433, 426, y);
            auto skin =
                mix(qRgb(255, 213, 193), qRgb(238, 167, 147), smooth(254, 302, y) * smooth(350, 288, y));
            auto fabric = mix(qRgb(91, 58, 99), qRgb(67, 40, 78), smooth(274, 352, y));
            double cut =
                v == 2 ? 303. - .023 * (x - 197.) * (x - 197.) : 315. - .012 * (x - 264.) * (x - 264.);
            if (v == 3 && !top)
                cut = 292. - .032 * (x - 264.) * (x - 264.);
            if (v == 3 && top) {
                cut = std::min(cut, 332. - .007 * (x - 253.) * (x - 253.));
                w *= smooth(237., 246. + .15 * std::max(0, 300 - y), x);
            }
            if (v == 3 && y < 296 && qRed(orig) < 120)
                w *= smooth(253., 277., x);
            auto color = mix(skin, fabric, smooth(cut - 1., cut + 1., y));
            if (top) {
                double hem =
                    v == 2 ? 338. + .007 * (x - 201) * (x - 201) : 359. - .0025 * (x - 210) * (x - 210);
                color = mix(color, qRgb(255, 208, 185), smooth(hem - 1, hem + 1, y));
                double band = 373. + .0008 * (x - 205) * (x - 205);
                color = mix(color, qRgb(74, 44, 80),
                            smooth(band - 1, band + 1, y) * smooth(band + 16, band + 14, y));
            }
            body.setPixel(u, y, mix(orig, color, w));
        }
    }
}

// У верхней части одежды важны две дуги по горизонтали, у пояса —
// верхняя и нижняя границы по вертикали. Привязка к самим кромкам
// позволяет интерполировать ткань, даже когда меняется ширина полосы.
void baseTracks(QImage &atlas, int k, int offset) {
    int x0 = k * pitch + start, y0 = offset - 156;
    auto fabric = [&](int x, int y) {
        auto p = atlas.pixel(x0 + x, y0 + y);
        return qAlpha(p) > 128 && qBlue(p) > qGreen(p) + 10 && qRed(p) < 166;
    };
    // Узлы на высотах 284, 305, 330. Дальняя дуга постепенно
    // скрывается под ближней. При касании не ищем границу по тени:
    // смена числа тёмных пятен разрывала непрерывность между рядами.
    struct Arcs {
        std::array<int, 4> top, middle, bottom;
    };
    constexpr Arcs guides[]{{{11, 52, 171, 211}, {8, 80, 144, 215}, {9, 93, 129, 213}},
                            {{21, 64, 192, 213}, {19, 91, 154, 214}, {35, 104, 137, 210}},
                            {{37, 62, 202, 211}, {27, 85, 159, 214}, {28, 95, 126, 207}},
                            {{61, 100, 198, 208}, {49, 121, 179, 208}, {59, 121, 141, 204}},
                            {{103, 176, 204, 215}, {89, 201, 210, 216}, {98, 197, 204, 213}},
                            {{165, 208, 214, 218}, {146, 212, 215, 218}, {155, 208, 214, 218}},
                            {{205, 215, 217, 219}, {181, 215, 217, 219}, {173, 213, 216, 219}},
                            {{209, 215, 217, 219}, {209, 215, 217, 219}, {209, 215, 217, 219}},
                            {{99, 105, 119, 125}, {99, 105, 119, 125}, {99, 105, 119, 125}}};
    int pose = 2 * k + (offset != 0);
    auto &guide = guides[std::min(pose, 16 - pose)];
    for (int y = 248; y < 375; ++y) {
        std::array<int, 4> ends{};
        for (int j = 0; j < 4; ++j) {
            double v = std::lerp(guide.top[j], guide.middle[j], smooth(284, 305, y));
            ends[j] = qRound(std::lerp(v, double(guide.bottom[j]), smooth(305, 330, y)));
        }
        if (pose > 8) {
            std::reverse(ends.begin(), ends.end());
            for (auto &v : ends)
                v = width - v;
        }
        int weight = pose == 8 ? 0 : qRound(255 * smooth(251, 279, y) * smooth(365, 337, y));
        atlas.setPixel(k * pitch + 13, y0 + y, qRgb(ends[0], ends[1], weight));
        atlas.setPixel(k * pitch + 14, y0 + y, qRgb(ends[2], ends[3], 0));
    }
    for (int x = 0; x < width; ++x) {
        int u = std::clamp(x, 12, width - 13);
        int lo = 550, hi = 420;
        for (int y = 432; y < 545; ++y)
            if (fabric(u, y)) {
                lo = std::min(lo, y);
                hi = std::max(hi, y + 1);
            }
        if (hi <= lo)
            throw std::runtime_error("Не найдена кромка пояса");
        atlas.setPixel(x0 + x, offset + 448, qRgb(lo - 420, hi - 420, 0));
    }
}

void garment(QDir root, QDir out, QString id) {
    QImage atlas = clearImage({slices * pitch, id == "base" ? 2944 : 2432});
    for (int k = 0; k < slices; k++) {
        auto body = load(root, id, k);
        if (id == "top" || id == "tank")
            sideSeam(body, k, id == "top");
        auto left = clearImage(body.size()), right = clearImage(body.size());
        legs(body, left, right, k, id);
        project(atlas, body, {Part::Body, 0, 156, 512}, k, id);
        if (id == "base") {
            auto half = load(root, "half", k);
            for (int y = 550; y < 580; ++y)
                for (int x = 70; x < 350; ++x)
                    half.setPixel(x, y, interpolate(half.pixel(x, y), 0, qRound(256 * smooth(550, 580, y))));
            project(atlas, half, {Part::Body, 2432, 156, 512}, k, "half");
            baseTracks(atlas, k, 0);
            baseTracks(atlas, k, 2432);
        }
        project(atlas, arm(root, id, k, true), {Part::Arm, 512, 192, 432}, k, id);
        project(atlas, arm(root, id, k, false), {Part::Arm, 944, 192, 432}, k, id);
        project(atlas, left, {Part::Leg, 1376, 524, 528}, k, id);
        project(atlas, right, {Part::Leg, 1904, 524, 528}, k, id);
    }
    if (id == "top" || id == "tank")
        pocketTracks(atlas);
    if (id == "top")
        strapTracks(atlas);
    store(atlas, out, id);
}
// Веки открывают исходную радужку, не сжимая её. Три проекции
// ресниц имеют разную ширину, наклон и положение внешнего уголка.
void eyelids(QImage &face, int k, double close) {
    struct Eye {
        double l, r, h;
        bool right;
    };
    const Eye near[] = {{169, 199, 128, false}, {206, 237, 127, false}, {239, 263, 130, false}};
    const Eye far[] = {{222, 250, 128, true}, {256, 273, 129, true}};
    int v = std::min(k, 8 - k);
    if (v > 2)
        return;
    auto eyelid = [&](Eye eye) {
        for (int x = int(eye.l) - 1; x <= eye.r; x++) {
            double t = std::clamp((x + .5 - eye.l) / (eye.r - eye.l), 0., 1.);
            if (eye.right)
                t = 1. - t;
            double arch = 4. * t * (1. - t);
            double end = eye.h + 5. + 2. * t;
            double upper = end - 5.5 * arch;
            double fold = end + 2.5 + 3.6 * arch;
            double lower = end + 11. * std::sqrt(arch);
            double edge = std::lerp(upper, fold, close);
            double lash = std::lerp(1.68, .57, t) - .18 * close;
            for (int y = 122; y < 151; y++) {
                int u = k > 4 ? 419 - x : x;
                auto c = face.pixel(u, y);
                double mask = smooth(upper - 3.3, upper - 1.4, y) * smooth(lower + 3, lower + .7, y);
                mask *= smooth(eye.l - 1., eye.l + .7, x) * smooth(eye.r + .7, eye.r - 1., x);
                double covered =
                    1. - smooth(edge - .1, edge + .8, y) * smooth(std::lerp(lower, fold, close * close) + 1.,
                                                                  std::lerp(lower, fold, close * close), y);
                auto skin = interpolate(qRgb(238, 171, 148), qRgb(255, 217, 197),
                                        qRound(256 * smooth(eye.h - 4., eye.h + 11., y)));
                auto color = interpolate(c, skin, qRound(256 * covered));
                color = interpolate(color, qRgb(55, 21, 36),
                                    qRound(256 * smooth(lash + .7, lash - .45, std::abs(y - edge))));
                face.setPixel(u, y, interpolate(c, color, qRound(256 * mask * smooth(0, .18, close))));
            }
        }
    };
    eyelid(near[v]);
    if (v < 2)
        eyelid(far[v]);
}
// Поиск соответствий между прядями в развёртках соседних ракурсов.
// Для каждого столбца выбираем полусдвиг d: один и тот же штрих на
// двух рисунках проходит через x-d и x+d. Шаг по d не больше единицы,
// поэтому порядок точек в обеих развёртках сохраняется.
void hairMotion(QImage &atlas, int k) {
    constexpr int limit = 5, states = 2 * limit + 1, height = 224;
    using Costs = std::array<int, states>;
    std::array<std::array<int, width>, height> field{};
    for (int y = 0; y < height; ++y) {
        auto row = reinterpret_cast<const QRgb *>(atlas.constScanLine(y));
        auto from = row + k * pitch + start;
        auto to = row + (k + 1) % slices * pitch + start;
        auto hair = [](QRgb c) { return qAlpha(c) > 210 && qRed(c) < 182 && qBlue(c) > qGreen(c) + 6; };
        auto tone = [](QRgb c) { return (qRed(c) + qGreen(c) * 2 + qBlue(c)) / 4; };
        Costs prev{};
        std::array<Costs, width> path{};
        for (int x = limit + 1; x < width - limit - 1; ++x) {
            Costs cost{};
            for (int i = 0; i < states; ++i) {
                int d = i - limit;
                auto a = from + x - d, b = to + x + d;
                int error = 12 * std::abs(d);
                if (hair(*a) && hair(*b)) {
                    int edgeA = tone(a[1]) - tone(a[-1]);
                    int edgeB = tone(b[1]) - tone(b[-1]);
                    error = std::abs(tone(*a) - tone(*b)) + std::abs(edgeA - edgeB) + d * d;
                } else if (hair(*a) != hair(*b))
                    error += 40;
                int best = i;
                for (int j : {i - 1, i + 1})
                    if (j >= 0 && j < states && prev[j] + 28 < prev[best] + (best == i ? 0 : 28))
                        best = j;
                path[x][i] = best;
                cost[i] = prev[best] + (i == best ? 0 : 28) + error;
            }
            prev = cost;
        }
        int best = limit;
        for (int x = width - limit - 2; x > limit; --x) {
            if (hair(from[x]) && hair(to[x]))
                field[y][x] = best - limit;
            best = path[x][best];
        }
    }
    // Одна прядь пересекает несколько широт. Согласуем смещения
    // по вертикали, чтобы мелкие блики не меняли наклон пряди.
    for (int y = 0; y < height; ++y) {
        for (int x = 0; x < width; ++x) {
            int sum = 0;
            // Для соседних широт учитываем больше точек, чем поперёк
            // пряди: вдоль неё блик может перемещаться на десятки пикселей.
            if (y >= 12 && y < height - 12 && x >= 3 && x < width - 3)
                for (int j = -12; j <= 12; ++j)
                    for (int i = -3; i <= 3; ++i)
                        sum += field[y + j][x + i] * (4 - std::abs(i)) * (13 - std::abs(j));
            atlas.setPixel(k * pitch + start + x, 1400 + y, qRgb(128 + qRound(sum / 169.), 0, 0));
        }
    }
}

void head(QDir root, QDir out) {
    auto atlas = clearImage({slices * pitch, 1400 + 224});
    for (int k = 0; k < slices; k++) {
        auto face = load(root, "head", k);
        project(atlas, face, {Part::Head, 0, 0, 224}, k);
        for (int i = 1; i <= 6; i++) {
            auto frame = face;
            eyelids(frame, k, i / 6.);
            project(atlas, frame, {Part::Head, 1040 + (i - 1) * 40, 116, 40}, k);
        }
        project(atlas, load(root, "earL", k), {Part::Ear, 224, 8, 96}, k);
        project(atlas, load(root, "earR", k), {Part::Ear, 320, 8, 96}, k);
        project(atlas, load(root, "pins", k), {Part::Pins, 416, 72, 72}, k);
        auto worn = load(root, "worn", k), neck = load(root, "neck", k);
        auto a = clearImage(worn.size()), b = a, band = a;
        for (int y = 0; y < 200; y++)
            for (int x = 100; x < 320; x++) {
                auto c = worn.pixel(x, y);
                bool near = k < 4;
                int u = k > 4 ? 419 - x : x, v = std::min(k, 8 - k);
                if (y < 108)
                    band.setPixel(x, y, c);
                else if (v == 0 || v == 4)
                    ((x < 210) != (v == 4) ? a : b).setPixel(x, y, c);
                else if (v == 1 && u > 220)
                    (near ? b : a).setPixel(x, y, c);
                else
                    (near ? a : b).setPixel(x, y, c);
            }
        auto second = clearImage(band.size());
        for (int y = 20; y < 114; y++)
            for (int x = 100; x < 320; x++) {
                int view = std::min(k, 8 - k);
                bool first = (view == 0 || view == 4) ? ((x < 210) != (view == 4)) : k < 4;
                if (!first) {
                    second.setPixel(x, y, band.pixel(x, y));
                    band.setPixel(x, y, 0);
                }
            }
        project(atlas, band, {Part::Band, 488, 20, 104}, k);
        project(atlas, second, {Part::Band, 1280, 20, 104}, k);
        project(atlas, a, {Part::Cup, 592, 92, 96}, k);
        project(atlas, b, {Part::Cup, 688, 92, 96}, k);
        a.fill(0);
        b.fill(0);
        for (int y = 192; y < 310; y++)
            for (int x = 100; x < 320; x++) {
                auto c = neck.pixel(x, y);
                int v = std::min(k, 8 - k), u = k > 4 ? 419 - x : x;
                bool first = v == 0 ? x < 210 : v == 1 ? u < 235 : true;
                ((k > 4) != first ? a : b).setPixel(x, y, c);
            }
        project(atlas, a, {Part::Disk, 784, 184, 128}, k);
        project(atlas, b, {Part::Disk, 912, 184, 128}, k);
    }
    for (int k = 0; k < slices; ++k)
        hairMotion(atlas, k);
    store(atlas, out, "portrait");
}
} // namespace
int main(int argc, char **argv) {
    if (argc != 3 || !QDir().mkpath(argv[2]))
        return 2;
    QDir root(argv[1]), out(argv[2]);
    try {
        for (QString id : {"top", "tank", "iris", "base"})
            garment(root, out, id);
        head(root, out);
    } catch (const std::exception &e) {
        std::cerr << e.what() << '\n';
        return 1;
    }
    return 0;
}
