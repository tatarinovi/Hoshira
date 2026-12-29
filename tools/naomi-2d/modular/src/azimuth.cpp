// Развёртка каждой поверхности общая для восьми направлений. На каждой
// широте сохраняем 13 узлов сетки и полосу материала между ними.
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
        int join = base ? 561 : iris ? 591 : 610;
        if (y < join - 5)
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
                split = line(y, {{230, 544}, {218, 612}, {213, 686}, {199, 802}, {196, 978}, {220, 1023}});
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
                split = line(y, {{192, 550}, {210, 650}, {202, 714}, {185, 795}, {192, 945}, {205, 1033}});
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
        double stride = iris ? (view == 3 ? 59. : 74.) : 85.;
        for (int x = 0; x < 420; x++) {
            int u = mirror ? 419 - x : x;
            auto c = row[x];
            if (y >= join) {
                // Материал ленты остаётся на поясе, а под ним продолжается нога.
                bool strap = !base && y < (iris ? 638 : 625) && view < 3 && qBlue(c) > qRed(c) + 5 &&
                             (iris ? (view == 0   ? x > 238
                                      : view == 1 ? x > 183
                                                  : u > 277)
                                   : (k == 0   ? x > 139 && x < 167
                                      : k == 1 ? x > 180 && x < 207
                                               : k == 7 && x > 136 && x < 162));
                if (!strap)
                    row[x] = 0;
                else {
                    if (iris && ((k == 1 && x > 282) || (view == 2 && u > 277)))
                        continue;

                    c = qRgb(254, 211, 193);
                }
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
            int farY = y - qRound((view == 2 ? 0. : 6.) * smooth(936, 998, y));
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
    double weight = view == 4 ? 0. : smooth(50, 117, y) * smooth(213, 185, y);
    Section s;
    for (int j = 0; j <= segments; j++) {
        int i = k > 4 ? segments - j : j;
        double x = std::lerp(eyes[view][i], jaw[view][i], smooth(143, 170, y));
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
            double arc = smooth(183, 252, y) * smooth(413, 330, y);
            double waist = smooth(340, 435, y) * smooth(608, 474, y);
            // Грудь, застёжка и бант огибают корпус по разным дугам.
            if (id == "iris")
                angle = v == 1 ? .15 : v == 2 ? .30 : v == 3 ? -.09 : 0.;
            mid += angle * (arc + .77 * waist);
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
        for (int j = 0; j <= segments; j++) {
            double t = j / double(segments);
            if (k > 4)
                t = 1. - t;
            double u = t <= .25  ? 4 * t * shoulder
                       : t <= .5 ? std::lerp(shoulder, mid, 4 * t - 1)
                                 : std::lerp(mid, 1., 2 * t - 1);
            if (k > 4)
                u = 1. - u;
            s[j] = std::lerp(l, r, u);
        }
    }
    if (part == Part::Body && id != "base") {
        // Ремень левого кармана и узел на правом бедре асимметричны.
        // Пары узлов задают именно края подвеса, независимо от положения
        // внешнего контура бёдер и размера складки на боковом шве.
        const bool bow = id == "iris";
        const double center[8] = {153, 196, 253, 169, 219, 230, 152, 151};
        const double ribbon[8] = {260, 292, 297, 302, 262, 127, 125, 210};
        double belt = center[k] + (1. - smooth(462, 566, y)) * (k == 1 ? 7. : k == 0 ? 6. : 3.);
        double axis = bow ? ribbon[k] + smooth(389, 574, y) * (k == 7   ? 14.
                                                               : k == 1 ? 7.
                                                               : k == 0 ? 6.
                                                                        : 0.)
                          : belt;
        double w = bow ? smooth(312, 366, y) : smooth(422, 464, y);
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

void project(QImage &atlas, const QImage &im, Strip strip, int k, QString id = {}) {
    std::vector<Limits> spans;
    for (int y = 0; y < strip.height; y++)
        spans.push_back(extent(im, qRound(latitude(strip.part, k, y + strip.y0, id))));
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
        auto knots = section(strip.part, k, sy, std::max(1., lo - 4), std::min(418., hi + 4), id);
        auto row = reinterpret_cast<QRgb *>(atlas.scanLine(j + strip.offset)) + pitch * k;
        for (int i = 0; i <= segments; i++) {
            int x = qRound(knots[i] * 128);
            row[i] = qRgb(x >> 8, x & 255, qRound(128 + 4 * (sy - y)));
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
    const auto src = body;
    for (int y = 237; y < 463; y++) {
        auto at = [&](int x) { return k > 4 ? 419 - x : x; };
        const int anchor = v == 2 ? 235 : 253;
        auto c = src.pixel(at(anchor), y);
        if (qAlpha(c) < 230)
            continue;
        for (int x = v == 2 ? 164 : 248; x < (v == 2 ? 238 : 285); x++) {
            int u = at(x);
            auto color = src.pixel(u, y);
            if (qAlpha(color) < 240)
                continue;
            double factor = smooth(241, 298, y) * smooth(461, 445, y);
            if (v == 2) {
                factor *= smooth(234, 215, x) * smooth(164, 182, x);
                if (top && y >= 326 && y < 371) {
                    // Нижний край выреза огибает рёбра.
                    const double border = 338. + .007 * (x - 201) * (x - 201);
                    c = interpolate(qRgb(75, 46, 87), qRgb(251, 198, 175),
                                    qRound(256 * smooth(border - 1, border + 1, y)));
                }
            } else {
                factor *= smooth(247, 264, x) * smooth(285, 277, x);
                // Открываем спинку, сохраняя узкую бретель.
                if (y < 319 && qBlue(color) > qRed(color))
                    continue;
            }
            body.setPixel(u, y, interpolate(color, c, qRound(256 * factor)));
        }
    }
}

void garment(QDir root, QDir out, QString id) {
    QImage atlas = clearImage({slices * pitch, 2432});
    for (int k = 0; k < slices; k++) {
        auto body = load(root, id, k);
        if (id == "top" || id == "tank")
            sideSeam(body, k, id == "top");
        auto left = clearImage(body.size()), right = clearImage(body.size());
        legs(body, left, right, k, id);
        project(atlas, body, {Part::Body, 0, 156, 512}, k, id);
        project(atlas, arm(root, id, k, true), {Part::Arm, 512, 192, 432}, k, id);
        project(atlas, arm(root, id, k, false), {Part::Arm, 944, 192, 432}, k, id);
        project(atlas, left, {Part::Leg, 1376, 524, 528}, k, id);
        project(atlas, right, {Part::Leg, 1904, 524, 528}, k, id);
    }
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
void head(QDir root, QDir out) {
    auto atlas = clearImage({slices * pitch, 1400});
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
