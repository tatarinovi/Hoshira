// Привязка текстур наряда из фронтального рисунка к UV базовой A-позы.
// Все контуры ниже — в пикселях исходника 1774×887 (вид 0°), все выходы — 640×1080.
#include <QDir>
#include <QImage>
#include <QPainter>
#include <QPainterPath>
#include <algorithm>
#include <cmath>
#include <stdexcept>
#include <vector>

namespace {
using Path = QPainterPath;
using Image = QImage;
constexpr auto rgba = QImage::Format_ARGB32_Premultiplied;
constexpr int sub = 4;

Path top() {
    Path p;
    p.moveTo(191.5, 158.5);
    p.quadTo(197, 156, 203.4, 154.6);
    p.cubicTo(199.2, 177.2, 250.2, 187.3, 281.5, 207.3);
    p.cubicTo(287.5, 224, 284.8, 235, 277.7, 245);
    p.lineTo(274.3, 257.4);
    p.quadTo(252.6, 263.8, 219.5, 283.2);
    p.lineTo(268.3, 283.2);
    p.lineTo(268.8, 294.2);
    p.quadTo(228, 295.4, 189.8, 294.2);
    p.lineTo(190.2, 282.7);
    p.lineTo(179.7, 247.4);
    p.cubicTo(166, 236, 166.4, 214, 176.3, 201.8);
    p.quadTo(187.5, 184, 191.5, 158.5);
    p.closeSubpath();
    p.moveTo(195.5, 172.2);
    p.cubicTo(198.1, 171.3, 201.4, 176.1, 213.1, 181.5);
    p.cubicTo(230, 190.4, 255.2, 199.5, 260.7, 204.1);
    p.quadTo(262.8, 206.2, 258.3, 209.1);
    p.lineTo(227.1, 226.2);
    p.cubicTo(206, 214.4, 189.6, 206.2, 189.6, 190.8);
    p.cubicTo(189.3, 181.4, 191.5, 173.6, 195.5, 172.2);
    p.closeSubpath();
    return p;
}

// Майка. Вырез и бретели заимствуют акцент по линии окантовки.
Path tank() {
    Path p;
    p.moveTo(189.6, 158.4);
    p.quadTo(193.4, 156.6, 198.8, 155.7);
    p.cubicTo(196.3, 163.5, 195.2, 174, 195.3, 183.7);
    p.cubicTo(195.3, 201, 211.5, 213.6, 229.8, 227.1);
    p.cubicTo(246, 214.8, 266.7, 199.8, 266.6, 181.4);
    p.quadTo(267, 165.5, 265.1, 156.8);
    p.quadTo(270.7, 157.7, 273.6, 159.5);
    p.cubicTo(275.9, 169.8, 276.2, 188.2, 282.6, 203.6);
    p.cubicTo(287.4, 216.3, 286.4, 231.3, 279.5, 241.5);
    p.cubicTo(276.6, 254.4, 270.2, 274, 270.3, 285.6);
    p.quadTo(270, 289, 271.1, 290.4);
    p.lineTo(270.6, 294.6);
    p.cubicTo(270.9, 304.1, 280.1, 313.8, 280, 324.1);
    p.lineTo(278.3, 341);
    p.lineTo(180.8, 341);
    p.lineTo(179.1, 323.6);
    p.cubicTo(179.2, 316.6, 187.8, 304.1, 187.9, 296.3);
    p.lineTo(188.8, 293.3);
    p.lineTo(188.1, 290);
    p.lineTo(189.1, 286.6);
    p.cubicTo(188.2, 273, 183.3, 258.1, 180.4, 244.2);
    p.cubicTo(171.1, 230.6, 171.2, 215.1, 177.1, 201.6);
    p.cubicTo(184.5, 184, 186.1, 165.6, 189.6, 158.4);
    p.closeSubpath();
    return p;
}

Path tankTrim() {
    Path p;
    p.moveTo(183, 151);
    p.lineTo(183, 175);
    p.quadTo(190, 180, 190.6, 187.7);
    p.cubicTo(192.2, 206.2, 213, 221.7, 229.8, 233.6);
    p.cubicTo(248.6, 219.7, 269.8, 204.8, 271.6, 185.9);
    p.quadTo(272, 181, 279, 175.8);
    p.lineTo(279, 151);
    p.closeSubpath();
    return p;
}

// Продлить полотно за пояс шорт, не захватывая в текстуру сам пояс.
void tuckTank(Image &im) {
    for (int x = 178; x < 282; ++x) {
        const double dx = (x - 229.5) / 51.;
        const int row = int(327 - 6.5 * dx * dx);
        for (int y = row + 1; y < 343; ++y)
            im.setPixel(x, y, im.pixel(std::clamp(x, 181, 278), row));
    }
}

Path shorts() {
    Path p;
    p.moveTo(175.7, 324.1);
    p.quadTo(228, 338, 281.7, 323.6);
    p.quadTo(285.5, 328, 287.4, 339.4);
    p.cubicTo(294.6, 353.6, 299.5, 366.7, 302.1, 381.2);
    p.quadTo(307.7, 380.2, 310.5, 399.4);
    p.quadTo(310.8, 401.2, 308.1, 401.8);
    p.quadTo(312.3, 418, 311.2, 430.3);
    p.lineTo(306.6, 432.5);
    p.lineTo(306.4, 434.2);
    p.quadTo(309.3, 434.3, 308.6, 438.8);
    p.lineTo(308.4, 450);
    p.quadTo(308.5, 453.1, 302.1, 454.1);
    p.quadTo(270.3, 460.6, 234.4, 454.1);
    p.quadTo(231.1, 453.5, 231.4, 451.2);
    p.lineTo(231.3, 437);
    p.lineTo(233.4, 435.5);
    p.lineTo(230.2, 403.2);
    p.quadTo(229, 401.6, 228.3, 403.6);
    p.lineTo(225.8, 435.6);
    p.lineTo(227.4, 436.7);
    p.lineTo(227.3, 451.4);
    p.quadTo(227.3, 453.9, 221.6, 454.7);
    p.quadTo(185.8, 460, 153.4, 453.5);
    p.quadTo(149.1, 452.7, 149.2, 450.2);
    p.lineTo(149.1, 437.2);
    p.quadTo(149.8, 434.3, 152, 434.4);
    p.lineTo(151.9, 432.3);
    p.quadTo(145.3, 431, 145.8, 427);
    p.quadTo(146.1, 412.8, 149.1, 401.7);
    p.quadTo(144, 401.5, 145.6, 397.8);
    p.quadTo(150.3, 380.7, 155.2, 381.9);
    p.quadTo(160.9, 358, 170.7, 339.6);
    p.quadTo(172.3, 329.1, 175.7, 324.1);
    p.closeSubpath();
    return p;
}

Path strap() {
    Path p;
    p.moveTo(188.2, 362);
    p.quadTo(195.7, 363.6, 201.6, 362.7);
    p.cubicTo(196.6, 390, 195.7, 426, 195.6, 470);
    p.quadTo(188, 470.8, 179.6, 470);
    p.cubicTo(179.4, 429, 182.5, 385, 188.2, 362);
    p.closeSubpath();
    return p;
}

Path pendant() {
    Path p;
    p.moveTo(234.6, 164);
    p.cubicTo(234.4, 166.5, 228.8, 170.4, 237.4, 172.1);
    p.cubicTo(233.7, 180.5, 222.6, 174.8, 227.6, 166.6);
    p.quadTo(230, 163, 234.6, 164);
    p.closeSubpath();
    return p;
}

Image stencil(const Path &p, double width = 0) {
    Image m(370 * sub, 490 * sub, rgba);
    m.fill(0);
    QPainter q(&m);
    q.scale(sub, sub);
    q.setBrush(Qt::white);
    q.setPen(Qt::NoPen);
    q.drawPath(p);
    if (width > 0) {
        q.setPen(QPen(Qt::black, width, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        q.setBrush(Qt::NoBrush);
        q.drawPath(p);
    }
    return m;
}

// Контрольные сечения по высоте. В каждом задаются координаты y на
// рисунке и на теле, а также коэффициент растяжения ткани по горизонтали.
struct Row {
    double y, dst, scale;
};
struct Map {
    double center;
    std::vector<Row> rows;
    bool legs = false;
};
const Map shirtFit{226.85,
                   {{150, 215, 1.30},
                    {154, 220, 1.30},
                    {159, 229, 1.30},
                    {172, 244, 1.30},
                    {199, 272, 1.315},
                    {204, 279, 1.32},
                    {206, 282, 1.334},
                    {214, 293, 1.338},
                    {224, 310, 1.34},
                    {235, 326, 1.337},
                    {242, 335, 1.34},
                    {247, 342, 1.34},
                    {257, 357, 1.38},
                    {283, 384, 1.408},
                    {294, 400, 1.47},
                    {300, 407, 1.47}}};
const Map tankFit{229.45,
                  {{150, 215, 1.30},
                   {155, 222, 1.30},
                   {159, 227, 1.30},
                   {183, 253, 1.32},
                   {202, 276, 1.35},
                   {214, 293, 1.375},
                   {224, 309, 1.385},
                   {235, 326, 1.39},
                   {244, 339, 1.38},
                   {253, 352, 1.395},
                   {269, 370, 1.395},
                   {284, 386, 1.4},
                   {295, 399, 1.41},
                   {305, 409, 1.43},
                   {315, 419, 1.45},
                   {324, 430, 1.45},
                   {331, 439, 1.45},
                   {344, 456, 1.45}}};
const Map pantsFit{228.6,
                   {{320, 423, 1.41},
                    {324, 429, 1.41},
                    {331, 439, 1.432},
                    {339, 451, 1.46},
                    {347, 465, 1.45},
                    {360, 482, 1.435},
                    {382, 512, 1.43},
                    {402, 543, 1.37},
                    {438, 584, 1.35},
                    {457, 606, 1.326},
                    {476, 629, 1.326}},
                   true};
const Map chainFit{231.2, {{149, 214, 1.08}, {164, 230, 1.08}, {179, 247, 1.08}}};

QPointF sourceUV(const Map &map, double x, double y) {
    auto iter =
        std::upper_bound(map.rows.begin(), map.rows.end(), y, [](double v, Row r) { return v < r.dst; });
    auto &a = *(iter - 1), &b = *iter;
    auto u = (y - a.dst) / (b.dst - a.dst);
    double sy = std::lerp(a.y, b.y, u);
    double dx = x - 319;
    double center = map.center;
    if (map.legs) {
        // Просвет между сведёнными ногами у A-позы уже, чем у выкройки.
        auto spread = std::clamp((sy - 403) / 31., 0., 1.) * std::clamp((438. - sy) / 4., 0., 1.);
        dx += std::clamp(dx / 4., -1., 1.) * (.75 + 4.4 * spread) *
              std::clamp((28. - std::abs(dx)) / 19., 0., 1.);
        center = std::lerp(center, 229.50, std::clamp((sy - 382) / 20., 0., 1.));
    } else {
        center = std::lerp(center, 229.2, std::clamp((sy - 235) / 14., 0., 1.));
    }
    return {center + dx / std::lerp(a.scale, b.scale, u), sy};
}

// Продолжение ткани из симметричной области под свободным концом ремня.
void recoverShorts(Image &im) {
    for (int y = 363; y < 458; y++) {
        double t = std::clamp((y - 362.) / 108., 0., 1.);
        int l = std::round(188. - 17. * t + 8.6 * t * t), r = std::round(201. - 9. * t + 4. * t * t);
        for (int x = l - 2; x <= r + 9; x++) {
            if (y <= 366 && x >= 202)
                continue;
            double f = std::clamp(std::min((r + 10. - x) / 8., (x - l + 3.) / 2.), 0., 1.);
            QColor a = im.pixelColor(x, y);
            QColor b = im.pixelColor((y < 438 ? 448 : 457) - x, y);
            auto channel = [&](int u, int v) { return int(std::lerp(u, v, f)); };
            im.setPixelColor(x, y,
                             QColor(channel(a.red(), b.red()), channel(a.green(), b.green()),
                                    channel(a.blue(), b.blue())));
        }
    }
    // Низ кольца находится за ремешком и при покачивании частично виден.
    Path arc;
    arc.moveTo(185.5, 362);
    arc.cubicTo(189.6, 368.1, 201.2, 368.4, 205.5, 363);
    QPainter p(&im);
    p.setRenderHint(QPainter::Antialiasing);
    p.setPen(QPen(QColor(46, 26, 52), 4.6, Qt::SolidLine, Qt::FlatCap));
    p.drawPath(arc);
    p.setPen(QPen(QColor(218, 207, 228), 3., Qt::SolidLine, Qt::RoundCap));
    p.drawPath(arc);
}

// Мягкая контактная тень на теле ниже нижней кромки, без цветных
// ореолов на просветах. Для кулона и ремня подложка иная.
void shade(Image &part, const Image &base, bool pants) {
    const int first = pants ? 590 : 383, last = pants ? 610 : 403;
    for (int x = 204; x < 434; ++x) {
        int y = last;
        while (y >= first && qAlpha(part.pixel(x, y)) < 200)
            --y;
        if (y < first)
            continue;
        for (int dy = 1; dy <= 9; dy++) {
            if (qAlpha(base.pixel(x, y + dy)) < 255)
                continue;
            if (qAlpha(base.pixel(x - 2, y + dy)) < 255 || qAlpha(base.pixel(x + 2, y + dy)) < 255)
                continue;
            if (qAlpha(part.pixel(x, y + dy)))
                continue;
            double k = std::pow(1. - dy / 10., 2.);
            part.setPixelColor(x, y + dy, QColor(115, 34, 31, int((pants ? 75. : 52.) * k)));
        }
    }
}

void fit(const Image &source, const Image &base, const QDir &dir, const QString &name, const Path &outline,
         const Path &accent, const Map &map) {
    const bool shirt = name == "top" || name == "tank", pants = name == "shorts", moon = name == "necklace",
               belt = name == "strap";
    auto edge = stencil(outline, moon ? 0.68 : 0.82);
    auto dye = stencil(accent);
    Image result(640, 1080, rgba), mask(640, 1080, rgba);
    result.fill(0);
    mask.fill(0);
    for (int y = int(map.rows.front().dst); y < map.rows.back().dst; ++y)
        for (int x = 190; x < 450; ++x) {
            double red = 0, green = 0, blue = 0;
            int alpha = 0, weight = 0;
            for (int j = 0; j < sub; j++)
                for (int i = 0; i < sub; i++) {
                    auto p = sourceUV(map, x + (i + .5) / sub, y + (j + .5) / sub);
                    int a = int(p.x() * sub), b = int(p.y() * sub);
                    auto mark = edge.pixel(a, b);
                    if (!qAlpha(mark))
                        continue;
                    QColor ink = source.pixelColor(int(p.x()), int(p.y()));
                    if (shirt && (ink.red() > 154 || ink.green() > 114 || ink.red() > ink.blue() + 16))
                        ink = QColor(49, 27, 52);
                    if (belt && (ink.red() > 136 || ink.green() > 108 || ink.red() > ink.blue() + 10))
                        ink = QColor(78, 43, 81);
                    if (pants && ink.red() > ink.blue() + 10)
                        ink = QColor(69, 44, 76);
                    if (moon && ink.red() > ink.blue() + 9)
                        ink = QColor(204, 155, 205);
                    if (!qRed(mark))
                        ink = moon ? QColor(89, 43, 84) : QColor(35, 18, 42);
                    red += ink.red();
                    green += ink.green();
                    blue += ink.blue();
                    ++alpha;
                    if (qAlpha(dye.pixel(a, b)))
                        ++weight;
                }
            if (!alpha)
                continue;
            int coverage = std::lround(255. * alpha / (sub * sub));
            result.setPixelColor(x, y,
                                 QColor(std::lround(red / alpha), std::lround(green / alpha),
                                        std::lround(blue / alpha), coverage));
            mask.setPixelColor(x, y, QColor(255, 255, 255, std::lround(255. * weight / alpha)));
        }
    if (name == "top" || pants)
        shade(result, base, pants);
    if (moon) {
        QPainter q(&result);
        q.setRenderHint(QPainter::Antialiasing);
        q.setCompositionMode(QPainter::CompositionMode_DestinationOver);
        q.setPen(QPen(QColor(37, 21, 34), 1.65, Qt::SolidLine, Qt::RoundCap));
        Path cord;
        cord.moveTo(298, 214);
        cord.quadTo(304, 223.5, 320.5, 229.3);
        cord.quadTo(334, 223, 341, 214);
        cord.moveTo(320.5, 229.3);
        cord.lineTo(321.1, 233.5);
        q.drawPath(cord);
    }
    if (!result.save(dir.filePath(name + ".png")) || !mask.save(dir.filePath(name + "-mask.png")))
        throw std::runtime_error("Ошибка записи текстуры или маски наряда");
}
} // namespace

int main(int argc, char **argv) {
    if (argc != 4 && argc != 5)
        return 2;
    Image art(argv[1]), base(argv[2]);
    Image extra;
    if (argc == 5 && (!extra.load(argv[4]) || extra.size() != QSize(1774, 887)))
        return 3;
    QDir dir(argv[3]);
    if (art.size() != QSize(1774, 887) || base.size() != QSize(640, 1080) || !dir.mkpath("."))
        return 3;
    Path topBands;
    topBands.moveTo(185, 151);
    topBands.lineTo(185, 164);
    topBands.lineTo(195.5, 172.2);
    topBands.cubicTo(198.1, 171.3, 201.4, 176.1, 213.1, 181.5);
    topBands.cubicTo(230, 190.4, 255.2, 199.5, 260.7, 204.1);
    topBands.lineTo(287, 211);
    topBands.lineTo(287, 148);
    topBands.closeSubpath();
    topBands.addRect(186, 283.2, 85, 15);
    Path trim;
    trim.moveTo(163, 320);
    trim.lineTo(163, 337.5);
    trim.quadTo(178, 342.3, 193.4, 344.3);
    trim.lineTo(192.7, 349.5);
    trim.quadTo(197, 352.2, 201, 350.2);
    trim.lineTo(201.6, 345.3);
    trim.quadTo(230.4, 348.8, 258.7, 345);
    trim.lineTo(259.3, 348.6);
    trim.quadTo(263.8, 349.3, 266, 347.6);
    trim.lineTo(266, 343.9);
    trim.quadTo(280, 341.8, 292, 338);
    trim.lineTo(292, 318);
    trim.closeSubpath();
    trim.moveTo(142, 380.6);
    trim.lineTo(181.2, 385);
    trim.lineTo(177.8, 433.6);
    trim.quadTo(170.8, 436, 142, 431);
    trim.closeSubpath();
    trim.moveTo(272.5, 385.2);
    trim.lineTo(315, 380);
    trim.lineTo(315, 430);
    trim.quadTo(291, 435.2, 276.5, 434);
    trim.closeSubpath();
    trim.moveTo(145, 434.2);
    trim.quadTo(190, 442, 229.5, 435.4);
    trim.quadTo(269, 442, 312, 434);
    trim.lineTo(312, 460);
    trim.lineTo(145, 460);
    trim.closeSubpath();
    trim.addEllipse(QPointF(234, 339.5), 4.5, 4.5);
    trim.addEllipse(QPointF(159, 395.3), 3.6, 3.6);
    trim.addEllipse(QPointF(295.5, 394.5), 3.8, 3.8);
    fit(art, base, dir, "top", top(), topBands, shirtFit);
    fit(art, base, dir, "necklace", pendant(), pendant(), chainFit);
    fit(art, base, dir, "strap", strap(), strap(), pantsFit);
    recoverShorts(art);
    fit(art, base, dir, "shorts", shorts(), trim, pantsFit);
    if (!extra.isNull()) {
        tuckTank(extra);
        fit(extra, base, dir, "tank", tank(), tankTrim(), tankFit);
    }
}
